import SwiftUI
import WidgetKit

struct Entry: TimelineEntry {
    let date: Date
    let moment: Moment
    let neon: Bool
    init(_ date: Date, _ schedule: Schedule) {
        self.date = date
        neon = schedule.neon
        moment = schedule.snapshot(date)
    }
}
struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry { Entry(Date(), Schedule()) }
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        completion(Entry(Date(),Schedule()))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let schedule = Schedule(), now = Date(), cal = Schedule.calendar
        let midnight = cal.date(byAdding:.day,value:1,to:cal.startOfDay(for:now))!
        var dates: Set<Date> = [now]
        for item in schedule.items(now) {
            for date in [item.start, item.end] where date > now && date < midnight { dates.insert(date) }
        }
        let entries = dates.sorted().map { Entry($0,schedule) }
        completion(Timeline(entries:entries,policy:.after(midnight)))
    }
}
struct Tile: View {
    @Environment(\.widgetFamily) var family
    let entry: Entry
    var body: some View {
        let m = entry.moment
        HStack(spacing:16) {
            VStack(alignment:.leading,spacing:8) {
                Text(m.current?.temporary == true ? m.tr("임시 일정","Override") : m.tr("현재 일정","Now")).foregroundStyle(m.color)
                Text(m.title).bold().lineLimit(1)
                if let c = m.current {
                    Text(c.room).foregroundStyle(.secondary).lineLimit(1)
                    ProgressView(timerInterval:c.start...c.end,countsDown:false) { EmptyView() } currentValueLabel: { EmptyView() }.tint(c.color)
                        .shadow(color: entry.neon ? c.color.opacity(0.85) : .clear, radius: 4)
                }
                if let end = m.until { Text(timerInterval:entry.date...end,countsDown:true).monospacedDigit() }
            }.frame(maxWidth:.infinity,alignment:.leading)
            if family == .systemMedium {
                VStack(alignment:.trailing,spacing:8) {
                    Text(m.nextLabel).foregroundStyle(.secondary)
                    Text(m.next?.title ?? m.tr("없음","None")).bold()
                    Text(m.next?.room ?? "")
                    Text(m.next?.time ?? "").minimumScaleFactor(0.7)
                }.frame(maxWidth:.infinity,alignment:.trailing)
            }
        }.font(.system(size:16)).containerBackground(.background,for:.widget)
         .widgetURL(URL(string:"daymac://week"))
    }
}
@main struct DayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind:"DayMacSchedule",provider:Provider()) { Tile(entry:$0) }
            .configurationDisplayName(Text(Schedule().snapshot(Date()).tr("오늘의 시간표","Today’s timetable")))
            .description(Text(Schedule().snapshot(Date()).tr("현재 수업과 다음 일정","Current and next class")))
            .supportedFamilies([.systemSmall,.systemMedium])
    }
}
