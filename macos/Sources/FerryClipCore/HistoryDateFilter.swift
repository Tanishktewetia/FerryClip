import Foundation

/// Date filter for the clipboard history list. Windows and Android use the same rules:
/// presets count whole local calendar days including today, and a custom range includes both end days.
public enum HistoryDateFilter: Equatable, Sendable {
    case any, today, yesterday, last7Days, last30Days
    case custom(from: Date, to: Date)

    public static let presets: [HistoryDateFilter] = [.any, .today, .yesterday, .last7Days, .last30Days]

    public var title: String {
        switch self {
        case .any: return "Any time"
        case .today: return "Today"
        case .yesterday: return "Yesterday"
        case .last7Days: return "Last 7 days"
        case .last30Days: return "Last 30 days"
        case .custom: return "Custom range"
        }
    }

    public var isCustom: Bool { if case .custom = self { return true } else { return false } }

    /// Half-open `[start, end)` interval in local days, or nil for any time.
    public func interval(now: Date = Date(), calendar: Calendar = .current) -> (start: Date, end: Date)? {
        let today = calendar.startOfDay(for: now)
        func day(_ offset: Int, from base: Date) -> Date { calendar.date(byAdding: .day, value: offset, to: base) ?? base }
        switch self {
        case .any: return nil
        case .today: return (today, day(1, from: today))
        case .yesterday: return (day(-1, from: today), today)
        case .last7Days: return (day(-6, from: today), day(1, from: today))
        case .last30Days: return (day(-29, from: today), day(1, from: today))
        case .custom(let a, let b):
            let first = calendar.startOfDay(for: min(a, b)), last = calendar.startOfDay(for: max(a, b))
            return (first, day(1, from: last))
        }
    }

    public func contains(_ date: Date, now: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard let range = interval(now: now, calendar: calendar) else { return true }
        return date >= range.start && date < range.end
    }
}
