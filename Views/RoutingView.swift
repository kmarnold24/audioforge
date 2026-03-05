// RoutingView.swift — Visual patch bay for audio routing (Loopback equivalent)
// Phase 4 — stub only until HAL plugin is implemented

import SwiftUI

struct RoutingView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        VStack {
            ContentUnavailableView(
                "Routing — Phase 4",
                systemImage: "arrow.triangle.branch",
                description: Text("Virtual devices and patch bay available after HAL plugin is installed.")
            )

            // TODO Phase 4:
            // - Left column: sources (tapped processes, physical input devices)
            // - Center: connection lines (drag to connect)
            // - Right column: destinations (virtual devices, physical outputs)
            // Each connection = AudioRoute in appState.audioRoutes
        }
        .navigationTitle("Routing")
    }
}
