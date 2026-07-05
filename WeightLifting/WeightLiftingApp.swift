import SwiftUI
import SwiftData

@main
struct WeightLiftingApp: App {
    var body: some Scene {
        WindowGroup {
            RootTabView()
        }
        .modelContainer(for: [
            Exercise.self,
            Workout.self,
            WorkoutExercise.self,
            SetEntry.self,
            BodyWeightEntry.self,
        ])
    }
}

struct RootTabView: View {
    @Environment(\.modelContext) private var context
    @AppStorage("deloadMode") private var deloadMode = false

    private var accent: Color {
        deloadMode ? .blue : Color("AccentColor")
    }

    var body: some View {
        TabView {
            WorkoutsHomeView()
                .withDeloadBanner(deloadMode)
                .tabItem {
                    Label("Workouts", systemImage: "figure.strengthtraining.traditional")
                }
            ExercisesView()
                .withDeloadBanner(deloadMode)
                .tabItem {
                    Label("Exercises", systemImage: "dumbbell.fill")
                }
            BodyWeightView()
                .withDeloadBanner(deloadMode)
                .tabItem {
                    Label("Body Weight", systemImage: "scalemass.fill")
                }
            CalendarView()
                .withDeloadBanner(deloadMode)
                .tabItem {
                    Label("Calendar", systemImage: "calendar")
                }
        }
        .tint(accent)
        .environment(\.accent, accent)
        .task {
            Seeder.seedIfNeeded(context)
            Seeder.seedDemoIfRequested(context)
        }
    }
}

/// Floating pill above the tab bar while de-load mode is on.
struct DeloadBannerModifier: ViewModifier {
    let isOn: Bool

    func body(content: Content) -> some View {
        content.safeAreaInset(edge: .bottom, spacing: 8) {
            if isOn {
                HStack(spacing: 6) {
                    Image(systemName: "snowflake")
                    Text("De-load week — go light, recover")
                        .accessibilityIdentifier("deloadBanner")
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(.blue.gradient, in: Capsule())
                .shadow(color: .blue.opacity(0.3), radius: 6, y: 2)
            }
        }
    }
}

extension View {
    func withDeloadBanner(_ isOn: Bool) -> some View {
        modifier(DeloadBannerModifier(isOn: isOn))
    }
}
