import AppKit
import SwiftUI

@main
struct OjosApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var model = AppModel()

    var body: some Scene {
        Window("Ojos", id: "main") {
            ContentView()
                .environmentObject(model)
                .frame(minWidth: 1040, minHeight: 680)
        }
        .defaultLaunchBehavior(.suppressed)
        .commands {
            CommandMenu("Automations") {
                Button("Apply Now") {
                    model.applyAutomations(reason: "menu command")
                }
                .keyboardShortcut("r", modifiers: [.command, .shift])

                Button("Refresh Displays") {
                    model.refreshDisplays()
                }
                .keyboardShortcut("r", modifiers: [.command, .option])
            }
        }

        MenuBarExtra("Ojos", systemImage: "display.2") {
            StatusMenuView()
                .environmentObject(model)
        }
        .menuBarExtraStyle(.menu)

        Settings {
            SettingsView()
                .environmentObject(model)
                .frame(width: 480)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        sender.setActivationPolicy(.accessory)
        return false
    }
}
