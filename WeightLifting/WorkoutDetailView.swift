import SwiftUI
import SwiftData

/// Read-only summary of a completed workout.
struct WorkoutDetailView: View {
    let workout: Workout
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var allWorkouts: [Workout]
    @State private var showingDeleteConfirm = false

    private var hasActiveWorkout: Bool {
        allWorkouts.contains { $0.isActive }
    }

    var body: some View {
        List {
            Section {
                if workout.isDeload {
                    Label("De-load workout", systemImage: "snowflake")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.blue)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Color.blue.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }
                HStack(spacing: 10) {
                    StatTile(label: "Exercises", value: "\(workout.exercises.count)")
                    StatTile(label: "Sets", value: "\(workout.totalSets)")
                    StatTile(
                        label: "Duration",
                        value: workout.endDate.map { Fmt.duration(from: workout.startDate, to: $0) } ?? "—"
                    )
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }

            ForEach(workout.sortedExercises) { entry in
                Section {
                    ForEach(entry.sortedSets) { set in
                        HStack {
                            Text("Set \(set.order + 1)")
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(set.display(asDuration: entry.tracksDuration))
                                .font(.system(.body, design: .rounded, weight: .medium))
                        }
                    }
                } header: {
                    HStack {
                        Text(entry.exercise?.name ?? "Exercise")
                        Spacer()
                        if let best = entry.bestDisplay {
                            Text("Top: \(best)")
                        }
                    }
                }
            }
        }
        .navigationTitle(workout.startDate.formatted(date: .abbreviated, time: .omitted))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Resume Workout", systemImage: "arrow.uturn.backward") {
                        workout.endDate = nil
                        try? context.save()
                    }
                    .disabled(hasActiveWorkout)
                    Button("Delete Workout", systemImage: "trash", role: .destructive) {
                        showingDeleteConfirm = true
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityIdentifier("workoutDetailMenu")
            }
        }
        .confirmationDialog(
            "Delete this workout? This can't be undone.",
            isPresented: $showingDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button("Delete Workout", role: .destructive) {
                context.delete(workout)
                try? context.save()
                dismiss()
            }
        }
    }
}
