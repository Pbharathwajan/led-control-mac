import SwiftUI

@main
struct LEDControlApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra("LED Control", systemImage: "lightbulb.fill") {
            MenuContentView(ble: appDelegate.ble)
        }
        .menuBarExtraStyle(.window)
    }
}

/// Owns the BLE manager so it is created at launch (not lazily when the menu first
/// opens), which starts CoreBluetooth and connects in the background immediately.
final class AppDelegate: NSObject, NSApplicationDelegate {
    let ble = BLEManager()
    func applicationDidFinishLaunching(_ notification: Notification) {
        _ = ble
    }
}
