import SwiftUI
import SwiftData

/// One exercise inside the active workout: previous performance,
/// the logged sets with quick steppers, and an add-set button.
struct ExerciseCard: View {
    @Bindable var entry: WorkoutExercise
    let workout: Workout
    var onRemove: () -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.accent) private var accent
    @State private var showingDetail = false
    @State private var timerSet: SetEntry?

    private var exercise: Exercise? { entry.exercise }
    private var previousEntry: WorkoutExercise? {
        exercise?.lastEntry(excluding: workout)
    }
    /// All-time best from previous workouts — beat it and the row earns a trophy.
    private var prBaseline: Double? {
        exercise?.bestValueBefore(workout)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            previousRow

            VStack(spacing: 8) {
                ForEach(Array(entry.sortedSets.enumerated()), id: \.element.persistentModelID) { index, set in
                    SetRow(
                        set: set,
                        index: index + 1,
                        tracksDuration: entry.tracksDuration,
                        weightStep: exercise?.usesSmallIncrements == true ? 2.5 : 5,
                        prBaseline: prBaseline,
                        onTimer: { timerSet = set },
                        onDelete: { delete(set) }
                    )
                }
            }

            addSetButton
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
        .sheet(item: $timerSet) { set in
            DurationTimerView(set: set, exerciseName: exercise?.name ?? "Exercise")
                .presentationDetents([.medium, .large])
        }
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
                    .foregroundStyle(accent)
            }
            Spacer()
            Menu {
                Button("View Progress", systemImage: "chart.xyaxis.line") {
                    showingDetail = true
                }
                if !entry.tracksDuration {
                    Toggle("2.5 lb Steps", isOn: smallIncrementsBinding)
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
            .accessibilityIdentifier("exerciseCardMenu")
        }
    }

    private var smallIncrementsBinding: Binding<Bool> {
        Binding(
            get: { exercise?.usesSmallIncrements ?? false },
            set: { newValue in
                exercise?.usesSmallIncrements = newValue
                try? context.save()
            }
        )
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
                // The target to beat: best from previous workouts only, so it
                // doesn't move when today's sets pass it (matches the trophy).
                if let baseline = prBaseline {
                    Text("Best: \(entry.tracksDuration ? Fmt.seconds(Int(baseline)) : Fmt.weightLb(baseline))")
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
        // Default to the last set entered this session; with none, fall back
        // to the previous workout (same position, then its first set).
        let previousSets = previousEntry?.sortedSets ?? []
        let template = sets.last
            ?? (previousSets.indices.contains(sets.count) ? previousSets[sets.count] : previousSets.first)
        let duration = entry.tracksDuration

        let set = SetEntry(
            order: sets.count,
            weight: template?.weight ?? (duration ? 0 : 45),
            reps: template?.reps ?? 8,
            seconds: template?.seconds ?? (duration ? 30 : 0)
        )
        set.workoutExercise = entry
        context.insert(set)
        // Save immediately so the set's persistentModelID is permanent —
        // an autosave ID swap mid-session recreates rows and drops UI state.
        try? context.save()
    }

    private func delete(_ set: SetEntry) {
        context.delete(set)
        // Renumber against a list that excludes the deleted set — the
        // relationship array may still contain it until the save lands.
        for (index, remaining) in entry.sortedSets.filter({ $0 !== set }).enumerated() {
            remaining.order = index
        }
        try? context.save()
    }
}

/// A single set: index badge (a timer button for duration sets),
/// weight stepper, then reps or duration.
struct SetRow: View {
    @Bindable var set: SetEntry
    let index: Int
    let tracksDuration: Bool
    let weightStep: Double
    let prBaseline: Double?
    var onTimer: () -> Void
    var onDelete: () -> Void

    @Environment(\.accent) private var accent

    /// Live PR: this set beats the best of every previous workout.
    private var isPR: Bool {
        guard let prBaseline else { return false }
        let value = tracksDuration ? Double(set.seconds) : set.weight
        return value > prBaseline
    }

    var body: some View {
        HStack(spacing: 10) {
            Group {
                if tracksDuration {
                    Button {
                        onTimer()
                    } label: {
                        Image(systemName: "play.circle.fill")
                            .font(.system(size: 26))
                            .foregroundStyle(accent)
                            .frame(width: 26, height: 26)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Start Timer")
                    .accessibilityIdentifier("startTimer")
                } else {
                    Text("\(index)")
                        .font(.system(.subheadline, design: .rounded, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 26, height: 26)
                        .background(Color(.tertiarySystemFill), in: Circle())
                }
            }
            .overlay(alignment: .topTrailing) {
                if isPR {
                    Image(systemName: "trophy.fill")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.orange)
                        .padding(2)
                        .background(Color(.secondarySystemGroupedBackground), in: Circle())
                        .offset(x: 7, y: -7)
                        .accessibilityIdentifier("prBadge")
                }
            }

            WeightStepper(value: $set.weight, step: weightStep)
            Spacer(minLength: 0)
            if tracksDuration {
                DurationStepper(value: $set.seconds)
            } else {
                RepsStepper(value: $set.reps)
            }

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
            if tracksDuration {
                Button("Start Timer", systemImage: "timer") {
                    onTimer()
                }
            }
            Button("Delete Set", systemImage: "trash", role: .destructive) {
                onDelete()
            }
        }
    }
}

struct WeightStepper: View {
    @Binding var value: Double
    var step: Double = 5

    var body: some View {
        StepperShell(
            label: "lb",
            onMinus: { value = max(0, value - step) },
            onPlus: { value = min(2000, value + step) }
        ) {
            TextField("0", value: $value, format: .number.precision(.fractionLength(0...1)))
                .keyboardType(.decimalPad)
                .frame(width: 58)
        }
    }
}

struct RepsStepper: View {
    @Binding var value: Int

    var body: some View {
        StepperShell(
            label: "reps",
            onMinus: { value = max(0, value - 1) },
            onPlus: { value = min(999, value + 1) }
        ) {
            TextField("0", value: $value, format: .number)
                .keyboardType(.numberPad)
                .frame(width: 40)
        }
    }
}

/// Hold/carry time in seconds, stepped in 5s increments.
struct DurationStepper: View {
    @Binding var value: Int

    var body: some View {
        StepperShell(
            label: "sec",
            onMinus: { value = max(0, value - 5) },
            onPlus: { value = min(36000, value + 5) }
        ) {
            TextField("0", value: $value, format: .number)
                .keyboardType(.numberPad)
                .frame(width: 44)
        }
    }
}

/// Shared -/+ capsule around a numeric field.
struct StepperShell<Field: View>: View {
    let label: String
    let onMinus: () -> Void
    let onPlus: () -> Void
    @ViewBuilder var field: Field
    @Environment(\.accent) private var accent

    var body: some View {
        HStack(spacing: 2) {
            stepButton("minus", action: onMinus)
            VStack(spacing: 0) {
                field
                    .multilineTextAlignment(.center)
                    .font(.system(.body, design: .rounded, weight: .semibold))
                Text(label)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .fixedSize()
            }
            stepButton("plus", action: onPlus)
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
        .foregroundStyle(accent)
        .accessibilityIdentifier("\(label)-\(symbol)")
    }
}
