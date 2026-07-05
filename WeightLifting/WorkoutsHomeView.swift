import SwiftUI
import SwiftData

struct WorkoutsHomeView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.accent) private var accent
    @AppStorage("deloadMode") private var deloadMode = false
    @Query(sort: \Workout.startDate, order: .reverse) private var workouts: [Workout]
    @State private var path: [Workout] = []

    private var activeWorkout: Workout? {
        workouts.first { $0.isActive }
    }

    private var completedWorkouts: [Workout] {
        workouts.filter { !$0.isActive }
    }

    /// Completed workouts grouped by month, newest month first.
    private var monthGroups: [(label: String, workouts: [Workout])] {
        let groups = Dictionary(grouping: completedWorkouts) { workout in
            Calendar.current.dateInterval(of: .month, for: workout.startDate)?.start ?? workout.startDate
        }
        return groups.keys.sorted(by: >).map { month in
            (month.formatted(.dateTime.month(.wide).year()), groups[month] ?? [])
        }
    }

    var body: some View {
        NavigationStack(path: $path) {
            List {
                Section {
                    startButton
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }

                if completedWorkouts.isEmpty {
                    ContentUnavailableView(
                        "No workouts yet",
                        systemImage: "figure.strengthtraining.traditional",
                        description: Text("Start a workout and add exercises as you go.")
                    )
                    .listRowBackground(Color.clear)
                } else {
                    ForEach(monthGroups, id: \.label) { group in
                        Section(group.label) {
                            ForEach(group.workouts) { workout in
                                NavigationLink(value: workout) {
                                    WorkoutRow(workout: workout)
                                }
                            }
                            .onDelete { offsets in
                                delete(offsets, in: group.workouts)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Workouts")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        deloadMode.toggle()
                    } label: {
                        Image(systemName: deloadMode ? "snowflake.circle.fill" : "snowflake")
                    }
                    .accessibilityLabel(deloadMode ? "Turn off de-load mode" : "Turn on de-load mode")
                    .accessibilityIdentifier("deloadToggle")
                }
            }
            .navigationDestination(for: Workout.self) { workout in
                WorkoutRouteView(workout: workout)
            }
        }
    }

    private var startButton: some View {
        Button {
            if let active = activeWorkout {
                path.append(active)
            } else {
                let workout = Workout()
                workout.isDeload = deloadMode
                context.insert(workout)
                path.append(workout)
            }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(activeWorkout == nil ? "Start Workout" : "Resume Workout")
                        .font(.title3.weight(.semibold))
                    if let active = activeWorkout {
                        Text("Started \(active.startDate.formatted(date: .omitted, time: .shortened))")
                            .font(.subheadline)
                            .opacity(0.85)
                    } else {
                        Text("Build it as you go")
                            .font(.subheadline)
                            .opacity(0.85)
                    }
                }
                Spacer()
                Image(systemName: activeWorkout == nil ? "plus.circle.fill" : "play.circle.fill")
                    .font(.system(size: 34))
            }
            .foregroundStyle(.white)
            .padding(20)
            .background(
                LinearGradient(
                    colors: [accent, accent.opacity(0.75)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: 18)
            )
        }
        .buttonStyle(.plain)
    }

    private func delete(_ offsets: IndexSet, in group: [Workout]) {
        for index in offsets {
            context.delete(group[index])
        }
        try? context.save()
    }
}

/// Routes a workout to the live editor or the read-only summary. Because
/// this view observes the model, resuming a finished workout switches the
/// pushed screen to the editor in place.
struct WorkoutRouteView: View {
    let workout: Workout

    var body: some View {
        if workout.isActive {
            ActiveWorkoutView(workout: workout)
        } else {
            WorkoutDetailView(workout: workout)
        }
    }
}

struct WorkoutRow: View {
    let workout: Workout

    private var exerciseNames: String {
        workout.sortedExercises.compactMap { $0.exercise?.name }.joined(separator: ", ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(workout.startDate.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))
                    .font(.headline)
                if workout.isDeload {
                    DeloadChip()
                }
                Spacer()
                if let end = workout.endDate {
                    Text(Fmt.duration(from: workout.startDate, to: end))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Text("\(workout.exercises.count) exercises · \(workout.totalSets) sets")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if !exerciseNames.isEmpty {
                Text(exerciseNames)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 2)
    }
}

struct DeloadChip: View {
    var body: some View {
        Text("DE-LOAD")
            .font(.caption2.weight(.bold))
            .foregroundStyle(.blue)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(.blue.opacity(0.15), in: Capsule())
    }
}
