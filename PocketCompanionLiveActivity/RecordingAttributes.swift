//
//  RecordingAttributes.swift
//  PocketCompanionLiveActivity
//
//  Shared by host app (starts/updates the activity) and widget extension
//  (renders Lock Screen + Dynamic Island). Keep this file in BOTH targets.
//

import ActivityKit

public struct RecordingAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        public var elapsedSec: Int
        public var bytesReceived: Int
        public var chunksReceived: Int
        public var isLive: Bool                  // true: receiving notifies; false: draining backlog
        public var transcriptDraftPreview: String? // first few words from on-device WhisperKit
        public var connectionGood: Bool

        public init(elapsedSec: Int, bytesReceived: Int, chunksReceived: Int,
                    isLive: Bool, transcriptDraftPreview: String?, connectionGood: Bool) {
            self.elapsedSec = elapsedSec
            self.bytesReceived = bytesReceived
            self.chunksReceived = chunksReceived
            self.isLive = isLive
            self.transcriptDraftPreview = transcriptDraftPreview
            self.connectionGood = connectionGood
        }
    }

    public var sessionId: String
    public init(sessionId: String) { self.sessionId = sessionId }
}
