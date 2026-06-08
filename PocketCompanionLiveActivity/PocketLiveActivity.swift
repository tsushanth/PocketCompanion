//
//  PocketLiveActivity.swift
//  PocketCompanionLiveActivity
//
//  Lock Screen + Dynamic Island for an active Pocket recording session. The
//  "Recording • 14:32 • Pocket connected" surface that App Store reviewers
//  explicitly say they wish existed today.
//

import ActivityKit
import SwiftUI
import WidgetKit

struct PocketLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RecordingAttributes.self) { context in
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(context.state.connectionGood ? .red : .orange)
                        .frame(width: 10, height: 10)
                        .symbolEffect(.pulse, isActive: context.state.isLive)
                    Text(context.state.isLive ? "Recording" : "Syncing")
                        .font(.headline)
                    Spacer()
                    Text(format(context.state.elapsedSec))
                        .font(.title3.monospacedDigit().bold())
                        .foregroundStyle(.red)
                }
                HStack(spacing: 6) {
                    Image(systemName: context.state.connectionGood
                                       ? "antenna.radiowaves.left.and.right"
                                       : "antenna.radiowaves.left.and.right.slash")
                    Text(context.state.connectionGood ? "Pocket connected" : "Out of range")
                    Spacer()
                    Text("\(context.state.chunksReceived) chunks · \(formatKB(context.state.bytesReceived))")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                if let preview = context.state.transcriptDraftPreview, !preview.isEmpty {
                    Text(preview)
                        .font(.caption.italic())
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding()
            .activityBackgroundTint(Color.black.opacity(0.5))
            .activitySystemActionForegroundColor(.red)

        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label {
                        Text("Pocket").font(.caption.weight(.semibold))
                    } icon: {
                        Image(systemName: "record.circle.fill").foregroundStyle(.red)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(format(context.state.elapsedSec))
                        .font(.title3.monospacedDigit().bold())
                        .foregroundStyle(.red)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(context.state.isLive ? "Recording" : "Syncing")
                        .font(.headline)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack(spacing: 6) {
                        Image(systemName: context.state.connectionGood
                                           ? "antenna.radiowaves.left.and.right"
                                           : "antenna.radiowaves.left.and.right.slash")
                        Text(context.state.connectionGood ? "Pocket connected" : "Out of range")
                        Spacer()
                        Text("\(formatKB(context.state.bytesReceived))")
                            .font(.caption.monospacedDigit())
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            } compactLeading: {
                Image(systemName: "record.circle.fill").foregroundStyle(.red)
            } compactTrailing: {
                Text(format(context.state.elapsedSec))
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.red)
            } minimal: {
                Image(systemName: "record.circle.fill").foregroundStyle(.red)
            }
        }
    }

    private func format(_ s: Int) -> String {
        let m = s / 60, r = s % 60
        return String(format: "%d:%02d", m, r)
    }

    private func formatKB(_ b: Int) -> String {
        if b > 1024 * 1024 { return String(format: "%.1f MB", Double(b) / 1024.0 / 1024.0) }
        return "\(b / 1024) KB"
    }
}

@main
struct PocketLiveActivityBundle: WidgetBundle {
    var body: some Widget {
        PocketLiveActivity()
    }
}
