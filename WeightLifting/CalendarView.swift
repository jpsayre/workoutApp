import SwiftUI
import SwiftData

/// Month grid with a dot for every workout day — brand red for normal
/// sessions, blue for de-load. Tapping a day opens that workout's log.
struct CalendarView: View {
    @Query(sort: \Workout.startDate, order: .reverse) private var workouts: [Workout]
    @State private var displayedMonth: Date =
        Calendar.current.dateInterval(of: .month, for: .now)?.start ?? .now
    @State private var weekOffset = 0
    @State private var path = NavigationPath()

    private var calendar: Calendar { Calendar.current }

    private var workoutsByDay: [Date: [Workout]] {
        Dictionary(grouping: workouts) { calendar.startOfDay(for: $0.startDate) }
    }

    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortWeekdaySymbols
        let shift = calendar.firstWeekday - 1
        return Array(symbols[shift...]) + Array(symbols[..<shift])
    }

    /// Leading nils pad the first week so day 1 lands on its weekday.
    private var monthCells: [Date?] {
        guard let interval = calendar.dateInterval(of: .month, for: displayedMonth),
              let count = calendar.range(of: .day, in: .month, for: displayedMonth)?.count
        else { return [] }
        let weekday = calendar.component(.weekday, from: interval.start)
        let leading = (weekday - calendar.firstWeekday + 7) % 7
        let days = (0..<count).compactMap {
            calendar.date(byAdding: .day, value: $0, to: interval.start)
        }
        return Array(repeating: Date?.none, count: leading) + days.map { Optional($0) }
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: 18) {
                    monthHeader
                    weekdayHeader
                    LazyVGrid(
                        columns: Array(repeating: GridItem(.flexible()), count: 7),
                        spacing: 6
                    ) {
                        ForEach(Array(monthCells.enumerated()), id: \.offset) { _, day in
                            if let day {
                                dayCell(day)
                            } else {
                                Color.clear.frame(height: 50)
                            }
                        }
                    }
                    legend
                    weeklyVolume
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Calendar")
            .navigationDestination(for: Workout.self) { workout in
                WorkoutRouteView(workout: workout)
            }
            .navigationDestination(for: Date.self) { date in
                DayWorkoutsView(date: date)
            }
        }
    }

    private var monthHeader: some View {
        HStack {
            Button {
                shiftMonth(-1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.body.weight(.semibold))
                    .frame(width: 40, height: 40)
                    .contentShape(Rectangle())
            }
            .accessibilityIdentifier("previousMonth")
            Spacer()
            Text(displayedMonth.formatted(.dateTime.month(.wide).year()))
                .font(.headline)
            Spacer()
            Button {
                shiftMonth(1)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.body.weight(.semibold))
                    .frame(width: 40, height: 40)
                    .contentShape(Rectangle())
            }
            .accessibilityIdentifier("nextMonth")
        }
    }

    private var weekdayHeader: some View {
        HStack {
            ForEach(weekdaySymbols, id: \.self) { symbol in
                Text(symbol)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    @ViewBuilder
    private func dayCell(_ day: Date) -> some View {
        let dayWorkouts = workoutsByDay[calendar.startOfDay(for: day)] ?? []
        let number = calendar.component(.day, from: day)
        let isToday = calendar.isDateInToday(day)

        let content = VStack(spacing: 5) {
            Text("\(number)")
                .font(.system(.callout, design: .rounded, weight: isToday ? .bold : .regular))
                .frame(width: 34, height: 34)
                .background(
                    isToday ? AnyShapeStyle(Color(.tertiarySystemFill)) : AnyShapeStyle(.clear),
                    in: Circle()
                )
            HStack(spacing: 3) {
                ForEach(Array(dayWorkouts.prefix(3).enumerated()), id: \.offset) { _, workout in
                    Circle()
                        .fill(workout.isDeload ? Color.blue : Color("AccentColor"))
                        .frame(width: 6, height: 6)
                }
            }
            .frame(height: 6)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 50)

        if dayWorkouts.isEmpty {
            content
        } else {
            Button {
                if dayWorkouts.count == 1, let workout = dayWorkouts.first {
                    path.append(workout)
                } else {
                    path.append(calendar.startOfDay(for: day))
                }
            } label: {
                content
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("calendarDay-\(number)")
        }
    }

    private var legend: some View {
        HStack(spacing: 18) {
            HStack(spacing: 6) {
                Circle().fill(Color("AccentColor")).frame(width: 6, height: 6)
                Text("Workout")
            }
            HStack(spacing: 6) {
                Circle().fill(Color.blue).frame(width: 6, height: 6)
                Text("De-load")
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .padding(.top, 4)
    }

    private func shiftMonth(_ delta: Int) {
        if let shifted = calendar.date(byAdding: .month, value: delta, to: displayedMonth) {
            displayedMonth = shifted
        }
    }

    // MARK: - Weekly volume

    private func weekInterval(offset: Int) -> DateInterval? {
        guard let thisWeek = calendar.dateInterval(of: .weekOfYear, for: .now),
              let start = calendar.date(byAdding: .weekOfYear, value: offset, to: thisWeek.start)
        else { return nil }
        return calendar.dateInterval(of: .weekOfYear, for: start)
    }

    private func setCounts(in interval: DateInterval) -> [ExerciseCategory: Int] {
        var counts: [ExerciseCategory: Int] = [:]
        for workout in workouts where interval.contains(workout.startDate) {
            for entry in workout.exercises {
                guard let category = entry.exercise?.category else { continue }
                counts[category, default: 0] += entry.sets.count
            }
        }
        return counts
    }

    /// Mean sets per category over the four weeks before the displayed one.
    private func averageCounts() -> [ExerciseCategory: Double] {
        var totals: [ExerciseCategory: Int] = [:]
        for back in 1...4 {
            guard let interval = weekInterval(offset: weekOffset - back) else { continue }
            for (category, count) in setCounts(in: interval) {
                totals[category, default: 0] += count
            }
        }
        return totals.mapValues { Double($0) / 4 }
    }

    private var weeklyVolume: some View {
        VStack(spacing: 14) {
            HStack {
                Button {
                    weekOffset -= 1
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.subheadline.weight(.semibold))
                        .frame(width: 36, height: 36)
                        .contentShape(Rectangle())
                }
                .accessibilityIdentifier("previousWeek")
                Spacer()
                VStack(spacing: 2) {
                    Text("Weekly Volume")
                        .font(.headline)
                    Text(weekLabel)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    weekOffset += 1
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.subheadline.weight(.semibold))
                        .frame(width: 36, height: 36)
                        .contentShape(Rectangle())
                }
                .accessibilityIdentifier("nextWeek")
                .disabled(weekOffset >= 0)
            }

            if let interval = weekInterval(offset: weekOffset) {
                let counts = setCounts(in: interval)
                let averages = averageCounts()
                let scale = max(
                    counts.values.max() ?? 0,
                    Int(averages.values.max()?.rounded(.up) ?? 0),
                    1
                )

                VStack(spacing: 10) {
                    ForEach(ExerciseCategory.allCases) { category in
                        volumeRow(
                            category: category,
                            count: counts[category] ?? 0,
                            average: averages[category] ?? 0,
                            scale: scale
                        )
                    }
                }

                HStack {
                    Text("Total")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Text("\(counts.values.reduce(0, +)) sets")
                        .font(.system(.subheadline, design: .rounded, weight: .semibold))
                    Text("avg \(Int(averages.values.reduce(0, +).rounded()))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 2)
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
    }

    private var weekLabel: String {
        guard let interval = weekInterval(offset: weekOffset) else { return "" }
        let end = interval.end.addingTimeInterval(-1)
        let fmt = Date.FormatStyle.dateTime.month(.abbreviated).day()
        return "\(interval.start.formatted(fmt)) – \(end.formatted(fmt))"
    }

    private func volumeRow(category: ExerciseCategory, count: Int, average: Double, scale: Int) -> some View {
        HStack(spacing: 10) {
            Text(category.label)
                .font(.subheadline)
                .frame(width: 84, alignment: .leading)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color(.tertiarySystemFill))
                    Capsule()
                        .fill(Color("AccentColor"))
                        .frame(width: geo.size.width * CGFloat(count) / CGFloat(scale))
                    // Tick marking the 4-week average for this category.
                    if average > 0 {
                        Rectangle()
                            .fill(Color.primary.opacity(0.45))
                            .frame(width: 2)
                            .offset(x: geo.size.width * CGFloat(average) / CGFloat(scale) - 1)
                    }
                }
            }
            .frame(height: 8)
            Text("\(count)")
                .font(.system(.subheadline, design: .rounded, weight: .semibold))
                .frame(width: 28, alignment: .trailing)
            Text("avg \(Int(average.rounded()))")
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 46, alignment: .trailing)
        }
    }
}

/// Fallback for days with more than one workout: pick from a list.
struct DayWorkoutsView: View {
    let date: Date
    @Query(sort: \Workout.startDate, order: .reverse) private var workouts: [Workout]

    private var dayWorkouts: [Workout] {
        workouts.filter { Calendar.current.isDate($0.startDate, inSameDayAs: date) }
    }

    var body: some View {
        List {
            ForEach(dayWorkouts) { workout in
                NavigationLink(value: workout) {
                    WorkoutRow(workout: workout)
                }
            }
        }
        .navigationTitle(date.formatted(date: .abbreviated, time: .omitted))
        .navigationBarTitleDisplayMode(.inline)
    }
}
