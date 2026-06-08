//
//  SessionRecorder.swift
//  PocketCompanion
//
//  The state machine that connects the peripheral, listens for button
//  presses, accumulates chunks into Sessions, manages the Live Activity
//  lifecycle, and hands chunks to TranscriptService for on-device draft
//  transcription.
//
//  Why a state machine here instead of in PocketCompanionApp: the recording
//  surface needs to keep running while the user is in any other tab — or
//  while the app is backgrounded. Keeping it as a long-lived shared object
//  with @Observable lets every view read the same source of truth.
//

import Foundation
import ActivityKit
import Observation

@MainActor
@Observable
final class SessionRecorder: PocketPeripheralDelegate {
    static let shared = SessionRecorder()

    private(set) var sessions: [Session] = []
    private(set) var activeSession: Session?
    private(set) var connectionState: PocketConnectionState = .disconnected

    let peripheral: PocketPeripheral
    private let transcript: TranscriptService

    private var activeActivity: Activity<RecordingAttributes>?
    private var elapsedTicker: Task<Void, Never>?

    private init() {
        let p = MockPocketPeripheral()
        self.peripheral = p
        self.transcript = TranscriptService()
        p.delegate = self
    }

    // MARK: - Connection control

    func startScanning() { peripheral.startScanning() }
    func disconnect()    { peripheral.disconnect() }

    /// Test affordance — simulates the hardware side button.
    func pressToRecord() {
        (peripheral as? MockPocketPeripheral)?.simulatePressToRecord()
    }

    /// Test affordance — simulates a backlog draining over BLE after
    /// reconnecting.
    func drainBacklog() {
        (peripheral as? MockPocketPeripheral)?.simulateBacklogDrain()
    }

    // MARK: - PocketPeripheralDelegate

    func peripheralDidStartSession(_ id: String) {
        connectionState = peripheral.connectionState
        let session = Session(
            id: id,
            startedAt: Date(),
            endedAt: nil,
            totalBytes: 0,
            durationSec: 0,
            transcriptStatus: .pending,
            transcript: nil,
            summary: nil,
            actionItems: [],
            title: nil
        )
        sessions.insert(session, at: 0)
        activeSession = session
        startLiveActivity(for: session)
        startElapsedTicker()
    }

    func peripheral(_ id: String, didReceive chunk: AudioChunk) {
        guard let idx = sessions.firstIndex(where: { $0.id == id }) else { return }
        sessions[idx].totalBytes += chunk.payload.count
        sessions[idx].durationSec += chunk.durationSec
        if activeSession?.id == id { activeSession = sessions[idx] }

        // Hand chunk to transcript service. The mock progressively builds
        // a "draft" string; surface its preview in the Live Activity.
        transcript.append(chunk: chunk)
        updateLiveActivity()
    }

    func peripheralDidEndSession(_ id: String, durationSec: Double) {
        guard let idx = sessions.firstIndex(where: { $0.id == id }) else { return }
        sessions[idx].endedAt = Date()
        sessions[idx].durationSec = durationSec
        sessions[idx].transcript = transcript.draftTranscript(for: id)
        sessions[idx].transcriptStatus = .onDeviceDraft
        sessions[idx].title = transcript.generatedTitle(for: id)
            ?? "Session \(sessions[idx].startedAt.formatted(date: .omitted, time: .shortened))"
        if activeSession?.id == id { activeSession = sessions[idx] }

        // In the real app, summarize-on-server would now POST the audio +
        // draft transcript to Pocket's backend, swap `.serverFinal` when
        // the structured summary comes back. Stubbed here.
        finalizeSummary(for: idx)

        endLiveActivity()
    }

    // MARK: - Live Activity

    private func startLiveActivity(for session: Session) {
        endLiveActivity()
        let attrs = RecordingAttributes(sessionId: session.id)
        let state = RecordingAttributes.ContentState(
            elapsedSec: 0, bytesReceived: 0, chunksReceived: 0,
            isLive: true, transcriptDraftPreview: nil,
            connectionGood: connectionState == .connected
        )
        do {
            let content = ActivityContent(state: state, staleDate: nil)
            activeActivity = try Activity.request(
                attributes: attrs, content: content, pushType: nil)
        } catch {
            print("[Recorder] start live activity error: \(error)")
        }
    }

    private func updateLiveActivity() {
        guard let activity = activeActivity, let session = activeSession else { return }
        let state = RecordingAttributes.ContentState(
            elapsedSec: Int(Date().timeIntervalSince(session.startedAt)),
            bytesReceived: session.totalBytes,
            chunksReceived: Int(session.durationSec / 0.25),
            isLive: session.isActive,
            transcriptDraftPreview: transcript.draftPreview(for: session.id),
            connectionGood: connectionState == .connected
        )
        Task {
            await activity.update(ActivityContent(state: state, staleDate: nil))
        }
    }

    private func endLiveActivity() {
        guard let activity = activeActivity else { return }
        Task {
            await activity.end(activity.content, dismissalPolicy: .immediate)
        }
        activeActivity = nil
        elapsedTicker?.cancel()
        elapsedTicker = nil
    }

    private func startElapsedTicker() {
        elapsedTicker?.cancel()
        elapsedTicker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                await MainActor.run { self?.updateLiveActivity() }
            }
        }
    }

    // MARK: - Stub: server summary swap

    private func finalizeSummary(for idx: Int) {
        let id = sessions[idx].id
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            await MainActor.run { [weak self] in
                guard let self else { return }
                guard let i = self.sessions.firstIndex(where: { $0.id == id }) else { return }
                self.sessions[i].summary = self.transcript.canonicalSummary(for: id)
                self.sessions[i].actionItems = self.transcript.actionItems(for: id)
                self.sessions[i].transcriptStatus = .serverFinal
            }
        }
    }
}

extension SessionRecorder {
    /// Forwards underlying mock connection state changes (handy for the UI
    /// since the protocol itself doesn't notify).
    func refreshConnectionState() {
        connectionState = peripheral.connectionState
    }
}
