import Foundation
import SwiftData

enum ExerciseCategory: String, Codable, CaseIterable, Identifiable {
    case push, pull, legs, core, stabilizing

    var id: String { rawValue }

    var label: String { rawValue.capitalized }

    var symbol: String {
        switch self {
        case .push: return "arrow.up.circle.fill"
        case .pull: return "arrow.down.circle.fill"
        case .legs: return "figure.walk"
        case .core: return "figure.core.training"
        case .stabilizing: return "figure.mind.and.body"
        }
    }
}

@Model
final class Exercise {
    var name: String
    var categoryRaw: String
    var isCustom: Bool

    @Relationship(deleteRule: .cascade, inverse: \WorkoutExercise.exercise)
    var entries: [WorkoutExercise] = []

    var category: ExerciseCategory {
        get { ExerciseCategory(rawValue: categoryRaw) ?? .push }
        set { categoryRaw = newValue.rawValue }
    }

    init(name: String, category: ExerciseCategory, isCustom: Bool = false) {
        self.name = name
        self.categoryRaw = category.rawValue
        self.isCustom = isCustom
    }
}

@Model
final class Workout {
    var startDate: Date
    var endDate: Date?

    @Relationship(deleteRule: .cascade, inverse: \WorkoutExercise.workout)
    var exercises: [WorkoutExercise] = []

    var isActive: Bool { endDate == nil }

    var sortedExercises: [WorkoutExercise] {
        exercises.sorted { $0.order < $1.order }
    }

    var totalSets: Int {
        exercises.reduce(0) { $0 + $1.sets.count }
    }

    init(startDate: Date = .now) {
        self.startDate = startDate
    }
}

@Model
final class WorkoutExercise {
    var order: Int
    var exercise: Exercise?
    var workout: Workout?

    @Relationship(deleteRule: .cascade, inverse: \SetEntry.workoutExercise)
    var sets: [SetEntry] = []

    var sortedSets: [SetEntry] {
        sets.sorted { $0.order < $1.order }
    }

    var maxWeight: Double? {
        sets.map(\.weight).filter { $0 > 0 }.max()
    }

    var setsSummary: String {
        sortedSets.map { "\(Fmt.weight($0.weight))×\($0.reps)" }.joined(separator: "  ")
    }

    init(order: Int, exercise: Exercise) {
        self.order = order
        self.exercise = exercise
    }
}

@Model
final class SetEntry {
    var order: Int
    var weight: Double
    var reps: Int
    var workoutExercise: WorkoutExercise?

    init(order: Int, weight: Double, reps: Int) {
        self.order = order
        self.weight = weight
        self.reps = reps
    }
}

@Model
final class BodyWeightEntry {
    var date: Date
    var weight: Double

    init(date: Date = .now, weight: Double) {
        self.date = date
        self.weight = weight
    }
}

// MARK: - Exercise history helpers

struct ProgressPoint: Identifiable {
    let id: PersistentIdentifier
    let date: Date
    let maxWeight: Double
    let bestReps: Int
    let summary: String
}

extension Exercise {
    /// All appearances of this exercise that have at least one logged set,
    /// newest first.
    var historyEntries: [WorkoutExercise] {
        entries
            .filter { !$0.sets.isEmpty && $0.workout != nil }
            .sorted { ($0.workout?.startDate ?? .distantPast) > ($1.workout?.startDate ?? .distantPast) }
    }

    /// Most recent logged appearance in a workout other than the given one.
    func lastEntry(excluding workout: Workout?) -> WorkoutExercise? {
        historyEntries.first { $0.workout?.persistentModelID != workout?.persistentModelID }
    }

    var allTimeMaxWeight: Double? {
        entries.flatMap(\.sets).map(\.weight).filter { $0 > 0 }.max()
    }

    /// Epley estimate from the best single set (weight * (1 + reps/30)).
    var estimatedOneRepMax: Double? {
        let best = entries.flatMap(\.sets)
            .filter { $0.weight > 0 && $0.reps > 0 }
            .map { $0.weight * (1 + Double($0.reps) / 30) }
            .max()
        return best
    }

    /// One point per workout: the heaviest set of that session.
    var progressPoints: [ProgressPoint] {
        historyEntries.compactMap { entry -> ProgressPoint? in
            guard let workout = entry.workout, let max = entry.maxWeight else { return nil }
            let bestSet = entry.sets.filter { $0.weight == max }.map(\.reps).max() ?? 0
            return ProgressPoint(
                id: entry.persistentModelID,
                date: workout.startDate,
                maxWeight: max,
                bestReps: bestSet,
                summary: entry.setsSummary
            )
        }
        .sorted { $0.date < $1.date }
    }
}
