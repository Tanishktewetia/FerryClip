import Testing
import Foundation
@testable import FerryClipCore

@Suite struct HistoryDateFilterTests {
    var calendar: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Asia/Kolkata")!; return c }
    func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12, _ min: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }
    var now: Date { at(2026, 11, 28, 9, 30) }
    func check(_ f: HistoryDateFilter, _ date: Date) -> Bool { f.contains(date, now: now, calendar: calendar) }

    @Test func presetsUseWholeLocalDays() {
        #expect(check(.today, at(2026, 11, 28, 0, 0)))
        #expect(check(.today, at(2026, 11, 28, 23, 59)))
        #expect(!check(.today, at(2026, 11, 27, 23, 59)))
        #expect(check(.yesterday, at(2026, 11, 27, 0, 0)))
        #expect(!check(.yesterday, at(2026, 11, 28, 0, 0)))
        #expect(!check(.yesterday, at(2026, 11, 26, 23, 59)))
        #expect(check(.last7Days, at(2026, 11, 22, 0, 0)))
        #expect(!check(.last7Days, at(2026, 11, 21, 23, 59)))
        #expect(check(.last30Days, at(2026, 10, 30, 0, 0)))
        #expect(!check(.last30Days, at(2026, 10, 29, 23, 59)))
        #expect(check(.any, at(2001, 1, 1)))
    }

    @Test func customRangeIncludesBothDaysInEitherOrder() {
        let range = HistoryDateFilter.custom(from: at(2026, 11, 1, 18), to: at(2026, 11, 3, 6))
        #expect(check(range, at(2026, 11, 1, 0, 0)))
        #expect(check(range, at(2026, 11, 3, 23, 59)))
        #expect(!check(range, at(2026, 10, 31, 23, 59)))
        #expect(!check(range, at(2026, 11, 4, 0, 0)))
        let reversed = HistoryDateFilter.custom(from: at(2026, 11, 3), to: at(2026, 11, 1))
        #expect(check(reversed, at(2026, 11, 2)))
        #expect(HistoryDateFilter.custom(from: now, to: now).title == "Custom range")
    }
}
