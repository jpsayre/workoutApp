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

    var body: some View {
        TabView {
            WorkoutsHomeView()
                .tabItem {
                    Label("Workouts", systemImage: "figure.strengthtraining.traditional")
                }
            ExercisesView()
                .tabItem {
                    Label("Exercises", systemImage: "dumbbell.fill")
                }
            BodyWeightView()
                .tabItem {
                    Label("Body Weight", systemImage: "scalemass.fill")
                }
        }
        .task {
            Seeder.seedIfNeeded(context)
            Seeder.seedDemoIfRequested(context)
        }
    }
}
