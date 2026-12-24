import SwiftData
import SwiftUI

@main
struct StorageFixApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .tint(Theme.accent)
        }
        .modelContainer(for: [SnapshotRecord.self, PlanRecord.self, CleanupRecord.self, ActionRecord.self])
    }
}

struct RootView: View {
    @AppStorage("onboardingDone") private var onboardingDone = false
    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if onboardingDone {
                MainTabs()
            } else {
                OnboardingView { startDiagnosis in
                    model.showsDiagnosis = startDiagnosis
                    onboardingDone = true
                }
            }
        }
        .onAppear { model.refreshCapacity(context) }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { model.refreshCapacity(context) }
        }
    }
}

struct MainTabs: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        TabView {
            NavigationStack { HomeView() }
                .tabItem { Label("Home", systemImage: "house.fill") }
            NavigationStack { FixesView() }
                .tabItem { Label("Fixes", systemImage: "wrench.and.screwdriver.fill") }
            NavigationStack { ProgressScreen() }
                .tabItem { Label("Progress", systemImage: "chart.line.uptrend.xyaxis") }
        }
        .fullScreenCover(isPresented: $model.showsDiagnosis) { DiagnosisFlow() }
    }
}
