import SwiftUI
import SwiftData
import Charts

struct ExerciseDetailView: View {
    let exercise: Exercise
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.accent) private var accent
    @State private var range: ChartRange = .sixMonths
    @State private var selectedDate: Date?
    @State private var showingDeleteConfirm = false

    private var tracksDuration: Bool { exercise.tracksDuration }

    /// Chart colors are semantic (red = normal, blue = de-load), so they use
    /// the brand asset directly rather than the mode-dependent accent.
    private let brand = Color("AccentColor")

    private var prIDs: Set<PersistentIdentifier> {
        Set(allPoints.filter(\.isPR).map(\.id))
    }

    private var allPoints: [ProgressPoint] {
        exercise.progressPoints
    }

    private var points: [ProgressPoint] {
        guard let cutoff = range.cutoff else { return allPoints }
        return allPoints.filter { $0.date >= cutoff }
    }

    private var selectedPoint: ProgressPoint? {
        guard let selectedDate, !points.isEmpty else { return nil }
        return points.min {
            abs($0.date.timeIntervalSince(selectedDate)) < abs($1.date.timeIntervalSince(selectedDate))
        }
    }

    private var yDomain: ClosedRange<Double> {
        let values = points.map(\.value)
        guard let min = values.min(), let max = values.max() else { return 0...100 }
        let pad = Swift.max((max - min) * 0.15, tracksDuration ? 15 : 10)
        return Swift.max(0, min - pad)...(max + pad)
    }

    private func axisLabel(_ value: Double) -> String {
        tracksDuration ? Fmt.seconds(Int(value)) : Fmt.weight(value)
    }

    var body: some View {
        List {
            Section {
                HStack(spacing: 10) {
                    StatTile(
                        label: tracksDuration ? "Best hold" : "Best",
                        value: exercise.bestDisplay ?? "—"
                    )
                    if tracksDuration {
                        StatTile(
                            label: "Last",
                            value: exercise.historyEntries.first?.bestDisplay ?? "—"
                        )
                    } else {
                        StatTile(
                            label: "Est. 1RM",
                            value: exercise.estimatedOneRepMax.map { Fmt.weightLb($0.rounded()) } ?? "—"
                        )
                    }
                    StatTile(label: "Sessions", value: "\(allPoints.count)")
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }

            Section(tracksDuration ? "Longest hold per session" : "Max weight per session") {
                if allPoints.isEmpty {
                    ContentUnavailableView(
                        "No sets logged yet",
                        systemImage: "chart.xyaxis.line",
                        description: Text("Log this exercise in a workout to see your progress.")
                    )
                } else {
                    Picker("Range", selection: $range) {
                        ForEach(ChartRange.allCases) { range in
                            Text(range.rawValue).tag(range)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowSeparator(.hidden)

                    if points.isEmpty {
                        Text("No sessions in this range")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, minHeight: 120)
                            .listRowSeparator(.hidden)
                    } else {
                        chart
                            .frame(height: 240)
                            .listRowSeparator(.hidden)

                        if points.contains(where: { $0.isDeload || $0.isPR }) {
                            chartLegend
                                .listRowSeparator(.hidden)
                        }
                    }
                }
            }

            if !allPoints.isEmpty {
                Section("History") {
                    ForEach(exercise.historyEntries, id: \.persistentModelID) { entry in
                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Text((entry.workout?.startDate ?? .now).formatted(date: .abbreviated, time: .omitted))
                                    .font(.subheadline.weight(.medium))
                                if prIDs.contains(entry.persistentModelID) {
                                    Label("PR", systemImage: "trophy.fill")
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(.orange)
                                        .labelStyle(.titleAndIcon)
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 1)
                                        .background(.orange.opacity(0.15), in: Capsule())
                                }
                                Spacer()
                                if let best = entry.bestDisplay {
                                    Text(best)
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Text(entry.setsSummary)
                                .font(.system(.footnote, design: .rounded))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
        }
        .navigationTitle(exercise.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button(
                        tracksDuration ? "Track Weight & Reps" : "Track Duration",
                        systemImage: tracksDuration ? "scalemass" : "timer"
                    ) {
                        exercise.tracksDuration.toggle()
                        try? context.save()
                    }
                    if !tracksDuration {
                        Toggle("2.5 lb Steps", isOn: Binding(
                            get: { exercise.usesSmallIncrements },
                            set: { newValue in
                                exercise.usesSmallIncrements = newValue
                                try? context.save()
                            }
                        ))
                    }
                    Button("Delete Exercise", systemImage: "trash", role: .destructive) {
                        showingDeleteConfirm = true
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityIdentifier("exerciseMenu")
            }
        }
        .exerciseDeleteConfirmation(
            isPresented: $showingDeleteConfirm,
            exercise: exercise,
            onDeleted: { dismiss() }
        )
    }

    private var chart: some View {
        Chart {
            ForEach(points) { point in
                LineMark(
                    x: .value("Date", point.date),
                    y: .value(tracksDuration ? "Longest hold" : "Max weight", point.value)
                )
                .interpolationMethod(.monotone)
                .lineStyle(StrokeStyle(lineWidth: 2))
                .foregroundStyle(brand)

                PointMark(
                    x: .value("Date", point.date),
                    y: .value(tracksDuration ? "Longest hold" : "Max weight", point.value)
                )
                .symbolSize(point.id == selectedPoint?.id ? 90 : point.isPR ? 60 : 36)
                .foregroundStyle(point.isDeload ? Color.blue : brand)
                .annotation(position: .top, spacing: 3) {
                    if point.isPR {
                        Image(systemName: "trophy.fill")
                            .font(.system(size: 9))
                            .foregroundStyle(.orange)
                    }
                }
            }

            if let selected = selectedPoint {
                RuleMark(x: .value("Date", selected.date))
                    .foregroundStyle(.secondary.opacity(0.5))
                    .lineStyle(StrokeStyle(lineWidth: 1))
                    .annotation(
                        position: .top,
                        overflowResolution: .init(x: .fit(to: .chart), y: .disabled)
                    ) {
                        VStack(spacing: 2) {
                            Text(selected.detail)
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
            AxisMarks(position: .trailing) { value in
                AxisGridLine().foregroundStyle(.quaternary)
                AxisValueLabel {
                    if let v = value.as(Double.self) {
                        Text(axisLabel(v))
                    }
                }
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

    private var chartLegend: some View {
        HStack(spacing: 16) {
            if points.contains(where: \.isDeload) {
                HStack(spacing: 5) {
                    Circle().fill(brand).frame(width: 6, height: 6)
                    Text("Normal")
                }
                HStack(spacing: 5) {
                    Circle().fill(Color.blue).frame(width: 6, height: 6)
                    Text("De-load")
                }
            }
            if points.contains(where: \.isPR) {
                HStack(spacing: 5) {
                    Image(systemName: "trophy.fill")
                        .font(.system(size: 8))
                        .foregroundStyle(.orange)
                    Text("PR")
                }
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }
}
