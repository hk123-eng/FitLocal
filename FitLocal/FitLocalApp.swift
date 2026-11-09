import SwiftUI
import SwiftData

@main
struct FitLocalApp: App {
    @StateObject private var settings = SettingsStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(settings)
        }
        .modelContainer(for: [WorkoutRecord.self, SetRecord.self])
    }
}

@MainActor
struct RootView: View {
    @EnvironmentObject private var settings: SettingsStore

    var body: some View {
        if !settings.settings.acceptedDisclaimer {
            DisclaimerView()
        } else if !settings.settings.hasCompletedProfile {
            NavigationStack {
                ProfileView(isOnboarding: true)
            }
        } else {
            TabView {
                TrainView()
                    .tabItem { Label("Train", systemImage: "figure.run") }
                LibraryView()
                    .tabItem { Label("Exercises", systemImage: "list.bullet.rectangle") }
                HistoryView()
                    .tabItem { Label("History", systemImage: "clock.arrow.circlepath") }
                ProgressScreen()
                    .tabItem { Label("Progress", systemImage: "chart.bar") }
                NavigationStack {
                    ProfileView(isOnboarding: false)
                }
                .tabItem { Label("Profile", systemImage: "person.crop.circle") }
            }
        }
    }
}
