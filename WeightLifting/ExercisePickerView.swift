import SwiftUI
import SwiftData

struct ExercisePickerView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Exercise.name) private var exercises: [Exercise]
    @State private var searchText = ""
    @State private var showingNewExercise = false
    @State private var pendingDelete: Exercise?
    @State private var showingDeleteConfirm = false
    var onSelect: (Exercise) -> Void

    var body: some View {
        NavigationStack {
            List {
                ForEach(ExerciseCategory.allCases) { category in
                    let items = filtered(category)
                    if !items.isEmpty {
                        Section {
                            ForEach(items) { exercise in
                                Button {
                                    onSelect(exercise)
                                    dismiss()
                                } label: {
                                    ExercisePickerRow(exercise: exercise)
                                }
                                .buttonStyle(.plain)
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
            .navigationTitle("Add Exercise")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("New", systemImage: "plus") {
                        showingNewExercise = true
                    }
                }
            }
            .sheet(isPresented: $showingNewExercise) {
                NewExerciseSheet { exercise in
                    onSelect(exercise)
                    dismiss()
                }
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

struct ExercisePickerRow: View {
    let exercise: Exercise
    @Environment(\.accent) private var accent

    var body: some View {
        HStack {
            Text(exercise.name)
            if exercise.tracksDuration {
                Image(systemName: "timer")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if let best = exercise.bestDisplay {
                Text(best)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Image(systemName: "plus.circle.fill")
                .foregroundStyle(accent)
        }
        .contentShape(Rectangle())
    }
}

struct NewExerciseSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var name = ""
    @State private var category: ExerciseCategory = .push
    @State private var tracksDuration = false
    var onCreate: (Exercise) -> Void

    var body: some View {
        NavigationStack {
            Form {
                TextField("Exercise name", text: $name)
                Picker("Category", selection: $category) {
                    ForEach(ExerciseCategory.allCases) { category in
                        Text(category.label).tag(category)
                    }
                }
                Picker("Track", selection: $tracksDuration) {
                    Text("Weight & Reps").tag(false)
                    Text("Duration").tag(true)
                }
                .pickerStyle(.segmented)
            }
            .navigationTitle("New Exercise")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Add") {
                        let exercise = Exercise(
                            name: name.trimmingCharacters(in: .whitespaces),
                            category: category,
                            isCustom: true,
                            tracksDuration: tracksDuration
                        )
                        context.insert(exercise)
                        try? context.save()
                        dismiss()
                        onCreate(exercise)
                    }
                    .fontWeight(.semibold)
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
    }
}
