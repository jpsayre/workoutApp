import SwiftUI
import SwiftData

/// Browse the exercise library and jump into any exercise's progress chart.
struct ExercisesView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Exercise.name) private var exercises: [Exercise]
    @State private var searchText = ""
    @State private var showingNewExercise = false
    @State private var pendingDelete: Exercise?
    @State private var showingDeleteConfirm = false

    var body: some View {
        NavigationStack {
            List {
                ForEach(ExerciseCategory.allCases) { category in
                    let items = filtered(category)
                    if !items.isEmpty {
                        Section {
                            ForEach(items) { exercise in
                                NavigationLink(value: exercise) {
                                    ExerciseLibraryRow(exercise: exercise)
                                }
                                .swipeActions {
                                    Button("Delete", systemImage: "trash", role: .destructive) {
                                        pendingDelete = exercise
                                        showingDeleteConfirm = true
                                    }
                                }
                                .contextMenu {
                                    Button("Delete Exercise", systemImage: "trash", role: .destructive) {
                                        pendingDelete = exercise
                                        showingDeleteConfirm = true
                                    }
                                }
                            }
                        } header: {
                            Label(category.label, systemImage: category.symbol)
                        }
                    }
                }
            }
            .exerciseDeleteConfirmation(
                isPresented: $showingDeleteConfirm,
                exercise: pendingDelete
            )
            .searchable(text: $searchText, prompt: "Search exercises")
            .navigationTitle("Exercises")
            .navigationDestination(for: Exercise.self) { exercise in
                ExerciseDetailView(exercise: exercise)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("New Exercise", systemImage: "plus") {
                        showingNewExercise = true
                    }
                }
            }
            .sheet(isPresented: $showingNewExercise) {
                NewExerciseSheet { _ in }
            }
        }
    }

    private func filtered(_ category: ExerciseCategory) -> [Exercise] {
        exercises.filter { exercise in
            exercise.category == category
                && (searchText.isEmpty
                    || exercise.name.localizedCaseInsensitiveContains(searchText))
        }
    }

}

/// Confirmation dialog for deleting an exercise, warning about the
/// logged history that goes with it. Shared by the library and the picker.
struct ExerciseDeleteConfirmation: ViewModifier {
    @Binding var isPresented: Bool
    let exercise: Exercise?
    var onDeleted: (() -> Void)? = nil
    @Environment(\.modelContext) private var context

    func body(content: Content) -> some View {
        content.confirmationDialog(
            "Delete exercise?",
            isPresented: $isPresented,
            titleVisibility: .visible,
            presenting: exercise
        ) { exercise in
            Button("Delete \(exercise.name)", role: .destructive) {
                context.delete(exercise)
                try? context.save()
                onDeleted?()
            }
        } message: { exercise in
            let sessions = exercise.historyEntries.count
            if sessions > 0 {
                Text("This also deletes its \(sessions) logged session\(sessions == 1 ? "" : "s") from your workout history.")
            } else {
                Text("This exercise has no logged sets.")
            }
        }
    }
}

extension View {
    func exerciseDeleteConfirmation(
        isPresented: Binding<Bool>,
        exercise: Exercise?,
        onDeleted: (() -> Void)? = nil
    ) -> some View {
        modifier(ExerciseDeleteConfirmation(
            isPresented: isPresented, exercise: exercise, onDeleted: onDeleted
        ))
    }
}

struct ExerciseLibraryRow: View {
    let exercise: Exercise
    @Environment(\.accent) private var accent

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(exercise.name)
                    if exercise.tracksDuration {
                        Image(systemName: "timer")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                if let last = exercise.historyEntries.first?.workout?.startDate {
                    Text("Last: \(last.formatted(date: .abbreviated, time: .omitted))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            if let best = exercise.bestDisplay {
                Text(best)
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                    .foregroundStyle(accent)
            }
        }
    }
}
