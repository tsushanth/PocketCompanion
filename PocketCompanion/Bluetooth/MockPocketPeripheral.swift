//
//  MockPocketPeripheral.swift
//  PocketCompanion
//
//  Simulates a Pocket device so the demo runs end-to-end without paired
//  hardware. Emits the same callback sequence a real CBPeripheralDelegate
//  would: connect → button press → chunked audio notifies → end.
//
//  Two simulated scenarios:
//  - Real-time recording: button press → 30 seconds of chunks streamed every
//    250 ms (mirrors how a live BLE notify characteristic behaves)
//  - Background drain: simulates a session that was captured while the
//    phone was out of range, then drains the backlog when "reconnected"
//

import Foundation
import Observation

@MainActor
@Observable
final class MockPocketPeripheral: PocketPeripheral {

    private(set) var connectionState: PocketConnectionState = .disconnected
    weak var delegate: PocketPeripheralDelegate?

    private var ticker: Task<Void, Never>?
    private var activeSessionId: String?
    private var chunkCount: Int = 0

    func startScanning() {
        connectionState = .scanning
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 600_000_000)
            await MainActor.run {
                self?.connectionState = .connecting
            }
            try? await Task.sleep(nanoseconds: 400_000_000)
            await MainActor.run {
                self?.connectionState = .connected
            }
        }
    }

    func stopScanning() {
        if connectionState == .scanning { connectionState = .disconnected }
    }

    func disconnect() {
        ticker?.cancel()
        ticker = nil
        connectionState = .disconnected
        activeSessionId = nil
    }

    /// Simulates the user pressing the side button on the hardware.
    func simulatePressToRecord() {
        guard connectionState == .connected else { return }
        let id = "sess_" + UUID().uuidString.prefix(8).lowercased()
        activeSessionId = id
        chunkCount = 0
        delegate?.peripheralDidStartSession(id)
        startEmittingChunks(for: id)
    }

    /// Simulates a backlog: a session was captured while phone was out of
    /// range; calling this enqueues a burst of chunks for background drain.
    func simulateBacklogDrain() {
        let id = "sess_" + UUID().uuidString.prefix(8).lowercased()
        delegate?.peripheralDidStartSession(id)
        let totalChunks = 40
        Task { [weak self] in
            for i in 0..<totalChunks {
                if Task.isCancelled { return }
                try? await Task.sleep(nanoseconds: 100_000_000)
                let payload = Data(repeating: 0, count: 4_096)
                let chunk = AudioChunk(
                    id: "chunk_\(id)_\(i)",
                    sessionId: id, sequence: i,
                    durationSec: 0.5, payload: payload
                )
                await MainActor.run {
                    self?.delegate?.peripheral(id, didReceive: chunk)
                }
            }
            await MainActor.run {
                self?.delegate?.peripheralDidEndSession(id, durationSec: Double(totalChunks) * 0.5)
            }
        }
    }

    // MARK: - Internals

    private func startEmittingChunks(for sessionId: String) {
        ticker?.cancel()
        ticker = Task { [weak self] in
            // Push ~24 chunks at ~250 ms intervals → 6 seconds of demo audio.
            // Real Pocket would deliver longer sessions; we keep it short so
            // the demo loop fits in a single screen recording.
            let total = 24
            for i in 0..<total {
                if Task.isCancelled { return }
                try? await Task.sleep(nanoseconds: 250_000_000)
                let payload = Data(repeating: UInt8.random(in: 0...255), count: 4_096)
                let chunk = AudioChunk(
                    id: "chunk_\(sessionId)_\(i)",
                    sessionId: sessionId, sequence: i,
                    durationSec: 0.25, payload: payload
                )
                await MainActor.run {
                    self?.delegate?.peripheral(sessionId, didReceive: chunk)
                }
            }
            await MainActor.run {
                self?.delegate?.peripheralDidEndSession(sessionId, durationSec: Double(total) * 0.25)
                self?.activeSessionId = nil
            }
        }
    }
}
