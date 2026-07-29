import AppKit
import Foundation
import IOBluetooth
import Observation

enum BluetoothOperationState: Equatable {
    case pairing
    case connecting
    case disconnecting

    var label: String {
        switch self {
        case .pairing: "Pairing…"
        case .connecting: "Connecting…"
        case .disconnecting: "Disconnecting…"
        }
    }
}

struct PairingChallenge: Identifiable {
    enum Kind {
        case confirmation(number: UInt32)
        case passkey(number: UInt32)
    }

    let id = UUID()
    let deviceName: String
    let kind: Kind
}

@Observable
final class BluetoothManager: NSObject {
    private(set) var devices: [BluetoothDeviceSnapshot] = []
    private(set) var isScanning = false
    private(set) var operations: [String: BluetoothOperationState] = [:]
    var errorMessage: String?
    var pairingChallenge: PairingChallenge?

    @ObservationIgnored private var knownDevices: [String: IOBluetoothDevice] = [:]
    @ObservationIgnored private var inquiry: IOBluetoothDeviceInquiry?
    @ObservationIgnored private var activePairing: IOBluetoothDevicePair?
    @ObservationIgnored private var activePairingDeviceID: String?
    @ObservationIgnored private var connectAfterPairing = false
    @ObservationIgnored private var refreshTimer: Timer?

    override init() {
        super.init()
        reloadPairedDevices()
        refreshTimer = Timer.scheduledTimer(
            withTimeInterval: 2,
            repeats: true
        ) { [weak self] _ in
            self?.refreshSnapshots()
        }
    }

    deinit {
        refreshTimer?.invalidate()
        inquiry?.stop()
        activePairing?.stop()
    }

    var connectedDevices: [BluetoothDeviceSnapshot] {
        devices.filter(\.isConnected)
    }

    var pairedDevices: [BluetoothDeviceSnapshot] {
        devices.filter { $0.isPaired && !$0.isConnected }
    }

    var nearbyDevices: [BluetoothDeviceSnapshot] {
        devices.filter { !$0.isPaired }
    }

    var menuBarSymbol: String {
        if isScanning {
            return "dot.radiowaves.left.and.right"
        }
        return connectedDevices.isEmpty
            ? "antenna.radiowaves.left.and.right"
            : "antenna.radiowaves.left.and.right.circle.fill"
    }

    var menuBarAccessibilityValue: String {
        if isScanning {
            return "Scanning"
        }
        let count = connectedDevices.count
        return count == 1 ? "1 device connected" : "\(count) devices connected"
    }

    func reloadPairedDevices() {
        let paired = IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] ?? []
        for device in paired {
            knownDevices[identifier(for: device)] = device
        }
        refreshSnapshots()
    }

    func toggleScan() {
        isScanning ? stopScan() : startScan()
    }

    func startScan() {
        guard inquiry == nil else { return }
        errorMessage = nil

        guard let inquiry = IOBluetoothDeviceInquiry(delegate: self) else {
            errorMessage = "BT Manager could not start a Bluetooth scan."
            return
        }

        inquiry.inquiryLength = 10
        inquiry.updateNewDeviceNames = true

        let result = inquiry.start()
        guard result == kIOReturnSuccess else {
            errorMessage = message(
                for: result,
                fallback: "Bluetooth scanning could not start."
            )
            return
        }

        self.inquiry = inquiry
        isScanning = true
    }

    func stopScan() {
        inquiry?.stop()
        inquiry = nil
        isScanning = false
    }

    func primaryAction(for snapshot: BluetoothDeviceSnapshot) {
        if snapshot.isConnected {
            disconnect(snapshot)
        } else if snapshot.isPaired {
            connect(snapshot)
        } else {
            pair(snapshot, thenConnect: true)
        }
    }

    func pair(_ snapshot: BluetoothDeviceSnapshot, thenConnect: Bool = true) {
        guard activePairing == nil else {
            errorMessage = "Finish the current pairing attempt before pairing another device."
            return
        }

        stopScan()
        errorMessage = nil

        guard let pairing = IOBluetoothDevicePair(device: snapshot.device) else {
            errorMessage = "BT Manager could not create a pairing session."
            return
        }

        pairing.delegate = self
        activePairing = pairing
        activePairingDeviceID = snapshot.id
        connectAfterPairing = thenConnect
        operations[snapshot.id] = .pairing

        let result = pairing.start()
        if result != kIOReturnSuccess {
            finishPairing()
            errorMessage = message(for: result, fallback: "Pairing could not start.")
        }
    }

    func cancelPairing() {
        activePairing?.stop()
        finishPairing()
    }

    func answerPairingConfirmation(matches: Bool) {
        activePairing?.replyUserConfirmation(matches)
        pairingChallenge = nil
        if !matches {
            cancelPairing()
        }
    }

    func dismissPasskey() {
        pairingChallenge = nil
    }

    func connect(_ snapshot: BluetoothDeviceSnapshot) {
        guard operations[snapshot.id] == nil else { return }
        errorMessage = nil
        operations[snapshot.id] = .connecting

        let result = snapshot.device.openConnection(self)
        if result != kIOReturnSuccess {
            operations[snapshot.id] = nil
            errorMessage = message(for: result, fallback: "Could not connect to \(snapshot.name).")
        }
    }

    func disconnect(_ snapshot: BluetoothDeviceSnapshot) {
        guard operations[snapshot.id] == nil else { return }
        errorMessage = nil
        operations[snapshot.id] = .disconnecting

        let device = snapshot.device
        let identifier = snapshot.id
        let name = snapshot.name

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let result = device.closeConnection()
            DispatchQueue.main.async {
                self?.operations[identifier] = nil
                self?.refreshSnapshots()
                if result != kIOReturnSuccess {
                    self?.errorMessage = self?.message(
                        for: result,
                        fallback: "Could not disconnect from \(name)."
                    )
                }
            }
        }
    }

    func openBluetoothSettings() {
        guard let url = URL(
            string: "x-apple.systempreferences:com.apple.BluetoothSettings"
        ) else { return }
        NSWorkspace.shared.open(url)
    }

    func operation(for snapshot: BluetoothDeviceSnapshot) -> BluetoothOperationState? {
        operations[snapshot.id]
    }

    func actionLabel(for snapshot: BluetoothDeviceSnapshot) -> String {
        if snapshot.isConnected { return "Disconnect" }
        if snapshot.isPaired { return "Connect" }
        return "Pair"
    }

    private func identifier(for device: IOBluetoothDevice) -> String {
        device.addressString ?? "device-\(device.hash)"
    }

    private func refreshSnapshots() {
        let paired = IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] ?? []
        for device in paired {
            knownDevices[identifier(for: device)] = device
        }

        devices = knownDevices.values
            .map(BluetoothDeviceSnapshot.init)
            .sorted { lhs, rhs in
                if lhs.isConnected != rhs.isConnected {
                    return lhs.isConnected
                }
                if lhs.isPaired != rhs.isPaired {
                    return lhs.isPaired
                }
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }
    }

    private func finishPairing() {
        if let activePairingDeviceID {
            operations[activePairingDeviceID] = nil
        }
        activePairing?.delegate = nil
        activePairing = nil
        activePairingDeviceID = nil
        pairingChallenge = nil
        connectAfterPairing = false
        reloadPairedDevices()
    }

    private func message(for result: IOReturn, fallback: String) -> String {
        "\(fallback) (Bluetooth error \(result))"
    }
}

extension BluetoothManager: IOBluetoothDeviceInquiryDelegate {
    func deviceInquiryStarted(_ sender: IOBluetoothDeviceInquiry) {
        isScanning = true
    }

    func deviceInquiryDeviceFound(
        _ sender: IOBluetoothDeviceInquiry,
        device: IOBluetoothDevice
    ) {
        knownDevices[identifier(for: device)] = device
        refreshSnapshots()
    }

    func deviceInquiryDeviceNameUpdated(
        _ sender: IOBluetoothDeviceInquiry,
        device: IOBluetoothDevice,
        devicesRemaining: UInt32
    ) {
        knownDevices[identifier(for: device)] = device
        refreshSnapshots()
    }

    func deviceInquiryComplete(
        _ sender: IOBluetoothDeviceInquiry,
        error: IOReturn,
        aborted: Bool
    ) {
        inquiry = nil
        isScanning = false
        refreshSnapshots()

        if error != kIOReturnSuccess && !aborted {
            errorMessage = message(for: error, fallback: "Bluetooth scanning ended unexpectedly.")
        }
    }
}

extension BluetoothManager: IOBluetoothDevicePairDelegate {
    func devicePairingUserConfirmationRequest(
        _ sender: Any,
        numericValue: BluetoothNumericValue
    ) {
        let deviceName = activePairing?.device().name ?? "Bluetooth device"
        pairingChallenge = PairingChallenge(
            deviceName: deviceName,
            kind: .confirmation(number: UInt32(numericValue))
        )
    }

    func devicePairingUserPasskeyNotification(
        _ sender: Any,
        passkey: BluetoothPasskey
    ) {
        let deviceName = activePairing?.device().name ?? "Bluetooth device"
        pairingChallenge = PairingChallenge(
            deviceName: deviceName,
            kind: .passkey(number: UInt32(passkey))
        )
    }

    func devicePairingPINCodeRequest(_ sender: Any) {
        errorMessage = "This device requires a legacy PIN. Pair it in System Settings for this first release."
        cancelPairing()
    }

    func devicePairingFinished(_ sender: Any, error: IOReturn) {
        let shouldConnect = connectAfterPairing
        let pairedDevice = activePairing?.device()
        let deviceName = pairedDevice?.name ?? "the device"

        finishPairing()

        guard error == kIOReturnSuccess else {
            errorMessage = message(for: error, fallback: "Could not pair with \(deviceName).")
            return
        }

        if shouldConnect, let pairedDevice {
            let snapshot = BluetoothDeviceSnapshot(device: pairedDevice)
            connect(snapshot)
        }
    }
}

extension BluetoothManager {
    @objc(connectionComplete:status:)
    func connectionComplete(_ device: IOBluetoothDevice, status: IOReturn) {
        let id = identifier(for: device)
        operations[id] = nil
        knownDevices[id] = device
        refreshSnapshots()

        if status != kIOReturnSuccess && !device.isConnected() {
            errorMessage = message(
                for: status,
                fallback: "Could not connect to \(device.name ?? "the device")."
            )
        }
    }
}
