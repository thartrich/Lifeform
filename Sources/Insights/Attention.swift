import SwiftUI

/// Which days touched which areas, in the person's own marking. It says where
/// a day went and never how well, so there's nothing here to total.
struct Attention {
    /// The start of each day in the period.
    let days: [Date]
    private let touched: [Date: Set<String>]

    init(marks: [(date: Date, areas: [String])], interval: DateInterval, calendar: Calendar = .current) {
        var days: [Date] = []
        var day = calendar.startOfDay(for: interval.start)
        while day < interval.end {
            days.append(day)
            guard let next = calendar.date(byAdding: .day, value: 1, to: day), next > day else { break }
            day = next
        }
        self.days = days

        var touched: [Date: Set<String>] = [:]
        for mark in marks {
            touched[calendar.startOfDay(for: mark.date), default: []].formUnion(mark.areas)
        }
        self.touched = touched
    }

    var isEmpty: Bool { touched.values.allSatisfy(\.isEmpty) }

    func isTouched(_ area: String, on day: Date) -> Bool { touched[day]?.contains(area) ?? false }

    /// The areas on offer, then any older one these days still hold.
    func areas(_ all: [String]) -> [String] {
        let held = touched.values.reduce(into: Set<String>()) { $0.formUnion($1) }
        return all + held.subtracting(all).sorted()
    }
}

/// A row for each area and a dot for each day it was touched.
struct AttentionView: View {
    let attention: Attention
    let period: Period

    private var areas: [String] { attention.areas(AreaStore.shared.all) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Where your attention went").eyebrow()
                Text("What each day touched, as you marked it.")
                    .font(.lfCallout)
                    .foregroundStyle(.secondary)
            }
            switch period {
            case .day: day
            case .week: week
            case .month: month
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("Does this look like the \(period.title.lowercased()) you wanted?").font(.lfBodyMedium)
                Text("There's no right mix. A season can lean one way on purpose.")
                    .font(.lfCallout)
                    .foregroundStyle(.secondary)
                    .lineSpacing(3)
            }
            .padding(.top, 4)
        }
    }

    /// One day needs no grid, only what it touched.
    private var day: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(areas.filter(isTouched), id: \.self) { area in name(area) }
        }
    }

    private func isTouched(_ area: String) -> Bool {
        attention.days.contains { attention.isTouched(area, on: $0) }
    }

    private var week: some View {
        VStack(spacing: 12) {
            HStack(spacing: 4) {
                Color.clear.frame(width: 118, height: 1)
                ForEach(attention.days, id: \.self) { day in
                    Text(day.formatted(.dateTime.weekday(.narrow)))
                        .font(.lfCaption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)
            ForEach(areas, id: \.self) { area in
                HStack(spacing: 4) {
                    name(area).frame(width: 118, alignment: .leading)
                    marks(area, dot: 14)
                }
            }
        }
    }

    /// Thirty days fit best under the name.
    private var month: some View {
        VStack(alignment: .leading, spacing: 18) {
            ForEach(areas, id: \.self) { area in
                VStack(alignment: .leading, spacing: 8) {
                    name(area)
                    HStack(spacing: 0) { marks(area, dot: 8) }
                }
            }
            HStack {
                Text(edge(attention.days.first))
                Spacer()
                Text(edge(attention.days.last))
            }
            .font(.lfCaption)
            .foregroundStyle(.secondary)
            .accessibilityHidden(true)
        }
    }

    private func edge(_ day: Date?) -> String {
        day?.formatted(.dateTime.month(.abbreviated).day()) ?? ""
    }

    private func marks(_ area: String, dot: CGFloat) -> some View {
        ForEach(attention.days, id: \.self) { day in
            ZStack {
                if attention.isTouched(area, on: day) {
                    AreaDot(area: area, size: dot)
                } else {
                    Circle().fill(Theme.line).frame(width: 4, height: 4)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 16)
        }
        .accessibilityHidden(true)
    }

    /// The name opens the area's page, and says its days aloud.
    private func name(_ area: String) -> some View {
        Button { AppState.shared.openLife(area) } label: {
            AreaName(area: area)
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(spoken(area))
    }

    private func spoken(_ area: String) -> String {
        let days = attention.days.filter { attention.isTouched(area, on: $0) }
        if days.isEmpty { return "Not marked" }
        return days.map { $0.formatted(.dateTime.weekday(.wide).month(.wide).day()) }.joined(separator: ", ")
    }
}
