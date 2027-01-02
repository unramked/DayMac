import SwiftUI
import Foundation

struct Lesson: Identifiable {
    let id: Int
    let title: String
    let room: String
    let start: Date
    let end: Date
    let color: Color
    let temporary: Bool
    func fraction(_ now: Date) -> Double {
        min(1, max(0, now.timeIntervalSince(start) / end.timeIntervalSince(start)))
    }
    var time: String { Schedule.clock(start) + " – " + Schedule.clock(end) }
}

struct Schedule {
    typealias Map = [String: Any]
    static var storage: URL? {
        let fm = FileManager.default
        let group = Bundle.main.object(forInfoDictionaryKey: "DayGroup") as? String ?? ""
        if !group.isEmpty && !group.hasPrefix(".") {
            return fm.containerURL(forSecurityApplicationGroupIdentifier: group)?.appendingPathComponent("Schedule.json")
        }
        return fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("DayMac").appendingPathComponent("Schedule.json")
    }
    static func read() -> Data? {
        guard let url = storage else { return nil }
        return try? Data(contentsOf: url)
    }
    let root: Map
    init(data: Data? = Schedule.read()) {
        root = (try? JSONSerialization.jsonObject(with: data ?? Data())) as? Map ?? [:]
    }
    var prefs: Map { root["prefs"] as? Map ?? [:] }
    var neon: Bool { prefs["neon"] as? Bool ?? false }
    var enabled: Bool { prefs["enabled"] as? Bool ?? true }
    var corner: String { prefs["corner"] as? String ?? "br" }
    var compact: Bool { prefs["compact"] as? Bool ?? true }
    var dark: Bool { prefs["dark"] as? Bool ?? false }
    static var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        return cal
    }
    static func clock(_ date: Date) -> String {
        let cal = calendar
        return String(format: "%02d:%02d",cal.component(.hour, from: date),cal.component(.minute, from: date))
    }
    func items(_ date: Date) -> [Lesson] {
        let cal = Self.calendar
        let day = cal.component(.weekday, from: date) - 1
        let key = String(format: "%04d-%02d-%02d",cal.component(.year,from:date),cal.component(.month,from:date),cal.component(.day,from:date))
        let rooms = root["places"] as? [String:String] ?? [:]
        let palette: [Color] = [.orange,.purple,.mint,.blue,.pink]
        let tints = root["tints"] as? [String] ?? []
        func subjectColor(_ index: Int) -> Color {
            if palette.indices.contains(index) { return palette[index] }
            guard tints.indices.contains(index), tints[index].count == 7,
                  let rgb = UInt32(tints[index].dropFirst(), radix: 16) else { return .orange }
            return Color(.sRGB, red: Double(rgb >> 16) / 255,
                         green: Double((rgb >> 8) & 255) / 255,
                         blue: Double(rgb & 255) / 255, opacity: 1)
        }
        let rows = root["events"] as? [[Any]] ?? []
        func at(_ minute: Int) -> Date? {
            if minute == 1440 { return cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: date)) }
            return cal.date(bySettingHour: minute/60, minute: minute%60, second: 0, of: date)
        }
        return rows.enumerated().compactMap { pair -> Lesson? in
            let row = pair.element
            guard row.count >= 5, row[0] as? Int == day, let a = row[1] as? Int, let b = row[2] as? Int,
                  a >= 0, b > a, b <= 1440, let start = at(a), let end = at(b), end > start,
                  let name = row[3] as? String else { return nil }
            let exceptions = row.count > 6 ? row[6] as? [String:Map] : nil
            let change = exceptions?[key]
            let room = row.count > 5 ? row[5] as? String : nil
            let index = row[4] as? Int ?? 0
            return Lesson(id: pair.offset, title: change?["name"] as? String ?? name,
                          room: change?["place"] as? String ?? room ?? rooms[name] ?? "",
                          start: start, end: end, color: subjectColor(index),
                          temporary: change != nil)
        }.sorted { $0.start < $1.start }
    }
    func snapshot(_ date: Date) -> Moment {
        let day = items(date)
        let current = day.first { $0.start <= date && date < $0.end }
        var next = day.first { date < $0.start }
        if next == nil {
            for n in 1...7 {
                guard let d = Self.calendar.date(byAdding: .day,value:n,to:date) else { continue }
                if let first = items(d).first { next = first; break }
            }
        }
        let components = Self.calendar.dateComponents([.weekday,.hour,.minute],from:date)
        let minute = (components.hour ?? 0)*60 + (components.minute ?? 0)
        let pause = (root["breaks"] as? [[Int]] ?? []).first {
            $0.count == 3 && $0[0] == (components.weekday ?? 1)-1 && $0[1] <= minute && minute < $0[2]
        }
        return Moment(date: date, day: day, current: current, next: next, pause:pause, english: prefs["language"] as? String == "en")
    }
}

struct Moment {
    let date: Date
    let day: [Lesson]
    let current: Lesson?
    let next: Lesson?
    let pause: [Int]?
    var breakTime: String? {
        guard let p = pause else { return nil }
        return String(format:"%02d:%02d – %02d:%02d",p[1]/60,p[1]%60,p[2]/60,p[2]%60)
    }
    var progress: Double {
        if let c = current { return c.fraction(date) }
        guard let p = pause, let end = until else { return 0 }
        return min(1,max(0,1-end.timeIntervalSince(date)/Double((p[2]-p[1])*60)))
    }
    let english: Bool
    func tr(_ ko:String,_ en:String) -> String { english ? en : ko }
    var sameDay: Bool { next.map { Schedule.calendar.isDate(date,inSameDayAs:$0.start) } ?? false }
    var until: Date? { current?.end ?? (sameDay ? next?.start : nil) }
    var minutes: String { until.map { String(Int(ceil($0.timeIntervalSince(date)/60))) } ?? "–" }
    var title: String {
        if let c = current { return c.title }
        if day.isEmpty { return tr("일정 없음","No events") }
        return sameDay ? (date < day[0].start ? tr("시작 전","Before class") : (pause == nil ? tr("공강","Free time") : tr("쉬는 시간","Break"))) : tr("일과 종료","Done for today")
    }
    var nextLabel: String {
        guard let n = next, !sameDay else { return tr("다음 일정","Up next") }
        return n.start.formatted(.dateTime.month().day()) + tr(" 첫 일정"," · First class")
    }
    var remaining: String {
        guard until != nil else { return "" }
        if english { return current == nil ? "Starts in " + minutes + " min" : minutes + " min left" }
        return (current == nil ? "시작까지 " : "종료까지 ") + minutes + "분"
    }
    var color: Color { current?.color ?? (pause == nil ? .secondary : .mint) }
}
