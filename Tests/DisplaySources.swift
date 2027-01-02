
// Executed with Shared/Schedule.swift before packaging.
let fixture = """
{
  "prefs":{"menuSource":"timetable","cornerSource":"calendar","desktopSource":"both"},
  "events":[[1,540,590,"Math",1,"A",{"2027-01-04":{"name":"Science","place":"Lab"}}]],
  "breaks":[[1,590,600]],
  "calendarEvents":[
    {"name":"Meeting","date":"2026-12-21","until":"2026-12-21","repeat":3,"week":[1],"start":540,"end":570,"skip":["2027-01-18"]},
    {"name":"Trip","date":"2027-01-03","until":"2027-01-04","all":true},
    {"name":"Leap","date":"2024-02-29","until":"2024-02-29","repeat":5,"start":720,"end":750},
    {"name":"Month","date":"2026-12-31","until":"2026-12-31","repeat":4,"start":600,"end":660},
    {"name":"Ended","date":"2026-12-25","last":"2027-01-03","repeat":1,"start":600,"end":630}
  ]
}
"""
let testSchedule = Schedule(data:Data(fixture.utf8))
let testCalendar = Schedule.calendar
let morning = testCalendar.date(from:DateComponents(year:2027,month:1,day:4,hour:9,minute:10))!
let agenda = testSchedule.calendarAgenda(morning)
func display(_ key:String,_ date:Date) -> Moment {
    testSchedule.snapshot(date,source:testSchedule.source(key),agenda:agenda)
}
precondition(display("menuSource",morning).current?.title == "Science")
precondition(display("menuSource",morning).current?.room == "Lab")
precondition(display("cornerSource",morning).current?.title == "Meeting")
let merged = display("desktopSource",morning)
precondition(merged.day.count == 3 && merged.concurrent == 3)
precondition(merged.current?.title == "Meeting")
precondition(Set(merged.day.map { $0.id }).count == 3)
precondition(display("desktopSource",morning.addingTimeInterval(1500)).current?.title == "Science")
let restTime = morning.addingTimeInterval(45*60)
precondition(display("menuSource",restTime).pause != nil)
precondition(display("cornerSource",restTime).pause == nil)
precondition(display("cornerSource",restTime).current?.allDay == true)
precondition(!agenda.contains { $0.title == "Ended" })
precondition(agenda.filter { $0.title == "Meeting" }.count == 2)
precondition(testCalendar.component(.month,from:agenda.last(where: { $0.title == "Meeting" })!.start) == 2)
precondition(testCalendar.component(.year,from:agenda.first(where: { $0.title == "Leap" })!.start) == 2028)
precondition(display("cornerSource",morning).next?.title == "Month")
precondition(testSchedule.source("unknown") == .timetable)
print("Display source checks passed")
