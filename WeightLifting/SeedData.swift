import Foundation
import SwiftData

enum Seeder {
    static func seedIfNeeded(_ context: ModelContext) {
        let count = (try? context.fetchCount(FetchDescriptor<Exercise>())) ?? 0
        guard count == 0 else { return }
        for (name, category) in library {
            context.insert(Exercise(
                name: name,
                category: category,
                tracksDuration: durationExercises.contains(name)
            ))
        }
        try? context.save()
    }

    /// Seeded exercises that log time instead of reps.
    private static let durationExercises: Set<String> = [
        "Plank", "Side Plank", "Farmer's Carry", "Suitcase Carry",
        "Bird Dog", "Dead Bug",
    ]

    /// Populates sample history when launched with "-demoData" (simulator
    /// screenshots / manual testing). No-op if any workout already exists.
    static func seedDemoIfRequested(_ context: ModelContext) {
        guard CommandLine.arguments.contains("-demoData") else { return }
        let workoutCount = (try? context.fetchCount(FetchDescriptor<Workout>())) ?? 0
        guard workoutCount == 0 else { return }

        func find(_ name: String) -> Exercise? {
            let descriptor = FetchDescriptor<Exercise>(predicate: #Predicate { $0.name == name })
            return try? context.fetch(descriptor).first
        }

        let cal = Calendar.current
        let pushDay: [(String, Double)] = [("Bench Press", 165), ("Overhead Press", 95), ("Triceps Pushdown", 50)]
        let legDay: [(String, Double)] = [("Squat", 205), ("Romanian Deadlift", 155), ("Leg Press", 270)]

        for week in 0..<10 {
            for (offset, plan) in [(0, pushDay), (3, legDay)] {
                guard let date = cal.date(byAdding: .day, value: -(week * 7 + offset + 1), to: .now) else { continue }
                let workout = Workout(startDate: date)
                workout.endDate = date.addingTimeInterval(55 * 60)
                context.insert(workout)
                for (index, (name, baseWeight)) in plan.enumerated() {
                    guard let exercise = find(name) else { continue }
                    let entry = WorkoutExercise(order: index, exercise: exercise)
                    entry.workout = workout
                    context.insert(entry)
                    // Older weeks are lighter: ~2.5 lb per week of progress.
                    let weight = baseWeight - Double(week) * 2.5
                    for setIndex in 0..<3 {
                        let reps = setIndex == 2 ? 6 : 8
                        let set = SetEntry(order: setIndex, weight: weight, reps: reps)
                        set.workoutExercise = entry
                        context.insert(set)
                    }
                }
            }
        }

        for day in stride(from: 0, to: 90, by: 3) {
            guard let date = cal.date(byAdding: .day, value: -day, to: .now) else { continue }
            let weight = 181 + Double(day) / 90 * 5 + Double((day * 7) % 10) / 10 - 0.5
            context.insert(BodyWeightEntry(date: date, weight: (weight * 10).rounded() / 10))
        }
        try? context.save()
    }

    private static let library: [(String, ExerciseCategory)] = [
        // Push
        ("Bench Press", .push),
        ("Incline Bench Press", .push),
        ("Close-Grip Bench Press", .push),
        ("Dumbbell Bench Press", .push),
        ("Incline Dumbbell Press", .push),
        ("Overhead Press", .push),
        ("Dumbbell Shoulder Press", .push),
        ("Arnold Press", .push),
        ("Dip", .push),
        ("Push-Up", .push),
        ("Cable Fly", .push),
        ("Dumbbell Fly", .push),
        ("Lateral Raise", .push),
        ("Front Raise", .push),
        ("Triceps Pushdown", .push),
        ("Overhead Triceps Extension", .push),
        ("Skull Crusher", .push),
        // Pull
        ("Deadlift", .pull),
        ("Pull-Up", .pull),
        ("Chin-Up", .pull),
        ("Lat Pulldown", .pull),
        ("Barbell Row", .pull),
        ("Dumbbell Row", .pull),
        ("T-Bar Row", .pull),
        ("Seated Cable Row", .pull),
        ("Face Pull", .pull),
        ("Straight-Arm Pulldown", .pull),
        ("Barbell Curl", .pull),
        ("Dumbbell Curl", .pull),
        ("Hammer Curl", .pull),
        ("Preacher Curl", .pull),
        ("Cable Curl", .pull),
        ("Shrug", .pull),
        ("Rear Delt Fly", .pull),
        // Legs
        ("Squat", .legs),
        ("Front Squat", .legs),
        ("Goblet Squat", .legs),
        ("Hack Squat", .legs),
        ("Leg Press", .legs),
        ("Romanian Deadlift", .legs),
        ("Lunge", .legs),
        ("Bulgarian Split Squat", .legs),
        ("Step-Up", .legs),
        ("Leg Extension", .legs),
        ("Leg Curl", .legs),
        ("Hip Thrust", .legs),
        ("Calf Raise", .legs),
        ("Seated Calf Raise", .legs),
        ("Hip Abduction", .legs),
        ("Hip Adduction", .legs),
        // Core
        ("Plank", .core),
        ("Side Plank", .core),
        ("Crunch", .core),
        ("Cable Crunch", .core),
        ("Sit-Up", .core),
        ("Hanging Leg Raise", .core),
        ("Hanging Knee Raise", .core),
        ("Russian Twist", .core),
        ("Ab Wheel Rollout", .core),
        ("Decline Sit-Up", .core),
        ("V-Up", .core),
        // Stabilizing
        ("Farmer's Carry", .stabilizing),
        ("Suitcase Carry", .stabilizing),
        ("Pallof Press", .stabilizing),
        ("Bird Dog", .stabilizing),
        ("Dead Bug", .stabilizing),
        ("Single-Leg RDL", .stabilizing),
        ("Turkish Get-Up", .stabilizing),
        ("Glute Bridge", .stabilizing),
        ("Band Pull-Apart", .stabilizing),
        ("Cable External Rotation", .stabilizing),
        ("Bosu Ball Squat", .stabilizing),
    ]
}
