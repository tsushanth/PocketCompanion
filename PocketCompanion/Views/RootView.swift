//
//  RootView.swift
//  PocketCompanion
//
//  Single-screen layout — device status banner + live session card (when
//  recording) + sessions list. Mirrors the Pocket app's "device first,
//  history second" hierarchy.
//

import SwiftUI

struct RootView: View {
    @Environment(SessionRecorder.self) private var recorder
    @State private var openSession: Session?
    @State private var nowTick: Date = Date()

    private let tickTimer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    deviceBanner
                    if let active = recorder.activeSession {
                        activeSessionCard(active)
                    }
                    debugActions
                    sessionsList
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .navigationTitle("Pocket")
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
            .sheet(item: $openSession) { s in
                SessionDetailView(session: s)
            }
            .onReceive(tickTimer) { date in nowTick = date }
        }
    }

    // MARK: - Device banner

    private var deviceBanner: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(stateColor.opacity(0.18)).frame(width: 44, height: 44)
                Image(systemName: stateIcon).foregroundStyle(stateColor)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("Pocket").font(.headline)
                Text(stateDescription).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if recorder.connectionState != .connected {
                Button("Connect") {
                    recorder.startScanning()
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
            }
        }
        .padding(14)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
    }

    private var stateColor: Color {
        switch recorder.connectionState {
        case .connected: return .red
        case .connecting, .scanning: return .yellow
        case .disconnected: return .gray
        }
    }

    private var stateIcon: String {
        switch recorder.connectionState {
        case .connected: return "antenna.radiowaves.left.and.right"
        case .connecting, .scanning: return "magnifyingglass"
        case .disconnected: return "antenna.radiowaves.left.and.right.slash"
        }
    }

    private var stateDescription: String {
        switch recorder.connectionState {
        case .connected:   return "Connected · ready to record"
        case .connecting:  return "Connecting…"
        case .scanning:    return "Scanning for nearby device…"
        case .disconnected:return "Not connected"
        }
    }

    // MARK: - Active session card

    private func activeSessionCard(_ session: Session) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "record.circle.fill")
                    .foregroundStyle(.red)
                    .symbolEffect(.pulse)
                Text("Recording").font(.headline)
                Spacer()
                Text(format(Int(nowTick.timeIntervalSince(session.startedAt))))
                    .font(.title3.monospacedDigit().bold())
                    .foregroundStyle(.red)
            }
            HStack(spacing: 8) {
                Image(systemName: "waveform")
                Text("\(Int(session.durationSec / 0.25)) chunks · \(formatBytes(session.totalBytes))")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LinearGradient(colors: [.red.opacity(0.18), .pink.opacity(0.1)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 14))
    }

    // MARK: - Debug actions (simulate hardware)

    private var debugActions: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Simulate hardware")
                .font(.caption).foregroundStyle(.secondary)
            HStack(spacing: 8) {
                Button {
                    recorder.pressToRecord()
                } label: {
                    Label("Press to record", systemImage: "circle.fill")
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent).tint(.red)
                .disabled(recorder.connectionState != .connected || recorder.activeSession?.isActive == true)

                Button {
                    recorder.drainBacklog()
                } label: {
                    Label("Drain backlog", systemImage: "arrow.down.to.line")
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.bordered).tint(.red)
            }
            .font(.subheadline.weight(.semibold))
        }
        .padding(.top, 4)
    }

    // MARK: - Sessions list

    private var sessionsList: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Sessions")
                .font(.caption).foregroundStyle(.secondary)
            if recorder.sessions.isEmpty {
                Text("Press the side button on your Pocket to start a recording. It'll show up here.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
            } else {
                ForEach(recorder.sessions) { s in
                    Button { openSession = s } label: {
                        sessionRow(s)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func sessionRow(_ session: Session) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(.red.opacity(0.12)).frame(width: 40, height: 40)
                Image(systemName: session.isActive ? "record.circle.fill" : "waveform")
                    .foregroundStyle(.red)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(session.title ?? "New session").font(.subheadline.weight(.semibold))
                Text(rowSubtitle(session))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Spacer()
            statusPill(session.transcriptStatus)
        }
        .padding(12)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
    }

    private func rowSubtitle(_ s: Session) -> String {
        let m = Int(s.durationSec) / 60
        let r = Int(s.durationSec) % 60
        let len = String(format: "%d:%02d", m, r)
        return "\(len) · \(formatBytes(s.totalBytes))"
    }

    private func statusPill(_ status: TranscriptStatus) -> some View {
        let (label, color): (String, Color) = {
            switch status {
            case .pending:        return ("Recording", .red)
            case .onDeviceDraft:  return ("Draft", .yellow)
            case .serverFinal:    return ("Ready", .green)
            case .failed:         return ("Failed", .gray)
            }
        }()
        return Text(label)
            .font(.caption2.weight(.bold))
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(color.opacity(0.16), in: Capsule())
            .foregroundStyle(color)
    }

    private func format(_ s: Int) -> String {
        String(format: "%d:%02d", s / 60, s % 60)
    }

    private func formatBytes(_ b: Int) -> String {
        if b > 1024 * 1024 { return String(format: "%.1f MB", Double(b) / 1024.0 / 1024.0) }
        return "\(b / 1024) KB"
    }
}
