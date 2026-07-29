import Foundation
import IOBluetooth

struct BluetoothDeviceSnapshot: Identifiable {
    let id: String
    let device: IOBluetoothDevice
    let name: String
    let address: String?
    let isPaired: Bool
    let isConnected: Bool
    let rawRSSI: Int?
    let classOfDevice: UInt32
    let lastSeen: Date?

    init(device: IOBluetoothDevice) {
        self.device = device
        name = device.name?.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty
            ?? "Unnamed device"
        address = device.addressString
        id = address ?? "device-\(device.hash)"
        isPaired = device.isPaired()
        isConnected = device.isConnected()

        let rssi = Int(device.rawRSSI())
        rawRSSI = isConnected && rssi != 127 ? rssi : nil
        classOfDevice = UInt32(device.classOfDevice)
        lastSeen = device.recentAccessDate()
    }

    var category: BluetoothDeviceCategory {
        BluetoothDeviceCategory(classOfDevice: classOfDevice)
    }

    var statusText: String {
        if isConnected {
            if let rawRSSI {
                return "Connected · \(rawRSSI) dBm"
            }
            return "Connected"
        }
        return isPaired ? "Paired" : "Nearby"
    }
}

enum BluetoothDeviceCategory {
    case computer
    case phone
    case audio
    case keyboard
    case mouse
    case keyboardMouse
    case wearable
    case controller
    case unknown

    init(classOfDevice: UInt32) {
        let major = (classOfDevice >> 8) & 0x1F
        let minor = (classOfDevice >> 2) & 0x3F

        switch major {
        case 0x01:
            self = .computer
        case 0x02:
            self = .phone
        case 0x04:
            self = .audio
        case 0x05:
            let peripheralType = (minor >> 4) & 0x03
            switch peripheralType {
            case 0x01: self = .keyboard
            case 0x02: self = .mouse
            case 0x03: self = .keyboardMouse
            default: self = .controller
            }
        case 0x07:
            self = .wearable
        default:
            self = .unknown
        }
    }

    var symbolName: String {
        switch self {
        case .computer: "laptopcomputer"
        case .phone: "iphone"
        case .audio: "headphones"
        case .keyboard: "keyboard"
        case .mouse: "computermouse"
        case .keyboardMouse: "keyboard.badge.ellipsis"
        case .wearable: "applewatch"
        case .controller: "gamecontroller"
        case .unknown: "dot.radiowaves.left.and.right"
        }
    }
}

private extension String {
    var nonEmpty: String? {
        isEmpty ? nil : self
    }
}
