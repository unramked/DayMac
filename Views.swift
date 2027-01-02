import SwiftUI
import AppKit

final class StateModel: ObservableObject {
    @Published var moment: Moment
    @Published var visible = false
    var schedule: Schedule { didSet { cachedDay = nil } }
    private var cachedDay: Date?
    private var zone = ""
    private var agenda:[Lesson] = []
    private(set) var cornerMoment: Moment
    private(set) var desktopMoment: Moment
    init() {
        let stored = Schedule()
        schedule = stored
        let initial = stored.snapshot(Date())
        moment = initial
        cornerMoment = initial
        desktopMoment = initial
        refresh()
    }
    func refresh() {
        let now = Date(), today = Schedule.calendar.startOfDay(for:now)
        let menu = schedule.source("menuSource"), corner = schedule.source("cornerSource"), desk = schedule.source("desktopSource")
        if cachedDay != today || zone != TimeZone.current.identifier {
            cachedDay = today
            zone = TimeZone.current.identifier
            agenda = [menu,corner,desk].allSatisfy { $0 == .timetable } ? [] : schedule.calendarAgenda(now)
        }
        var snapshots:[Schedule.Source:Moment] = [:]
        func make(_ source:Schedule.Source) -> Moment {
            if let cached = snapshots[source] { return cached }
            let value = schedule.snapshot(now,source:source,agenda:agenda)
            snapshots[source] = value
            return value
        }
        cornerMoment = make(corner)
        desktopMoment = make(desk)
        moment = make(menu)
    }
}
struct Detail: View {
    @ObservedObject var model: StateModel
    var body: some View {
        let m = model.moment
        VStack(spacing:8) {
            HStack(alignment:.top,spacing:8) {
                VStack(alignment:.leading,spacing:8) {
                    Text(m.current?.temporary == true ? m.tr("임시 일정","Override") : m.tr("현재 일정","Now")).foregroundStyle(m.color)
                    Text(m.title).bold()
                    Text(m.current?.room ?? "").foregroundStyle(.secondary)
                    Text(m.current?.displayTime(m.english) ?? m.breakTime ?? "").foregroundStyle(.secondary)
                }.frame(maxWidth:.infinity,alignment:.leading)
                VStack(alignment:.trailing,spacing:8) {
                    Text(m.nextLabel).foregroundStyle(m.next?.color ?? .secondary)
                    Text(m.next?.title ?? m.tr("없음","None")).bold()
                    Text(m.next?.room ?? "").foregroundStyle(.secondary)
                    Text(m.next?.displayTime(m.english) ?? "").foregroundStyle(.secondary)
                }.frame(maxWidth:.infinity,alignment:.trailing)
            }.lineLimit(1).minimumScaleFactor(0.75)
            GeometryReader { proxy in
                let n = m.day.count
                let gap = min(4.0,80.0/CGFloat(max(1,n)))
                let available = max(0,proxy.size.width-gap*CGFloat(max(n-1,0)))
                HStack(spacing:gap) {
                    ForEach(m.day) { item in
                        let selected = m.current?.id == item.id
                        let weight: CGFloat = m.current == nil || n == 1 ? 1/CGFloat(max(n,1)) : (selected ? 0.865 : 0.135/CGFloat(n-1))
                        ZStack(alignment:.leading) {
                            Capsule().fill(item.color.opacity(0.24))
                            Capsule().fill(item.color).frame(width:available*weight*CGFloat(item.fraction(m.date)))
                                .shadow(color: model.schedule.neon ? item.color.opacity(0.85) : .clear, radius: 4)
                        }.frame(width:available*weight,height:8)
                    }
                }.animation(.easeInOut(duration:0.32),value:m.current?.id)
            }.frame(height:8)
            if !m.remaining.isEmpty { Text(m.remaining).fontWeight(.medium) }
        }.font(.system(size:16)).padding(16).frame(width:352)
         .environment(\.colorScheme,model.schedule.dark ? .dark : .light)
         .background(.regularMaterial)
    }
}

struct Wedge: View {
    @ObservedObject var model: StateModel
    let corner: String
    var west: Bool { corner.hasSuffix("l") }
    var north: Bool { corner.hasPrefix("t") }
    var body: some View {
        let m = model.cornerMoment
        let origin = UnitPoint(x:west ? 0 : 1,y:north ? 0 : 1)
        ZStack {
            ZStack {
                Circle().fill(model.schedule.dark ? Color(white:0.13) : Color(white:0.99)).frame(width:496,height:496).position(x:248,y:248)
                ForEach(Array(m.day.enumerated()),id:\.element.id) { index,item in
                    let n = m.day.count
                    let focus = m.day.firstIndex { $0.id == m.current?.id }
                    let gap = min(2.4,32.0/Double(max(1,n)))
                    let available = 86-gap*Double(n-1)
                    let small = focus == nil || n == 1 ? 1.0/Double(n) : 0.135/Double(n-1)
                    let accent = focus == nil || n == 1 ? small : 0.865
                    let offset = Double(index)*small + ((focus ?? n) < index ? accent-small : 0)
                    let start = 182+Double(index)*gap+offset*available
                    let span = (focus == index ? accent : small)*available
                    let width: CGFloat = focus == index ? 12 : 4
                    Arc(a:start,b:start+span).stroke(item.color.opacity(0.25),style:StrokeStyle(lineWidth:width,lineCap:.round))
                    Arc(a:start,b:start+span*item.fraction(m.date)).stroke(item.color,style:StrokeStyle(lineWidth:width,lineCap:.round))
                        .shadow(color: model.schedule.neon ? item.color.opacity(0.85) : .clear, radius: 4)
                }
            }.frame(width:248,height:248).clipped().scaleEffect(x:west ? -1 : 1,y:north ? -1 : 1)
             .animation(.easeInOut(duration:0.4),value:m.current?.id)
            VStack(spacing:4) {
                if north { next(m) }
                Text(m.current?.displayTime(m.english) ?? m.title).foregroundStyle(.secondary)
                Text(m.title).bold()
                if m.until != nil { Text(m.minutes+m.tr("분"," min")).font(.system(size:32,weight:.bold)).foregroundStyle(m.color) }
                Text(m.current?.room ?? (m.sameDay ? m.tr("시작까지","Starts in") : "")).foregroundStyle(.secondary)
                if !north { next(m) }
            }.lineLimit(1).minimumScaleFactor(0.72).font(.system(size:16)).frame(width:152,height:168)
             .position(x:west ? 80:168,y:north ? 88:160)
        }.frame(width:248,height:248).environment(\.colorScheme,model.schedule.dark ? .dark : .light)
         .scaleEffect(model.visible ? 1 : 0.001,anchor:origin)
         .animation(.spring(response:0.32,dampingFraction:0.88),value:model.visible)
    }
    func next(_ m:Moment) -> some View {
        VStack(spacing:0) {
            Text(m.nextLabel+" · "+(m.next?.title ?? m.tr("없음","None")))
            if let n = m.next { Text(Schedule.clock(n.start)+" "+n.room).foregroundStyle(.secondary) }
        }
    }
}
struct Arc: Shape {
    var a: Double
    var b: Double
    var animatableData: AnimatablePair<Double,Double> {
        get { .init(a,b) }
        set { a = newValue.first; b = newValue.second }
    }
    func path(in rect:CGRect) -> Path {
        var path = Path()
        if b>a { path.addArc(center:CGPoint(x:248,y:248),radius:236,startAngle:.degrees(a),endAngle:.degrees(b),clockwise:false) }
        return path
    }
}

struct DesktopOptions: Equatable {
    let style, position, size: Int
    let enabled, light, neon: Bool
    let opacity: Double
    init(_ schedule: Schedule) {
        let p = schedule.prefs["desktop"] as? [String:Any] ?? [:]
        style = min(5,max(0,p["design"] as? Int ?? 0))
        position = min(3,max(0,p["pos"] as? Int ?? 0))
        size = min(2,max(0,p["size"] as? Int ?? 1))
        enabled = p["enabled"] as? Bool ?? false
        light = p["theme"] as? Int == 1
        neon = p["neon"] as? Bool ?? schedule.neon
        opacity = 1 - Double(min(75,max(0,p["alpha"] as? Int ?? 32))) / 100
    }
    var scale: CGFloat { [0.83,1.05,1.32][size] }
    var width: CGFloat { style == 1 ? 198 : 320 }
    var height: CGFloat { style == 2 ? 108 : style == 4 ? 164 : 198 }
}

struct DesktopCard: View {
    @ObservedObject var model: StateModel
    let options: DesktopOptions
    private var m: Moment { model.desktopMoment }
    private var tint: Color { m.current?.color ?? m.next?.color ?? .secondary }
    private var glow: Color { options.neon ? tint.opacity(0.85) : .clear }
    private var period: String {
        guard let c = m.current else { return m.title }
        if c.id < 0 { return c.allDay ? m.tr("종일","All day") : m.tr("캘린더","Calendar") }
        guard let i = m.day.filter({ $0.id >= 0 }).firstIndex(where: { $0.id == c.id }) else { return m.title }
        return m.tr("\(i+1)교시","Period \(i+1)")
    }
    private var heading: some View {
        HStack {
            Image(nsImage:NSApplication.shared.applicationIconImage).resizable().frame(width:24,height:24)
            Text("DayMac").bold()
            Spacer()
            Text(m.date.formatted(.dateTime.weekday(.wide)) + " · " + period).foregroundStyle(.secondary)
        }
    }
    private var bar: some View {
        GeometryReader { geo in
            let n = max(1,m.day.count)
            let gap = min(4,geo.size.width / CGFloat(n*3))
            let available = geo.size.width - gap * CGFloat(n-1)
            HStack(spacing:gap) {
                ForEach(m.day) { item in
                    let selected = item.id == m.current?.id
                    let share: CGFloat = m.current == nil || n == 1 ? 1/CGFloat(n) : selected ? 0.83 : 0.17/CGFloat(n-1)
                    ZStack(alignment:.leading) {
                        Capsule().fill(item.color.opacity(0.28))
                        Capsule().fill(item.color)
                            .frame(width:available*share*CGFloat(item.fraction(m.date)))
                            .shadow(color:options.neon ? item.color : .clear,radius:4)
                    }.frame(width:available*share)
                }
            }
        }.frame(height:7)
    }
    private var next: some View {
        HStack {
            Text(m.nextLabel).foregroundStyle(.secondary)
            if let n = m.next {
                Text(n.title).bold().foregroundStyle(n.color)
                Spacer()
                Text(n.allDay ? m.tr("종일","All day") : Schedule.clock(n.start))
                Text(n.room).foregroundStyle(.secondary)
            } else { Text("–") }
        }
    }
    private var countdown: some View {
        ZStack {
            Circle().stroke(tint.opacity(0.24),lineWidth:7)
            Circle().trim(from:0,to:CGFloat(m.current?.fraction(m.date) ?? 0))
                .stroke(tint,style:StrokeStyle(lineWidth:7,lineCap:.round))
                .rotationEffect(.degrees(-90)).shadow(color:glow,radius:5)
            VStack(spacing:0) {
                Text(m.minutes).font(.system(size:36,weight:.semibold))
                Text(m.current == nil ? (m.until == nil ? "" : m.tr("분 후 시작","min to start")) : m.tr("분 남음","min left")).font(.caption)
            }
        }.frame(width:100,height:100)
    }
    private func column(_ item:Lesson?, _ label:String, _ title:String) -> some View {
        VStack(alignment:.leading,spacing:6) {
            Text(label).foregroundStyle(item?.color ?? .secondary).bold()
            Text(title).font(.title2.bold())
            Text(item?.displayTime(m.english) ?? "–")
            Text(item?.room ?? "").foregroundStyle(.secondary)
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
    private var agenda: some View {
        VStack(spacing:8) {
            heading
            ForEach(Array(m.day.filter { $0.end > m.date }.prefix(4))) { item in
                HStack {
                    Text(item.allDay ? m.tr("종일","All day") : Schedule.clock(item.start)).monospacedDigit()
                    Circle().fill(item.color).frame(width:8,height:8)
                    Text(item.title).bold()
                    Spacer()
                    Text(item.room).foregroundStyle(.secondary)
                }.padding(5).background(item.color.opacity(item.id == m.current?.id ? 0.22 : 0),in:RoundedRectangle(cornerRadius:8))
            }
            if !m.sameDay && m.current == nil { Spacer(); next }
            Spacer(minLength:0)
        }
    }
    private var blocks: some View {
        let focus = m.day.firstIndex(where: { $0.end > m.date }) ?? max(0,m.day.count-1)
        let start = min(max(0,focus-6),max(0,m.day.count-14))
        let columns = min(7,max(1,m.day.count))
        return LazyVGrid(columns:Array(repeating:GridItem(.flexible(minimum:0),spacing:4),count:columns),spacing:4) {
            ForEach(Array(m.day.dropFirst(start).prefix(14))) { item in
                let selected = item.id == m.current?.id
                VStack(spacing:3) {
                    Text(item.allDay ? m.tr("종일","All day") : Schedule.clock(item.start)).font(.caption2)
                    Text(item.title).bold()
                }.frame(maxWidth:.infinity).frame(height:m.day.count > 7 ? 42 : 78)
                .background(item.color.opacity(selected ? 0.85 : 0.24),in:RoundedRectangle(cornerRadius:9))
                .shadow(color:selected ? glow : .clear,radius:4)
            }
        }
    }
    @ViewBuilder private var layout: some View {
        switch options.style {
        case 1:
            countdown
            Spacer()
            Text(m.title).bold()
            Text(m.current?.room ?? m.next?.title ?? "").foregroundStyle(.secondary)
        case 3: agenda
        case 4:
            HStack(spacing:12) {
                column(m.current,m.tr("지금","Now"),m.title)
                Divider()
                column(m.next,m.nextLabel,m.next?.title ?? "–")
            }
            Spacer(minLength:12)
            bar
        case 5:
            heading
            Spacer()
            if m.day.isEmpty { next } else { blocks }
            Spacer()
            HStack {
                Text(m.title).bold()
                Text(m.current?.room ?? "")
                Spacer()
                Text(m.remaining).foregroundStyle(tint)
            }
        default:
            if options.style == 0 { heading; Spacer() }
            HStack {
                VStack(alignment:.leading,spacing:3) {
                    Text(m.title).font(.title2.bold())
                    if let c = m.current { Text(options.style == 0 ? c.displayTime(m.english) + "  " + c.room : c.room).foregroundStyle(.secondary) }
                }
                Spacer()
                Text(m.remaining).font(.system(size:options.style == 2 ? 15 : 18,weight:.bold)).foregroundStyle(tint)
            }
            Spacer(minLength:5)
            bar
            Spacer(minLength:5)
            next
        }
    }
    var body: some View {
        VStack(spacing:0) { layout }
            .font(.system(size:13)).lineLimit(1).minimumScaleFactor(0.65)
            .padding(options.style == 2 ? 14 : 20)
            .frame(width:options.width,height:options.height)
            .background((options.light ? Color.white : Color(red:0.066,green:0.106,blue:0.2)).opacity(options.opacity))
            .clipShape(RoundedRectangle(cornerRadius:24))
            .overlay(RoundedRectangle(cornerRadius:24).strokeBorder(.white.opacity(0.27)))
            .environment(\.colorScheme,options.light ? .light : .dark)
            .scaleEffect(options.scale)
            .frame(width:options.width*options.scale,height:options.height*options.scale)
    }
}
