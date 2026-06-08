//
//  SessionDetailView.swift
//  PocketCompanion
//
//  Shows the draft transcript while the server summary is still cooking,
//  then swaps to the canonical summary + action items when it lands.
//  Share sheet at the bottom — Mail, Messages, Apple Reminders, Slack URL
//  scheme — directly addresses the App Store review request "auto-email
//  summaries / share to Reminders".
//

import SwiftUI

struct SessionDetailView: View {
    let session: Session
    @Environment(SessionRecorder.self) private var recorder
    @Environment(\.dismiss) private var dismiss
    @State private var showShareSheet = false

    /// Pulls the latest from the recorder so the view reacts as the
    /// transcript moves from draft → final.
    private var live: Session {
        recorder.sessions.first(where: { $0.id == session.id }) ?? session
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    transcriptCard
                    if let summary = live.summary {
                        summaryCard(summary)
                    }
                    if !live.actionItems.isEmpty {
                        actionItemsCard(live.actionItems)
                    }
                    shareRow
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .navigationTitle(live.title ?? "Session")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
            .sheet(isPresented: $showShareSheet) {
                ShareSheet(items: shareItems)
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(live.startedAt.formatted(date: .abbreviated, time: .shortened))
                .font(.caption).foregroundStyle(.secondary)
            HStack(spacing: 8) {
                Image(systemName: "waveform")
                Text(formatDuration(live.durationSec))
                Text("·")
                Text(formatBytes(live.totalBytes))
            }
            .font(.subheadline.monospacedDigit())
            .foregroundStyle(.secondary)
        }
    }

    private var transcriptCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Transcript")
                    .font(.headline)
                Spacer()
                switch live.transcriptStatus {
                case .pending:        pill("Listening…", .red)
                case .onDeviceDraft:  pill("On-device draft", .yellow)
                case .serverFinal:    pill("Final", .green)
                case .failed:         pill("Failed", .gray)
                }
            }
            Text(live.transcript ?? "Drafting on-device…")
                .font(.body)
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
    }

    private func summaryCard(_ s: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "sparkles").foregroundStyle(.indigo)
                Text("Summary").font(.headline)
            }
            Text(s).font(.body)
        }
        .padding(14)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
    }

    private func actionItemsCard(_ items: [String]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "checklist").foregroundStyle(.green)
                Text("Action items").font(.headline)
            }
            ForEach(items, id: \.self) { item in
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "circle").foregroundStyle(.secondary)
                    Text(item).font(.subheadline)
                    Spacer()
                }
            }
        }
        .padding(14)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
    }

    private var shareRow: some View {
        Button {
            showShareSheet = true
        } label: {
            Label("Share summary + action items", systemImage: "square.and.arrow.up")
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(Color.red, in: RoundedRectangle(cornerRadius: 12))
                .foregroundStyle(.white)
        }
    }

    private var shareItems: [Any] {
        let header = live.title ?? "Pocket session"
        let summary = live.summary ?? live.transcript ?? "Draft transcript not ready yet."
        let actions = live.actionItems.isEmpty ? "" :
            "\n\nAction items:\n" + live.actionItems.map { "• \($0)" }.joined(separator: "\n")
        let body = "\(header)\n\n\(summary)\(actions)"
        return [body]
    }

    private func pill(_ label: String, _ color: Color) -> some View {
        Text(label)
            .font(.caption2.weight(.bold))
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(color.opacity(0.16), in: Capsule())
            .foregroundStyle(color)
    }

    private func formatDuration(_ s: Double) -> String {
        let m = Int(s) / 60, r = Int(s) % 60
        return String(format: "%d:%02d", m, r)
    }

    private func formatBytes(_ b: Int) -> String {
        if b > 1024 * 1024 { return String(format: "%.1f MB", Double(b) / 1024.0 / 1024.0) }
        return "\(b / 1024) KB"
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}
