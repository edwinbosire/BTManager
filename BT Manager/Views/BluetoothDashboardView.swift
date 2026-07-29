import SwiftUI

struct BluetoothPopoverView: View {
    let bluetooth: BluetoothManager
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        BluetoothDashboardView(
            bluetooth: bluetooth,
            presentation: .popover,
            openFullWindow: { openWindow(id: "main") }
        )
    }
}

struct BluetoothWindowView: View {
    let bluetooth: BluetoothManager

    var body: some View {
        BluetoothDashboardView(
            bluetooth: bluetooth,
            presentation: .window,
            openFullWindow: nil
        )
    }
}

struct BluetoothDashboardView: View {
    enum Presentation {
        case popover
        case window
    }

    @Bindable var bluetooth: BluetoothManager
    let presentation: Presentation
    let openFullWindow: (() -> Void)?

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()

            if let error = bluetooth.errorMessage {
                ErrorBanner(
                    message: error,
                    dismiss: { bluetooth.errorMessage = nil }
                )
                .padding(.horizontal, 12)
                .padding(.top, 10)
            }

            deviceList

            Divider()
            footer
        }
        .background(.regularMaterial)
        .sheet(item: $bluetooth.pairingChallenge) { challenge in
            PairingChallengeView(
                challenge: challenge,
                confirm: bluetooth.answerPairingConfirmation,
                dismissPasskey: bluetooth.dismissPasskey,
                cancel: bluetooth.cancelPairing
            )
        }
        .task {
            bluetooth.reloadPairedDevices()
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Bluetooth")
                    .font(.title3.weight(.semibold))

                Text(headerSubtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button {
                bluetooth.toggleScan()
            } label: {
                Label(
                    bluetooth.isScanning ? "Stop scan" : "Scan for devices",
                    systemImage: bluetooth.isScanning ? "stop.fill" : "arrow.clockwise"
                )
                .labelStyle(.iconOnly)
                .frame(width: 28, height: 28)
            }
            .buttonStyle(.borderless)
            .help(bluetooth.isScanning ? "Stop scanning" : "Scan for nearby devices")
            .accessibilityIdentifier("scanButton")
        }
        .padding(.horizontal, 14)
        .frame(height: 54)
    }

    private var deviceList: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                if bluetooth.devices.isEmpty {
                    emptyState
                } else {
                    DeviceSection(
                        title: "Connected",
                        devices: bluetooth.connectedDevices,
                        bluetooth: bluetooth
                    )
                    DeviceSection(
                        title: "Paired",
                        devices: bluetooth.pairedDevices,
                        bluetooth: bluetooth
                    )
                    DeviceSection(
                        title: "Nearby",
                        devices: bluetooth.nearbyDevices,
                        bluetooth: bluetooth
                    )
                }
            }
            .padding(12)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: bluetooth.isScanning
                  ? "dot.radiowaves.left.and.right"
                  : "antenna.radiowaves.left.and.right")
                .font(.system(size: 34))
                .foregroundStyle(.secondary)
                .symbolEffect(.pulse, isActive: bluetooth.isScanning)

            Text(bluetooth.isScanning ? "Looking for devices…" : "No devices yet")
                .font(.headline)

            Text(bluetooth.isScanning
                 ? "Keep your device nearby and place it in pairing mode."
                 : "Start a scan to find nearby keyboards, mice, headphones, and speakers.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 300)

            if !bluetooth.isScanning {
                Button("Scan for Devices") {
                    bluetooth.startScan()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 56)
    }

    private var footer: some View {
        HStack {
            Button("Bluetooth Settings") {
                bluetooth.openBluetoothSettings()
            }
            .buttonStyle(.link)

            Spacer()

            if let openFullWindow, presentation == .popover {
                Button("Open Full Window") {
                    openFullWindow()
                }
                .buttonStyle(.link)
            }
        }
        .font(.caption)
        .padding(.horizontal, 14)
        .frame(height: 38)
    }

    private var headerSubtitle: String {
        if bluetooth.isScanning {
            return "Scanning · \(bluetooth.devices.count) found"
        }
        let count = bluetooth.connectedDevices.count
        return count == 1 ? "1 device connected" : "\(count) devices connected"
    }
}

private struct DeviceSection: View {
    let title: String
    let devices: [BluetoothDeviceSnapshot]
    let bluetooth: BluetoothManager

    var body: some View {
        if !devices.isEmpty {
            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)

                ForEach(devices) { device in
                    DeviceRow(
                        snapshot: device,
                        operation: bluetooth.operation(for: device),
                        actionLabel: bluetooth.actionLabel(for: device),
                        action: { bluetooth.primaryAction(for: device) }
                    )
                }
            }
        }
    }
}

private struct ErrorBanner: View {
    let message: String
    let dismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)

            Text(message)
                .font(.caption)
                .frame(maxWidth: .infinity, alignment: .leading)

            Button(action: dismiss) {
                Image(systemName: "xmark")
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss error")
        }
        .padding(10)
        .background(.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct PairingChallengeView: View {
    let challenge: PairingChallenge
    let confirm: (Bool) -> Void
    let dismissPasskey: () -> Void
    let cancel: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "link.badge.plus")
                .font(.system(size: 34))
                .foregroundStyle(.tint)

            Text("Pair with \(challenge.deviceName)")
                .font(.title3.weight(.semibold))

            switch challenge.kind {
            case .confirmation(let number):
                Text("Confirm that this code matches the one shown on the device.")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                pairingCode(number)

                HStack {
                    Button("Codes Don’t Match", role: .cancel) {
                        confirm(false)
                    }
                    Spacer()
                    Button("Codes Match") {
                        confirm(true)
                    }
                    .buttonStyle(.borderedProminent)
                }

            case .passkey(let number):
                Text("Type this code on the Bluetooth device, then press Return.")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                pairingCode(number)

                HStack {
                    Button("Cancel", role: .cancel, action: cancel)
                    Spacer()
                    Button("Done", action: dismissPasskey)
                        .buttonStyle(.borderedProminent)
                }
            }
        }
        .padding(24)
        .frame(width: 360)
        .interactiveDismissDisabled()
    }

    private func pairingCode(_ value: UInt32) -> some View {
        Text(String(format: "%06u", value))
            .font(.system(size: 30, weight: .semibold, design: .monospaced))
            .tracking(4)
            .accessibilityLabel(
                String(format: "%06u", value)
                    .map(String.init)
                    .joined(separator: " ")
            )
    }
}
