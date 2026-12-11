import SwiftUI

enum AppTab: Hashable {
    case week
    case report
    case settings
}

struct RootTabView: View {
    @Bindable var store: PebbleStore
    @Environment(\.scenePhase) private var scenePhase
    @State private var selectedTab: AppTab = .week

    var body: some View {
        TabView(selection: $selectedTab) {
            WeekScreen(store: store)
                .tabItem {
                    Label("Week", systemImage: "calendar")
                }
                .tag(AppTab.week)

            ReportScreen(store: store)
                .tabItem {
                    Label("Report", systemImage: "chart.bar.xaxis")
                }
                .tag(AppTab.report)

            SettingsScreen(store: store)
                .tabItem {
                    Label("Settings", systemImage: "slider.horizontal.3")
                }
                .tag(AppTab.settings)
        }
        .tint(Theme.accent)
        .onChange(of: selectedTab) { oldTab, newTab in
            if oldTab == .report && newTab != .report {
                store.resetReportVisibility()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                store.refreshTodayIfNeeded()
            } else if phase == .background {
                store.resetReportVisibility()
            }
        }
    }
}
