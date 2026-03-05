// AudioForgeApp.swift — @main entry point
// TODO: Wire up PluginInstaller check on launch

import SwiftUI

@main
struct AudioForgeApp: App {
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appState)
                .frame(minWidth: 700, minHeight: 500)
        }
        .windowStyle(.hiddenTitleBar)
        .commands {
            // TODO: Add menu commands (refresh device list, about, etc.)
        }
    }
}
