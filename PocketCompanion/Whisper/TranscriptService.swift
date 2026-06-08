//
//  TranscriptService.swift
//  PocketCompanion
//
//  On-device draft transcription. In production this is the WhisperKit
//  (or whisper.cpp) entry point — small.en for the on-device draft,
//  large-v3 server-side for the final pass. The demo uses a deterministic
//  text generator so the UI is fully exercisable without bundling a model.
//
//  The protocol layer (`append(chunk:)`, `draftPreview(for:)`, etc.) is
//  what the real implementation must conform to — swap the body of each
//  method for a WhisperKit call and the rest of the app keeps working.
//

import Foundation

/// Production replacement target: WhisperKit small.en (~210 MB on disk).
/// See https://github.com/argmaxinc/WhisperKit
final class TranscriptService {

    private var perSessionWords: [String: [String]] = [:]
    private var titles: [String: String] = [:]

    // MARK: - API used by SessionRecorder

    func append(chunk: AudioChunk) {
        // Real impl: feed chunk into a streaming WhisperKit decoder.
        // Demo: emit one believable word per ~2 chunks (every ~500ms of audio).
        guard chunk.sequence % 2 == 0 else { return }
        let next = Self.lorem[chunk.sequence % Self.lorem.count]
        perSessionWords[chunk.sessionId, default: []].append(next)

        // First few words also become the auto-title.
        if titles[chunk.sessionId] == nil,
           let words = perSessionWords[chunk.sessionId],
           words.count >= 5 {
            titles[chunk.sessionId] = words.prefix(5).joined(separator: " ").capitalized
        }
    }

    /// Live preview for the Live Activity (first ~6 words).
    func draftPreview(for sessionId: String) -> String? {
        guard let words = perSessionWords[sessionId], !words.isEmpty else { return nil }
        return words.prefix(6).joined(separator: " ") + (words.count > 6 ? "…" : "")
    }

    /// Full draft transcript when the session ends.
    func draftTranscript(for sessionId: String) -> String? {
        guard let words = perSessionWords[sessionId] else { return nil }
        return words.joined(separator: " ") + "."
    }

    /// Auto-generated title from the first few words.
    func generatedTitle(for sessionId: String) -> String? { titles[sessionId] }

    /// Mock of the server's canonical summary that arrives after upload.
    func canonicalSummary(for sessionId: String) -> String {
        """
        Brief planning conversation covering the next two product cycles. Three follow-ups identified for the team.
        """
    }

    func actionItems(for sessionId: String) -> [String] {
        [
            "Send draft brief to Akshay by Friday",
            "Schedule a sync with the firmware team",
            "Confirm the OTA rollout window for next week",
        ]
    }

    // MARK: - Seed

    private static let lorem: [String] = [
        "okay", "so", "the", "plan", "for", "this", "quarter", "is",
        "to", "ship", "the", "background", "drain", "first", "then",
        "the", "on-device", "fallback", "and", "finally", "the", "share",
        "sheet", "with", "reminders"
    ]
}
