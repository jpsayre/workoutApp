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
    /// Duration-based exercises (plank holds, carries) log seconds instead
    /// of reps. Default keeps existing stores migrating cleanly.
    var tracksDuration: Bool = false
    /// Steps the weight +/- in 2.5 lb instead of 5 lb (small dumbbell jumps).
    var usesSmallIncrements: Bool = false

    @Relationship(deleteRule: .cascade, inverse: \WorkoutExercise.exercise)
    var entries: [WorkoutExercise] = []

    var category: ExerciseCategory {
        get { ExerciseCategory(rawValue: categoryRaw) ?? .push }
        set { categoryRaw = newValue.rawValue }
    }

    init(name: String, category: ExerciseCategory, isCustom: Bool = false, tracksDuration: Bool = false) {
        self.name = name
        self.categoryRaw = category.rawValue
        self.isCustom = isCustom
        self.tracksDuration = tracksDuration
    }
}

@Model
final class Workout {
    var startDate: Date
    var endDate: Date?
    /// Tagged from the app-wide de-load toggle when the workout is finished.
    var isDeload: Bool = false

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

    var tracksDuration: Bool { exercise?.tracksDuration ?? false }

    var sortedSets: [SetEntry] {
        sets.sorted { $0.order < $1.order }
    }

    var maxWeight: Double? {
        sets.map(\.weight).filter { $0 > 0 }.max()
    }

    var maxSeconds: Int? {
        sets.map(\.seconds).filter { $0 > 0 }.max()
    }

    /// The headline number for this session: heaviest set, or longest hold.
    var bestValue: Double? {
        tracksDuration ? maxSeconds.map(Double.init) : maxWeight
    }

    var bestDisplay: String? {
        if tracksDuration { return maxSeconds.map(Fmt.seconds) }
        return maxWeight.map(Fmt.weightLb)
    }

    var setsSummary: String {
        let duration = tracksDuration
        return sortedSets.map { $0.display(asDuration: duration) }.joined(separator: "  ")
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
    /// Hold/carry time for duration-based exercises.
    var seconds: Int = 0
    var workoutExercise: WorkoutExercise?

    /// "185×8" for rep sets; "1:30" or "45×1:30" (weighted) for duration sets.
    func display(asDuration: Bool) -> String {
        if asDuration {
            let time = Fmt.seconds(seconds)
            return weight > 0 ? "\(Fmt.weight(weight))×\(time)" : time
        }
        return "\(Fmt.weight(weight))×\(reps)"
    }

    init(order: Int, weight: Double, reps: Int, seconds: Int = 0) {
        self.order = order
        self.weight = weight
        self.reps = reps
        self.seconds = seconds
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
    /// Max weight in lb, or longest hold in seconds.
    let value: Double
    /// Tooltip text, e.g. "205 lb × 6" or "1:30".
    let detail: String
    let summary: String
    /// True when this session beat every earlier session.
    let isPR: Bool
    let isDeload: Bool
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

    var allTimeMaxSeconds: Int? {
        entries.flatMap(\.sets).map(\.seconds).filter { $0 > 0 }.max()
    }

    /// "205 lb" or "1:30" depending on how the exercise is tracked.
    var bestDisplay: String? {
        if tracksDuration { return allTimeMaxSeconds.map(Fmt.seconds) }
        return allTimeMaxWeight.map(Fmt.weightLb)
    }

    /// Epley estimate from the best single set (weight * (1 + reps/30)).
    var estimatedOneRepMax: Double? {
        entries.flatMap(\.sets)
            .filter { $0.weight > 0 && $0.reps > 0 }
            .map { $0.weight * (1 + Double($0.reps) / 30) }
            .max()
    }

    /// Best single value logged in any workout other than the given one —
    /// the bar a set must clear to count as a live PR.
    func bestValueBefore(_ workout: Workout?) -> Double? {
        let sets = entries
            .filter { $0.workout?.persistentModelID != workout?.persistentModelID }
            .flatMap(\.sets)
        if tracksDuration {
            return sets.map(\.seconds).filter { $0 > 0 }.max().map(Double.init)
        }
        return sets.map(\.weight).filter { $0 > 0 }.max()
    }

    /// One point per workout: the heaviest set (or longest hold) of that
    /// session, oldest first, with PR sessions flagged as they happened.
    var progressPoints: [ProgressPoint] {
        var runningMax: Double?
        var points: [ProgressPoint] = []
        for entry in historyEntries.reversed() {
            guard let workout = entry.workout, let best = entry.bestValue else { continue }
            let detail: String
            if tracksDuration {
                detail = Fmt.seconds(Int(best))
            } else {
                let bestReps = entry.sets.filter { $0.weight == best }.map(\.reps).max() ?? 0
                detail = "\(Fmt.weightLb(best)) × \(bestReps)"
            }
            // The first session ever isn't a "PR" — only beating history is.
            let isPR = runningMax.map { best > $0 } ?? false
            runningMax = max(best, runningMax ?? best)
            points.append(ProgressPoint(
                id: entry.persistentModelID,
                date: workout.startDate,
                value: best,
                detail: detail,
                summary: entry.setsSummary,
                isPR: isPR,
                isDeload: workout.isDeload
            ))
        }
        return points
    }
}
