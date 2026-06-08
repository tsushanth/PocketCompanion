//
//  PocketPeripheral.swift
//  PocketCompanion
//
//  Abstraction over the Pocket hardware peripheral. The real implementation
//  would be a CBPeripheralDelegate consuming notify characteristics; the
//  protocol below is what the SessionRecorder consumes regardless of
//  whether the source is real Core Bluetooth or the simulator-friendly
//  MockPocketPeripheral.
//
//  Why a protocol: lets us unit-test the recording state machine (Live
//  Activity start / chunk arrival / session end) without needing a paired
//  device in the simulator. When the real Pocket BLE service UUIDs and
//  characteristic layout are known, ConnectedPocketPeripheral (not yet
//  written) implements the same protocol against CoreBluetooth.
//

import Foundation
import Observation

protocol PocketPeripheralDelegate: AnyObject {
    func peripheralDidStartSession(_ id: String)
    func peripheral(_ id: String, didReceive chunk: AudioChunk)
    func peripheralDidEndSession(_ id: String, durationSec: Double)
}

protocol PocketPeripheral: AnyObject {
    var connectionState: PocketConnectionState { get }
    var delegate: PocketPeripheralDelegate? { get set }

    func startScanning()
    func stopScanning()
    func disconnect()
}

enum PocketConnectionState: String {
    case disconnected
    case scanning
    case connecting
    case connected
}
