import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }
}

@main
struct BTManagerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var bluetooth = BluetoothManager()

    var body: some Scene {
        MenuBarExtra {
            BluetoothPopoverView(bluetooth: bluetooth)
                .frame(width: 380, height: 540)
        } label: {
            Label("BT Manager", systemImage: bluetooth.menuBarSymbol)
                .accessibilityLabel("Bluetooth Manager")
                .accessibilityValue(bluetooth.menuBarAccessibilityValue)
        }
        .menuBarExtraStyle(.window)

        WindowGroup("BT Manager", id: "main") {
            BluetoothWindowView(bluetooth: bluetooth)
                .frame(minWidth: 560, minHeight: 520)
        }
        .defaultSize(width: 700, height: 620)
        .windowResizability(.contentMinSize)
    }
}
