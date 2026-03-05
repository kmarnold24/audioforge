// ContentView.swift — Root tab container

import SwiftUI

struct ContentView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        NavigationSplitView {
            // Sidebar navigation
            List(AppState.Tab.allCases, id: \.self, selection: $appState.selectedTab) { tab in
                Label(tab.rawValue, systemImage: tab.icon)
                    .tag(tab)
            }
            .navigationSplitViewColumnWidth(160)
        } detail: {
            Group {
                switch appState.selectedTab {
                case .mixer:    MixerView()
                case .routing:  RoutingView()
                case .recorder: RecorderView()
                }
            }
        }
        .toolbar {
            ToolbarItem(placement: .automatic) {
                Button(action: { appState.refreshProcesses() }) {
                    Image(systemName: "arrow.clockwise")
                }
                .help("Refresh audio process list")
            }
            // TODO: Plugin install status indicator
        }
    }
}

extension AppState.Tab {
    var icon: String {
        switch self {
        case .mixer:    return "slider.horizontal.3"
        case .routing:  return "arrow.triangle.branch"
        case .recorder: return "record.circle"
        }
    }
}
