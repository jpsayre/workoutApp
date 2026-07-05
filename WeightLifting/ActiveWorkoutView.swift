import SwiftUI
import SwiftData

struct ActiveWorkoutView: View {
    @Bindable var workout: Workout
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accent) private var accent
    @AppStorage("deloadMode") private var deloadMode = false
    @State private var showingPicker = false
    @State private var showingFinishConfirm = false
    @State private var showingDiscardConfirm = false

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                header

                ForEach(workout.sortedExercises) { entry in
                    ExerciseCard(entry: entry, workout: workout) {
                        remove(entry)
                    }
                }

                addExerciseButton
            }
            .padding(.horizontal)
            .padding(.bottom, 32)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Workout")
        .navigationBarTitleDisplayMode(.inline)
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Finish") { showingFinishConfirm = true }
                    .fontWeight(.semibold)
                    .disabled(workout.totalSets == 0)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Discard Workout", systemImage: "trash", role: .destructive) {
                        showingDiscardConfirm = true
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityIdentifier("workoutMenu")
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { dismissKeyboard() }
            }
        }
        .sheet(isPresented: $showingPicker) {
            ExercisePickerView { exercise in
                add(exercise)
            }
        }
        .confirmationDialog("Finish this workout?", isPresented: $showingFinishConfirm, titleVisibility: .visible) {
            Button("Finish Workout") {
                finish()
            }
        }
        .confirmationDialog(
            "Discard this workout? All logged sets will be deleted.",
            isPresented: $showingDiscardConfirm,
            titleVisibility: .visible
        ) {
            Button("Discard Workout", role: .destructive) {
                context.delete(workout)
                try? context.save()
                dismiss()
            }
        }
    }

    private var header: some View {
        HStack {
            Label {
                Text(workout.startDate, style: .timer)
                    .monospacedDigit()
            } icon: {
                Image(systemName: "timer")
                    .foregroundStyle(accent)
            }
            .font(.system(.headline, design: .rounded))
            Spacer()
            Text("\(workout.exercises.count) exercises · \(workout.totalSets) sets")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 4)
        .padding(.top, 8)
    }

    private var addExerciseButton: some View {
        Button {
            showingPicker = true
        } label: {
            Label("Add Exercise", systemImage: "plus")
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
        }
        .buttonStyle(.bordered)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .padding(.top, 4)
    }

    private func add(_ exercise: Exercise) {
        let entry = WorkoutExercise(order: workout.exercises.count, exercise: exercise)
        entry.workout = workout
        context.insert(entry)

        // Pre-fill the first set from the last time this exercise was done.
        let previousFirst = exercise.lastEntry(excluding: workout)?.sortedSets.first
        let set = SetEntry(
            order: 0,
            weight: previousFirst?.weight ?? (exercise.tracksDuration ? 0 : 45),
            reps: previousFirst?.reps ?? 8,
            seconds: previousFirst?.seconds ?? (exercise.tracksDuration ? 30 : 0)
        )
        set.workoutExercise = entry
        context.insert(set)
        // Save immediately so new models get permanent IDs — an autosave ID
        // swap mid-session changes ForEach identity and drops row UI state.
        try? context.save()
    }

    private func remove(_ entry: WorkoutExercise) {
        context.delete(entry)
        // Renumber against a list that excludes the deleted entry — the
        // relationship array may still contain it until the save lands.
        for (index, remaining) in workout.sortedExercises.filter({ $0 !== entry }).enumerated() {
            remaining.order = index
        }
        try? context.save()
    }

    private func finish() {
        // Drop exercises that never got a set logged.
        for entry in workout.exercises where entry.sets.isEmpty {
            context.delete(entry)
        }
        workout.endDate = .now
        workout.isDeload = deloadMode
        try? context.save()
        dismiss()
    }
}
