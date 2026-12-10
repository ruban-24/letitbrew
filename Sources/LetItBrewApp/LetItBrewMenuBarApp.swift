import AppKit
import LetItBrewAppCore
import SwiftUI

enum LetItBrewRuntimeLaunchMode {
    static let current: LetItBrewLaunchMode = {
#if DEBUG
        LetItBrewLaunchMode(
            arguments: CommandLine.arguments,
            allowsDesignPreview: true
        )
#else
        LetItBrewLaunchMode(
            arguments: CommandLine.arguments,
            allowsDesignPreview: false
        )
#endif
    }()
}

@main
enum LetItBrewApplication {
    @MainActor
    static func main() {
#if DEBUG
        if LetItBrewRuntimeLaunchMode.current == .designPreviewSettings {
            LetItBrewSettingsPreviewApp.main()
            return
        }
#endif
        if LetItBrewRuntimeLaunchMode.current.constructsOrdinaryScenes {
            LetItBrewMenuBarApp.main()
        } else {
            LetItBrewCommandApp.main()
        }
    }
}

private struct LetItBrewMenuBarApp: App {
    @NSApplicationDelegateAdaptor(LetItBrewBootstrap.self) private var bootstrap
    @StateObject private var model = LetItBrewAppModel()

    var body: some Scene {
        MenuBarExtra(isInserted: Binding(
            get: {
                UninstallStatusItemPresentationPolicy.isInserted(
                    state: model.uninstallState,
                    reportIsPresented: model.uninstallReportIsPresented
                )
            },
            set: { _ in }
        )) {
            MenuBarContentView()
                .environmentObject(model)
        } label: {
            MenuBarStatusIcon(
                icon: model.menuBarIcon,
                state: model.iconState,
                toolTip: model.menuBarToolTip
            )
                .accessibilityLabel(model.menuBarAccessibilityLabel)
                .onReceive(NotificationCenter.default.publisher(
                    for: NSApplication.didBecomeActiveNotification
                )) { _ in
                    model.applicationDidBecomeActive()
                }
                .onReceive(NotificationCenter.default.publisher(
                    for: Notification.Name.NSProcessInfoPowerStateDidChange
                )) { _ in
                    model.refreshNow()
                }
        }
        .menuBarExtraStyle(.window)

        Settings {
            LetItBrewSettingsView()
                .environmentObject(model)
        }
    }
}

private struct LetItBrewCommandApp: App {
    @NSApplicationDelegateAdaptor(LetItBrewBootstrap.self) private var bootstrap

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

#if DEBUG
private struct LetItBrewSettingsPreviewApp: App {
    @NSApplicationDelegateAdaptor(LetItBrewBootstrap.self) private var bootstrap
    @StateObject private var model = LetItBrewAppModel.designPreview()

    var body: some Scene {
        Window("Let It Brew Settings Preview", id: SettingsPreviewLauncher.id) {
            SettingsPreviewLauncher()
        }

        Settings {
            LetItBrewSettingsView(initialPane: SettingsPane(
                rawValue: ProcessInfo.processInfo.environment["LETITBREW_DESIGN_PREVIEW_PANE"] ?? ""
            ) ?? .general)
            .environmentObject(model)
        }
    }
}

private struct SettingsPreviewLauncher: View {
    static let id = "settings-preview-launcher"
    @Environment(\.openSettings) private var openSettings
    @Environment(\.dismissWindow) private var dismissWindow

    var body: some View {
        Color.clear
            .frame(width: 1, height: 1)
            .onAppear {
                NSApplication.shared.setActivationPolicy(.regular)
                NSApplication.shared.activate(ignoringOtherApps: true)
                openSettings()
                dismissWindow(id: Self.id)
            }
    }
}
#endif
