import SwiftUI
import SwiftData

/// One exercise inside the active workout: previous performance,
/// the logged sets with quick steppers, and an add-set button.
struct ExerciseCard: View {
    @Bindable var entry: WorkoutExercise
    let workout: Workout
    var onRemove: () -> Void

    @Environment(\.modelContext) private var context
    @State private var showingDetail = false

    private var exercise: Exercise? { entry.exercise }
    private var previousEntry: WorkoutExercise? {
        exercise?.lastEntry(excluding: workout)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            previousRow

            VStack(spacing: 8) {
                ForEach(Array(entry.sortedSets.enumerated()), id: \.element.persistentModelID) { index, set in
                    SetRow(set: set, index: index + 1) {
                        delete(set)
                    }
                }
            }

            addSetButton
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
        .sheet(isPresented: $showingDetail) {
            if let exercise {
                NavigationStack {
                    ExerciseDetailView(exercise: exercise)
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button("Done") { showingDetail = false }
                            }
                        }
                }
            }
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(exercise?.name ?? "Exercise")
                    .font(.headline)
                Text(exercise?.category.label ?? "")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color.accentColor)
            }
            Spacer()
            Menu {
                Button("View Progress", systemImage: "chart.xyaxis.line") {
                    showingDetail = true
                }
                Button("Remove Exercise", systemImage: "trash", role: .destructive) {
                    onRemove()
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
        }
    }

    /// "Last: 185×8 185×8 190×6 · Best: 205 lb" — tap for the chart.
    private var previousRow: some View {
        Button {
            showingDetail = true
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.caption)
                if let previous = previousEntry {
                    Text("Last: \(previous.setsSummary)")
                        .lineLimit(1)
                } else {
                    Text("First time — no history yet")
                }
                Spacer(minLength: 4)
                if let best = exercise?.allTimeMaxWeight {
                    Text("Best: \(Fmt.weightLb(best))")
                        .fontWeight(.semibold)
                }
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.tertiary)
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
            .padding(.vertical, 8)
            .padding(.horizontal, 10)
            .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
    }

    private var addSetButton: some View {
        Button {
            addSet()
        } label: {
            Label("Add Set", systemImage: "plus")
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
        }
        .buttonStyle(.borderless)
    }

    private func addSet() {
        let sets = entry.sortedSets
        // Prefer this session's last set; fall back to the previous session's
        // set at the same position, then its last set.
        let previousSets = previousEntry?.sortedSets ?? []
        let template = sets.last
            ?? previousSets.first
            ?? nil
        let fromHistory = previousSets.indices.contains(sets.count) ? previousSets[sets.count] : nil

        let set = SetEntry(
            order: sets.count,
            weight: fromHistory?.weight ?? template?.weight ?? 45,
            reps: fromHistory?.reps ?? template?.reps ?? 8
        )
        set.workoutExercise = entry
        context.insert(set)
    }

    private func delete(_ set: SetEntry) {
        context.delete(set)
        for (index, remaining) in entry.sortedSets.enumerated() where remaining !== set {
            remaining.order = index
        }
    }
}

/// A single set: index badge, weight stepper, reps stepper.
struct SetRow: View {
    @Bindable var set: SetEntry
    let index: Int
    var onDelete: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Text("\(index)")
                .font(.system(.subheadline, design: .rounded, weight: .bold))
                .foregroundStyle(.secondary)
                .frame(width: 26, height: 26)
                .background(Color(.tertiarySystemFill), in: Circle())

            WeightStepper(value: $set.weight)
            Spacer(minLength: 0)
            RepsStepper(value: $set.reps)

            Button {
                onDelete()
            } label: {
                Image(systemName: "xmark")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.tertiary)
                    .frame(width: 26, height: 38)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Delete Set")
            .accessibilityIdentifier("deleteSet")
        }
        .contextMenu {
            Button("Delete Set", systemImage: "trash", role: .destructive) {
                onDelete()
            }
        }
    }
}

struct WeightStepper: View {
    @Binding var value: Double

    var body: some View {
        HStack(spacing: 2) {
            stepButton("minus") { value = max(0, value - 5) }
            VStack(spacing: 0) {
                TextField("0", value: $value, format: .number.precision(.fractionLength(0...1)))
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.center)
                    .font(.system(.body, design: .rounded, weight: .semibold))
                    .frame(width: 58)
                Text("lb")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .fixedSize()
            }
            stepButton("plus") { value = min(2000, value + 5) }
        }
        .padding(.vertical, 4)
        .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10))
    }

    private func stepButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.footnote.weight(.bold))
                .frame(width: 34, height: 38)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .foregroundStyle(Color.accentColor)
    }
}

struct RepsStepper: View {
    @Binding var value: Int

    var body: some View {
        HStack(spacing: 2) {
            stepButton("minus") { value = max(0, value - 1) }
            VStack(spacing: 0) {
                TextField("0", value: $value, format: .number)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.center)
                    .font(.system(.body, design: .rounded, weight: .semibold))
                    .frame(width: 40)
                Text("reps")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .fixedSize()
            }
            stepButton("plus") { value = min(999, value + 1) }
        }
        .padding(.vertical, 4)
        .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10))
    }

    private func stepButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.footnote.weight(.bold))
                .frame(width: 34, height: 38)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .foregroundStyle(Color.accentColor)
    }
}
