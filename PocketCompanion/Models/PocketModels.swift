//
//  PocketModels.swift
//  PocketCompanion
//
//  Domain shapes for the demo. Maps to the public Pocket UX: press the
//  hardware side button → a Session starts on-device → audio chunks
//  accumulate → phone drains them over BLE → server transcribes/summarizes.
//
//  Schema here matches what the iOS app needs to model locally — when the
//  real Pocket BLE characteristic layout is shared (or reverse-engineered),
//  the only file that should change is MockPocketPeripheral.
//

import Foundation

/// A Session = one press-to-record interaction. Created the moment the
/// hardware button is pressed, finalized when the device says it's done
/// sending chunks.
struct Session: Identifiable, Codable, Hashable {
    let id: String
    let startedAt: Date
    var endedAt: Date?
    var totalBytes: Int          // accumulated audio bytes drained from device
    var durationSec: Double      // duration as reported by the peripheral
    var transcriptStatus: TranscriptStatus
    var transcript: String?
    var summary: String?
    var actionItems: [String]
    var title: String?           // short generated title, surfaced in list view

    var isActive: Bool { endedAt == nil }
}

enum TranscriptStatus: String, Codable {
    case pending          // chunks landing, no transcript yet
    case onDeviceDraft    // WhisperKit draft available
    case serverFinal      // server summary back, replaces draft
    case failed
}

/// A chunk of compressed audio delivered over a BLE notify characteristic.
/// In the real device this is Opus or similar; here we model as raw bytes.
struct AudioChunk: Identifiable, Hashable {
    let id: String
    let sessionId: String
    let sequence: Int
    let durationSec: Double
    let payload: Data
}
