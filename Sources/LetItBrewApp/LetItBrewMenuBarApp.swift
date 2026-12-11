import AppKit
import LetItBrewAppCore
import LetItBrewDaemonCore
import SwiftUI

enum LetItBrewRuntimeLaunchMode {
    static let current: LetItBrewLaunchMode = {
        let runsFromApplications = BackgroundServiceEligibility.mayManageBackgroundServices(
            bundleURL: Bundle.main.bundleURL,
            bundleIdentifier: Bundle.main.bundleIdentifier
        )
#if DEBUG
        return LetItBrewLaunchMode(
            arguments: CommandLine.arguments,
            allowsDesignPreview: true,
            runsFromApplications: runsFromApplications,
            requiresApplications: false
        )
#else
        return LetItBrewLaunchMode(
            arguments: CommandLine.arguments,
            allowsDesignPreview: false,
            runsFromApplications: runsFromApplications,
            requiresApplications: true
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
            get: { model.snoozyIsShown && model.snoozyPlacement == .menuBar },
            set: { _ in }
        )) {
            MenuBarContentView()
                .environmentObject(model)
        } label: {
            MenuBarStatusIcon(
                look: model.look,
                mood: model.mood,
                toolTip: model.menuBarToolTip
            )
                .accessibilityLabel(model.menuBarAccessibilityLabel)
                .refreshesOnActivationAndPowerChanges(model)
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
    @StateObject private var model = LetItBrewAppModel.designPreview(settings: DesignPreviewSettingsState.requested)

    var body: some Scene {
        Window("Snoozy Settings Preview", id: SettingsPreviewLauncher.id) {
            SettingsPreviewLauncher()
        }

        Settings {
            LetItBrewSettingsView(
                initialPane: SettingsPane(
                    rawValue: ProcessInfo.processInfo.environment["LETITBREW_DESIGN_PREVIEW_PANE"] ?? ""
                ) ?? .general,
                showsPhoneSetup: DesignPreviewSettingsState.requested == .phone
            )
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
