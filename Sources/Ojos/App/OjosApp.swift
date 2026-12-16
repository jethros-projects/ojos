import OjosCore
import SwiftUI

@main
struct OjosApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    private let model: SetupModel
    private let login: LoginItem

    init() {
        let home = FileManager.default.homeDirectoryForCurrentUser
        model = SetupModel(controller: MacDisplays(), config: home.appending(path: ".config"))
        login = LoginItem(service: SystemLogin(), home: home, defaults: .standard)
    }

    var body: some Scene {
        Window("Ojos", id: "main") {
            ContentView(model: model)
                .onAppear { delegate.setupWindowOpen = true }
                .onDisappear { delegate.setupWindowOpen = false }
                .frame(minWidth: 720, minHeight: 480)
                .toolbar {
                    if #available(macOS 26, *) {
                        ToolbarSpacer()
                    } else {
                        ToolbarItem(placement: .principal) { Spacer() }
                    }
                }
                .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        }
        .defaultSize(width: 900, height: 572)
        .windowToolbarStyle(.unified(showsTitle: false))
        .windowBackgroundDragBehavior(.enabled)
        .defaultLaunchBehavior(.suppressed)
        .restorationBehavior(.disabled)
        .commands {
            if model.renaming == nil {
                CommandGroup(replacing: .undoRedo) {
                    Button("Undo Last Change", action: model.undoLastChange)
                        .keyboardShortcut("z")
                        .disabled(!model.canUndo || model.busy || model.fileError != nil)
                }
            }
        }
        .onChange(of: model.notice, initial: true) {
            delegate.presentNotice(model)
        }

        MenuBarExtra {
            StatusMenu()
        } label: {
            let problem = model.fileError != nil || model.displayError != nil || model.current?.unavailable != nil
            Label {
                Text("Ojos")
            } icon: {
                if problem {
                    Image(systemName: "exclamationmark.triangle")
                } else {
                    Image(nsImage: .ojosMenuBar).renderingMode(.template)
                }
            }
            .accessibilityLabel("Ojos")
        }
        .menuBarExtraStyle(.menu)

        Settings {
            SettingsView(model: model, login: login)
                .frame(width: 470)
        }
        .commandsReplaced {
            CommandGroup(replacing: .appSettings) {
                SettingsLink { Text("Settings") }
                    .keyboardShortcut(",")
            }
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    var setupWindowOpen = false
    private var panel: NSPanel?
    private var dismissal: Task<Void, Never>?

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        sender.setActivationPolicy(.accessory)
        return false
    }

    func presentNotice(_ model: SetupModel) {
        dismissal?.cancel()
        panel?.orderOut(nil)
        panel = nil
        guard let notice = model.notice else { return }
        dismissal = Task {
            do { try await Task.sleep(for: .seconds(7)) } catch { return }
            model.dismissNotice()
        }
        guard !setupWindowOpen || !NSApp.isActive, let screen = NSScreen.main else { return }
        let view = NSHostingView(rootView: NoticeView(model: model, notice: notice))
        let frame = screen.visibleFrame
        let size = view.fittingSize
        let rect = NSRect(x: frame.midX - size.width / 2, y: frame.minY + 18, width: size.width, height: size.height)
        let panel = NSPanel(contentRect: rect, styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        panel.contentView = view
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hidesOnDeactivate = false
        panel.level = .floating
        panel.orderFrontRegardless()
        self.panel = panel
    }
}

struct NoticeView: View {
    let model: SetupModel
    let notice: SetupModel.Notice

    var body: some View {
        HStack(spacing: 12) {
            Text(notice.text).lineLimit(2)
            switch notice.action {
            case .save: Button("Save", action: model.saveCurrent)
            case .undo: Button("Undo", action: model.undoLastChange).disabled(model.busy)
            case .dismiss: Button("OK", action: model.dismissNotice)
            }
        }
        .padding(8)
        .padding(.leading, 8)
        .background(.regularMaterial, in: Capsule())
        .frame(maxWidth: 540)
    }
}
