//
//  PocketCompanionApp.swift
//  PocketCompanion
//

import SwiftUI

@main
struct PocketCompanionApp: App {
    @State private var recorder = SessionRecorder.shared

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(recorder)
                .task {
                    recorder.startScanning()
                }
        }
    }
}
