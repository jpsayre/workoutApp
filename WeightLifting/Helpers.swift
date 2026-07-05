import Foundation
import SwiftUI

enum Fmt {
    /// "185" or "187.5" — no trailing ".0".
    static func weight(_ value: Double) -> String {
        if value.rounded() == value { return String(Int(value)) }
        return String(format: "%.1f", value)
    }

    static func weightLb(_ value: Double) -> String {
        weight(value) + " lb"
    }

    /// "45s" under a minute, "1:30" above.
    static func seconds(_ value: Int) -> String {
        if value < 60 { return "\(value)s" }
        return String(format: "%d:%02d", value / 60, value % 60)
    }

    static func duration(from start: Date, to end: Date) -> String {
        let seconds = Int(end.timeIntervalSince(start))
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        if hours > 0 { return "\(hours)h \(minutes)m" }
        return "\(minutes)m"
    }
}

extension EnvironmentValues {
    /// App-wide accent: the brand red normally, blue during a de-load week.
    /// Views use this instead of Color.accentColor so de-load can retint them.
    @Entry var accent: Color = .accentColor
}

extension View {
    func dismissKeyboard() {
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil
        )
    }
}

/// Time window for the progress charts.
enum ChartRange: String, CaseIterable, Identifiable {
    case oneMonth = "1M"
    case threeMonths = "3M"
    case sixMonths = "6M"
    case oneYear = "1Y"
    case all = "All"

    var id: String { rawValue }

    var cutoff: Date? {
        let cal = Calendar.current
        switch self {
        case .oneMonth: return cal.date(byAdding: .month, value: -1, to: .now)
        case .threeMonths: return cal.date(byAdding: .month, value: -3, to: .now)
        case .sixMonths: return cal.date(byAdding: .month, value: -6, to: .now)
        case .oneYear: return cal.date(byAdding: .year, value: -1, to: .now)
        case .all: return nil
        }
    }
}

/// Small labeled stat used in header rows on detail screens.
struct StatTile: View {
    let label: String
    let value: String

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(.title3, design: .rounded, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 12))
    }
}
