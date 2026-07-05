import SwiftUI
import SwiftData
import Charts

struct BodyWeightView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \BodyWeightEntry.date, order: .reverse) private var entries: [BodyWeightEntry]
    @State private var newWeight: Double?
    @State private var range: ChartRange = .threeMonths
    @State private var selectedDate: Date?
    @FocusState private var entryFocused: Bool

    private var chartEntries: [BodyWeightEntry] {
        let sorted = entries.sorted { $0.date < $1.date }
        guard let cutoff = range.cutoff else { return sorted }
        return sorted.filter { $0.date >= cutoff }
    }

    private var selectedEntry: BodyWeightEntry? {
        guard let selectedDate, !chartEntries.isEmpty else { return nil }
        return chartEntries.min {
            abs($0.date.timeIntervalSince(selectedDate)) < abs($1.date.timeIntervalSince(selectedDate))
        }
    }

    private var thirtyDayChange: Double? {
        guard let latest = entries.first else { return nil }
        let cutoff = Calendar.current.date(byAdding: .day, value: -30, to: latest.date) ?? latest.date
        guard let baseline = entries.last(where: { $0.date >= cutoff }), baseline !== latest else { return nil }
        return latest.weight - baseline.weight
    }

    private var yDomain: ClosedRange<Double> {
        let weights = chartEntries.map(\.weight)
        guard let min = weights.min(), let max = weights.max() else { return 0...100 }
        let pad = Swift.max((max - min) * 0.15, 3)
        return (min - pad)...(max + pad)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 10) {
                        TextField("Today's weight (lb)", value: $newWeight, format: .number.precision(.fractionLength(0...1)))
                            .keyboardType(.decimalPad)
                            .focused($entryFocused)
                            .font(.system(.body, design: .rounded))
                        Button("Log") {
                            logWeight()
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled((newWeight ?? 0) <= 0)
                    }
                }

                if entries.isEmpty {
                    ContentUnavailableView(
                        "No weigh-ins yet",
                        systemImage: "scalemass",
                        description: Text("Log your body weight to see the trend over time.")
                    )
                    .listRowBackground(Color.clear)
                } else {
                    Section {
                        HStack(spacing: 10) {
                            StatTile(
                                label: "Current",
                                value: entries.first.map { Fmt.weightLb($0.weight) } ?? "—"
                            )
                            StatTile(
                                label: "30-day change",
                                value: thirtyDayChange.map { ($0 >= 0 ? "+" : "") + Fmt.weight($0) + " lb" } ?? "—"
                            )
                            StatTile(label: "Entries", value: "\(entries.count)")
                        }
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                    }

                    Section("Trend") {
                        Picker("Range", selection: $range) {
                            ForEach(ChartRange.allCases) { range in
                                Text(range.rawValue).tag(range)
                            }
                        }
                        .pickerStyle(.segmented)
                        .listRowSeparator(.hidden)

                        if chartEntries.isEmpty {
                            Text("No weigh-ins in this range")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, minHeight: 120)
                                .listRowSeparator(.hidden)
                        } else {
                            chart
                                .frame(height: 220)
                                .listRowSeparator(.hidden)
                        }
                    }

                    Section("Entries") {
                        ForEach(entries) { entry in
                            HStack {
                                Text(entry.date.formatted(date: .abbreviated, time: .omitted))
                                Spacer()
                                Text(Fmt.weightLb(entry.weight))
                                    .font(.system(.body, design: .rounded, weight: .medium))
                            }
                        }
                        .onDelete { offsets in
                            for index in offsets {
                                context.delete(entries[index])
                            }
                            try? context.save()
                        }
                    }
                }
            }
            .navigationTitle("Body Weight")
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { entryFocused = false }
                }
            }
        }
    }

    private var chart: some View {
        Chart {
            ForEach(chartEntries) { entry in
                AreaMark(
                    x: .value("Date", entry.date),
                    y: .value("Weight", entry.weight)
                )
                .interpolationMethod(.monotone)
                .foregroundStyle(
                    LinearGradient(
                        colors: [.teal.opacity(0.25), .teal.opacity(0.02)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

                LineMark(
                    x: .value("Date", entry.date),
                    y: .value("Weight", entry.weight)
                )
                .interpolationMethod(.monotone)
                .lineStyle(StrokeStyle(lineWidth: 2))
                .foregroundStyle(.teal)

                PointMark(
                    x: .value("Date", entry.date),
                    y: .value("Weight", entry.weight)
                )
                .symbolSize(entry.persistentModelID == selectedEntry?.persistentModelID ? 90 : 30)
                .foregroundStyle(.teal)
            }

            if let selected = selectedEntry {
                RuleMark(x: .value("Date", selected.date))
                    .foregroundStyle(.secondary.opacity(0.5))
                    .lineStyle(StrokeStyle(lineWidth: 1))
                    .annotation(
                        position: .top,
                        overflowResolution: .init(x: .fit(to: .chart), y: .disabled)
                    ) {
                        VStack(spacing: 2) {
                            Text(Fmt.weightLb(selected.weight))
                                .font(.footnote.weight(.semibold))
                            Text(selected.date.formatted(date: .abbreviated, time: .omitted))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
                        .shadow(color: .black.opacity(0.12), radius: 4, y: 1)
                    }
            }
        }
        .chartYScale(domain: yDomain)
        .chartXSelection(value: $selectedDate)
        .chartYAxis {
            AxisMarks(position: .trailing) { _ in
                AxisGridLine().foregroundStyle(.quaternary)
                AxisValueLabel()
            }
        }
        .chartXAxis {
            AxisMarks { _ in
                AxisGridLine().foregroundStyle(.quaternary)
                AxisValueLabel()
            }
        }
        .padding(.top, 28)
    }

    private func logWeight() {
        guard let weight = newWeight, weight > 0 else { return }
        context.insert(BodyWeightEntry(weight: weight))
        try? context.save()
        newWeight = nil
        entryFocused = false
    }
}
