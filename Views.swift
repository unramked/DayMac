import SwiftUI
import AppKit

final class StateModel: ObservableObject {
    @Published var moment: Moment
    @Published var visible = false
    var schedule: Schedule
    init() {
        let stored = Schedule()
        schedule = stored
        moment = stored.snapshot(Date())
    }
    func refresh() { moment = schedule.snapshot(Date()) }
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
                    Text(m.current?.time ?? "").foregroundStyle(.secondary)
                }.frame(maxWidth:.infinity,alignment:.leading)
                VStack(alignment:.trailing,spacing:8) {
                    Text(m.nextLabel).foregroundStyle(m.next?.color ?? .secondary)
                    Text(m.next?.title ?? m.tr("없음","None")).bold()
                    Text(m.next?.room ?? "").foregroundStyle(.secondary)
                    Text(m.next?.time ?? "").foregroundStyle(.secondary)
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
        let m = model.moment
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
                Text(m.current?.time ?? m.title).foregroundStyle(.secondary)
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
