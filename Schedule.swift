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
    var allDay = false
    func displayTime(_ english:Bool) -> String {
        allDay ? (english ? "All day" : "종일") : time
    }
    func fraction(_ now: Date) -> Double {
        min(1, max(0, now.timeIntervalSince(start) / end.timeIntervalSince(start)))
    }
    var time: String { allDay ? "00:00 – 24:00" : Schedule.clock(start) + " – " + Schedule.clock(end) }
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
    enum Source: String { case timetable, calendar, both }
    func source(_ key: String) -> Source {
        Source(rawValue: prefs[key] as? String ?? "") ?? .timetable
    }

    // Build once per local day. Include the first later occurrence of each series.
    func calendarAgenda(_ now: Date) -> [Lesson] {
        let cal = Self.calendar
        let today = cal.startOfDay(for:now)
        let categories = root["calendarCategories"] as? [[Any]] ?? []
        let defaults: [Color] = [.orange,.pink,.mint]
        func color(_ index:Int) -> Color {
            if categories.indices.contains(index), let tints = categories[index].last as? [String],
               let hex = tints.last, hex.count == 7, let rgb = UInt32(hex.dropFirst(),radix:16) {
                return Color(.sRGB,red:Double(rgb>>16)/255,green:Double((rgb>>8)&255)/255,blue:Double(rgb&255)/255,opacity:1)
            }
            return defaults.indices.contains(index) ? defaults[index] : .blue
        }
        func parse(_ string:String) -> Date? {
            let parts = string.split(separator:"-").compactMap { Int($0) }
            guard parts.count == 3 else { return nil }
            return cal.date(from:DateComponents(year:parts[0],month:parts[1],day:parts[2]))
        }
        func at(_ d:Date,_ minute:Int) -> Date? {
            if minute == 1440 { return cal.date(byAdding:.day,value:1,to:d) }
            return cal.date(bySettingHour:minute/60,minute:minute%60,second:0,of:d)
        }
        var result:[Lesson] = []
        for (index,event) in (root["calendarEvents"] as? [Map] ?? []).enumerated() {
            guard let name = event["name"] as? String, let start = parse(event["date"] as? String ?? "") else { continue }
            let end = parse(event["until"] as? String ?? "") ?? start
            let kind = event["repeat"] as? Int ?? 0
            let last = parse(event["last"] as? String ?? "")
            let skip = Set((event["skip"] as? [String] ?? []).compactMap(parse))
            let weekdays = event["week"] as? [Int] ?? []
            let allDay = event["all"] as? Bool ?? false
            let firstMinute = allDay ? 0 : event["start"] as? Int ?? 0
            let lastMinute = allDay ? 1440 : event["end"] as? Int ?? 0
            let tint = color((event["cat"] as? Int ?? 1)-1)
            func append(_ d:Date,_ a:Int,_ b:Int) {
                guard let from = at(d,a),let to = at(d,b),from < to else { return }
                result.append(Lesson(id:-(index+1),title:name,room:event["place"] as? String ?? "",
                                     start:from,end:to,color:tint,temporary:false,allDay:allDay))
            }
            if kind == 0 {
                guard end >= today, !skip.contains(start) else { continue }
                let d = max(today,start)
                append(d,d == start ? firstMinute : 0,d == end ? lastMinute : 1440)
                continue
            }
            let origin = cal.dateComponents([.month,.day,.weekday],from:start)
            let firstSunday = cal.date(byAdding:.day,value:1-(origin.weekday ?? 1),to:start) ?? start
            var d = max(start,today)
            if let last = last, last < d { continue }
            // A leap-day series can go eight years between occurrences.
            let horizon = kind == 5 ? 18 : kind == 4 ? 6 : 15
            for _ in 0..<(horizon*(skip.count+2)) {
                if let last = last, d > last { break }
                let parts = cal.dateComponents([.month,.day,.weekday],from:d)
                let occurs:Bool
                switch kind {
                case 1: occurs = true
                case 2,3:
                    let days = cal.dateComponents([.day],from:firstSunday,to:d).day ?? 0
                    occurs = weekdays.contains((parts.weekday ?? 1)-1) && (kind == 2 || days % 14 < 7)
                case 4: occurs = origin.day == parts.day
                case 5: occurs = origin.month == parts.month && origin.day == parts.day
                default: occurs = false
                }
                if occurs && !skip.contains(d) {
                    append(d,firstMinute,lastMinute)
                    if d > today { break }
                }
                if kind == 4 || kind == 5 {
                    let unit:Calendar.Component = kind == 4 ? .month : .year
                    var target = origin
                    target.weekday = nil
                    target.year = cal.component(.year,from:d)
                    if kind == 4 { target.month = parts.month }
                    if let candidate = cal.date(from:target),candidate > d,cal.isDate(candidate,equalTo:d,toGranularity:unit) {
                        d = candidate
                    } else {
                        guard let boundary = cal.dateInterval(of:unit,for:d) else { break }
                        d = boundary.end
                    }
                } else {
                    guard let following = cal.date(byAdding:.day,value:1,to:d) else { break }
                    d = following
                }
            }
        }
        return result.sorted { $0.start < $1.start }
    }

    func snapshot(_ date: Date, source:Source = .timetable, agenda:[Lesson] = []) -> Moment {
        let cal = Self.calendar
        let today = cal.startOfDay(for:date)
        let tomorrow = cal.date(byAdding:.day,value:1,to:today) ?? date
        var day = source == .calendar ? [] : items(date)
        if source != .timetable {
            day += agenda.filter { $0.start >= today && $0.start < tomorrow }
        }
        func priority(_ a:Lesson,_ b:Lesson) -> Bool {
            if a.allDay != b.allDay { return !a.allDay }
            if a.end != b.end { return a.end < b.end }
            return a.id > b.id
        }
        day.sort { $0.start == $1.start ? priority($0,$1) : $0.start < $1.start }
        let active = day.filter { $0.start <= date && date < $0.end }.sorted(by:priority)
        let current = active.first
        var next = day.first { date < $0.start }
        if next == nil && source != .calendar {
            for n in 1...7 {
                guard let d = cal.date(byAdding:.day,value:n,to:date) else { continue }
                if let first = items(d).first { next = first; break }
            }
        }
        if source != .timetable, let later = agenda.first(where:{ $0.start >= tomorrow }),
           later.start < (next?.start ?? Date.distantFuture) { next = later }
        let components = Self.calendar.dateComponents([.weekday,.hour,.minute],from:date)
        let minute = (components.hour ?? 0)*60 + (components.minute ?? 0)
        let pause = (root["breaks"] as? [[Int]] ?? []).first {
            $0.count == 3 && $0[0] == (components.weekday ?? 1)-1 && $0[1] <= minute && minute < $0[2]
        }
        return Moment(date: date, day: day, current: current, next: next, pause:source == .calendar || current != nil ? nil : pause, concurrent:active.count, english: prefs["language"] as? String == "en")
    }
}

struct Moment {
    let date: Date
    let day: [Lesson]
    let current: Lesson?
    let next: Lesson?
    let pause: [Int]?
    let concurrent:Int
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
        if let c = current { return c.title + (concurrent > 1 ? " +"+String(concurrent-1) : "") }
        if day.isEmpty { return tr("일정 없음","No events") }
        return sameDay ? (date < day[0].start ? tr("시작 전","Before start") : (pause == nil ? tr("공강","Free time") : tr("쉬는 시간","Break"))) : tr("일과 종료","Done for today")
    }
    var nextLabel: String {
        guard let n = next, !sameDay else { return tr("다음 일정","Up next") }
        return n.start.formatted(.dateTime.month().day()) + tr(" 첫 일정"," · First event")
    }
    var remaining: String {
        guard until != nil else { return "" }
        if english { return current == nil ? "Starts in " + minutes + " min" : minutes + " min left" }
        return (current == nil ? "시작까지 " : "종료까지 ") + minutes + "분"
    }
    var color: Color { current?.color ?? (pause == nil ? .secondary : .mint) }
}
