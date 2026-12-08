import LoupeSettings
import LoupeUI
import SwiftUI

@main
struct LoupeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra {
            MenuContent(coordinator: appDelegate.coordinator, settings: appDelegate.coordinator.settings)
        } label: {
            Image(nsImage: LogoArtwork.menuBarImage())
                .accessibilityLabel(AppEnvironment.current.displayName)
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let coordinator = AppCoordinator(environment: .current)

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        coordinator.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        coordinator.stop()
    }
}

struct MenuContent: View {
    @ObservedObject var coordinator: AppCoordinator
    @ObservedObject var settings: SettingsStore

    var body: some View {
        if coordinator.environment.isDemo {
            Text("Modo demo · sin API reales ni permisos")
        }
        Button("Capturar región   \(settings.hotkey.displayString)") { coordinator.beginCapture() }
        if let error = coordinator.hotkeyError {
            Text("⚠︎ \(error)")
        }
        Button("Historial…") { coordinator.showHistory() }
        Divider()
        Button("Ajustes…") { coordinator.showSettings() }
            .keyboardShortcut(",")
        Button("Salir de \(coordinator.environment.displayName)") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }
}
