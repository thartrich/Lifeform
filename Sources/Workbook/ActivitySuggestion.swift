import Foundation

extension SettingsKey {
    /// The small try someone chose to carry, waiting for their next practice.
    static let nextIntention = "nextIntention"
    /// No suggestion on Today before this time.
    static let suggestionsQuietUntil = "suggestionsQuietUntil"
}

/// At most one activity that fits what's happening. It's an offer on Today,
/// never a notification, and "Not now" keeps it quiet for a while.
enum ActivitySuggestion {
    static func pick(rhythm: Rhythm, entries: [Entry], season: Season?, pages: [WorkbookPage],
                     now: Date = Date()) -> Activity? {
        // People who come in their own time find the workbook themselves.
        guard rhythm != .own else { return nil }

        func daysSince(_ date: Date) -> Int {
            Calendar.current.dateComponents([.day], from: date, to: now).day ?? 0
        }
        func isDue(_ activity: Activity, after days: Int) -> Bool {
            guard let last = pages.filter({ $0.activityRaw == activity.id }).map(\.updatedAt).max() else { return true }
            return daysSince(last) >= days
        }

        let span = rhythm == .monthly ? 30 : 7
        let noted = entries.filter { daysSince($0.date) < span && !($0.gave.isEmpty && $0.drained.isEmpty) }
        if noted.count >= (rhythm == .daily ? 3 : 1) && isDue(.gaveDrained, after: span) { return .gaveDrained }

        if let season, !season.commitment.isEmpty {
            let changedLately = season.changes.contains { daysSince($0.date) < 7 }
            if (changedLately || daysSince(season.startedAt) >= 14) && isDue(.whatMovesMe, after: 45) { return .whatMovesMe }
        }
        let isNewSeason = season.map { daysSince($0.startedAt) < 14 } ?? true
        if isNewSeason && isDue(.whereIStand, after: 60) { return .whereIStand }
        return nil
    }

    static func quietUntil(rhythm: Rhythm) -> Double {
        let days: Double = rhythm == .monthly ? 30 : 7
        return Date().addingTimeInterval(days * 86_400).timeIntervalSince1970
    }
}
