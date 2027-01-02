import AppKit
import SwiftUI
import WebKit
import WidgetKit
import ServiceManagement
import Sparkle

@main final class DayApp: NSObject, NSApplicationDelegate, WKScriptMessageHandler, WKUIDelegate, WKNavigationDelegate {
    static func main() {
        let app = NSApplication.shared
        let delegate = DayApp()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
    let model = StateModel()
    let popover = NSPopover()
    let status = NSStatusBar.system.statusItem(withLength:NSStatusItem.variableLength)
    var window: NSWindow!
    var web: WKWebView!
    var desktopPanel: NSPanel?
    var desktopOptions: DesktopOptions?
    var panel: NSPanel!
    var availableVersion = ""
    var updater: SPUStandardUpdaterController?
    var timer: Timer?
    var tracking: Timer?
    var screen: NSScreen?
    var loaded = false
    var pending = "week"
    var lastSave: Data?
    var readyToWrite = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        let defaults = UserDefaults.standard
        if defaults.string(forKey:"DayMacLanguage") == nil {
            NSApp.activate(ignoringOtherApps:true)
            let language = NSAlert()
            language.messageText = "DayMac"
            language.informativeText = "언어를 선택하세요 · Choose a language"
            language.addButton(withTitle:"한국어")
            language.addButton(withTitle:"English")
            let choice = language.runModal() == .alertSecondButtonReturn ? "en" : "ko"
            defaults.set(choice,forKey:"DayMacLanguage")
        }
        installMenus()
        if let b = status.button {
            b.target = self
            b.action = #selector(clicked)
            b.sendAction(on:[.leftMouseUp,.rightMouseUp])
        }
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(rootView:Detail(model:model))
        panel = NSPanel(contentRect:NSRect(x:0,y:0,width:248,height:248),styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.ignoresMouseEvents = true
        panel.level = .popUpMenu
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary,.ignoresCycle]
        configurePanel()
        prepareEditor()
        update()
        timer = Timer.scheduledTimer(withTimeInterval:1,repeats:true) { [weak self] _ in self?.update() }
        tracking = Timer.scheduledTimer(withTimeInterval:0.08,repeats:true) { [weak self] _ in self?.track() }
        open()
        configureUpdates()
    }
    func installMenus() {
        let main = NSMenu()
        let app = NSMenu(title:"DayMac")
        app.addItem(withTitle:tr("시간표","Timetable"),action:#selector(open),keyEquivalent:",").target = self
        app.addItem(withTitle:tr("업데이트 확인…","Check for Updates…"),action:#selector(checkUpdates),keyEquivalent:"").target = self
        app.addItem(.separator())
        app.addItem(withTitle:tr("종료","Quit DayMac"),action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        let appItem = NSMenuItem()
        main.addItem(appItem)
        appItem.submenu = app
        let edit = NSMenu(title:tr("편집","Edit"))
        for (name,sel,key) in [(tr("실행 취소","Undo"),"undo:","z"),(tr("잘라내기","Cut"),"cut:","x"),(tr("복사","Copy"),"copy:","c"),(tr("붙여넣기","Paste"),"paste:","v"),(tr("전체 선택","Select All"),"selectAll:","a")] {
            edit.addItem(withTitle:name,action:NSSelectorFromString(sel),keyEquivalent:key)
        }
        let editItem = NSMenuItem()
        main.addItem(editItem)
        editItem.submenu = edit
        let win = NSMenu(title:tr("윈도우","Window"))
        win.addItem(withTitle:tr("닫기","Close"),action:#selector(NSWindow.performClose(_:)),keyEquivalent:"w")
        let winItem = NSMenuItem()
        main.addItem(winItem)
        winItem.submenu = win
        NSApp.mainMenu = main
    }
    var english: Bool { UserDefaults.standard.string(forKey:"DayMacLanguage") == "en" }
    func tr(_ ko:String,_ en:String) -> String { english ? en : ko }
    func injectPreferences(_ content:WKUserContentController) {
        content.removeAllUserScripts()
        let lang = english ? "en" : "ko"
        content.addUserScript(WKUserScript(source:"window.dayLanguage='\(lang)'",injectionTime:.atDocumentStart,forMainFrameOnly:true))
        if let data = lastSave, readyToWrite {
            let source = "window.initialSchedule=JSON.parse(new TextDecoder().decode(Uint8Array.from(atob('" + data.base64EncodedString() + "'),c=>c.charCodeAt(0))))"
            content.addUserScript(WKUserScript(source:source,injectionTime:.atDocumentStart,forMainFrameOnly:true))
        }
    }
    func changeLanguage(_ lang:String) {
        guard lang == "ko" || lang == "en" else { return }
        UserDefaults.standard.set(lang,forKey:"DayMacLanguage")
        installMenus()
        pending = "general"
        loaded = false
        injectPreferences(web.configuration.userContentController)
        web.reload()
    }
    func prepareEditor() {
        let config = WKWebViewConfiguration()
        let content = config.userContentController
        content.add(self,name:"dayStore")
        content.add(self,name:"dayUpdates")
        config.websiteDataStore = .nonPersistent()
        lastSave = Schedule.read()
        readyToWrite = Schedule.storage != nil && (lastSave == nil || model.schedule.root["events"] != nil)
        injectPreferences(content)
        web = WKWebView(frame:.zero,configuration:config)
        web.uiDelegate = self
        web.navigationDelegate = self
        window = NSWindow(contentRect:NSRect(x:0,y:0,width:1248,height:800),styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false)
        window.title = "DayMac"
        window.titleVisibility = .hidden
        window.minSize = NSSize(width:928,height:600)
        window.isReleasedWhenClosed = false
        window.contentView = web
        window.center()
        window.setFrameAutosaveName("DayMain")
        guard let file = Bundle.main.url(forResource:"Editor",withExtension:"html") else { return alert(tr("시간표 파일을 찾지 못했습니다.","Timetable file not found.")) }
        web.loadFileURL(file,allowingReadAccessTo:file)
        if !readyToWrite { alert(tr("일정 저장소를 열 수 없습니다. 앱 그룹 서명과 저장 파일을 확인하세요. 변경은 저장되지 않습니다.","Cannot open schedule storage. Check the app group and file permissions. Changes will not be saved.")) }
    }
    func webView(_ webView:WKWebView, didFinish navigation: WKNavigation!) {
        loaded = true
        syncUpdateControls()
        navigate()
    }
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy)->Void) {
        decisionHandler(navigationAction.request.url?.standardizedFileURL.path == Bundle.main.url(forResource:"Editor",withExtension:"html")?.standardizedFileURL.path ? .allow : .cancel)
    }
    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message:String, initiatedByFrame frame:WKFrameInfo, completionHandler:@escaping (Bool)->Void) {
        let a = NSAlert()
        a.messageText = message
        let save = message.contains("저장할까요") || message.hasPrefix("Save")
        let delete = message.contains("삭제") || message.hasPrefix("Delete")
        a.addButton(withTitle:save ? tr("저장","Save") : (delete ? tr("삭제","Delete") : tr("교체","Replace")))
        a.addButton(withTitle:tr("취소","Cancel"))
        a.beginSheetModal(for:window) { completionHandler($0 == .alertFirstButtonReturn) }
    }
    func userContentController(_ controller:WKUserContentController,didReceive message:WKScriptMessage) {
        guard message.frameInfo.isMainFrame,
              message.frameInfo.request.url?.standardizedFileURL.path == Bundle.main.url(forResource:"Editor",withExtension:"html")?.standardizedFileURL.path else { return }
        if message.name == "dayUpdates" {
            switch message.body as? String {
            case "ko": changeLanguage("ko")
            case "en": changeLanguage("en")
            case "check": checkUpdates()
            case "toggle": toggleAuto()
            default: break
            }
            return
        }
        guard readyToWrite,
              let value = message.body as? String, let data = value.data(using:.utf8), data != lastSave,
              let url = Schedule.storage else { return }
        let updated = Schedule(data:data)
        guard updated.root["events"] is [[Any]] else { return }
        do {
            try FileManager.default.createDirectory(at:url.deletingLastPathComponent(),withIntermediateDirectories:true)
            try data.write(to:url,options:.atomic)
            lastSave = data
            model.schedule = updated
            configurePanel()
            update()
            WidgetCenter.shared.reloadAllTimelines()
        } catch { alert(error.localizedDescription) }
    }
    func applicationDidChangeScreenParameters(_ notification: Notification) {
        configureDesktop(force:true)
    }
    func configureDesktop(force:Bool = false) {
        let options = DesktopOptions(model.schedule)
        guard force || options != desktopOptions else { return }
        desktopOptions = options
        guard options.enabled, let display = NSScreen.screens.first else {
            desktopPanel?.orderOut(nil)
            desktopPanel = nil
            return
        }
        let f = display.visibleFrame.insetBy(dx:24,dy:24)
        let w = options.width * options.scale, h = options.height * options.scale
        let x = options.position % 2 == 0 ? f.minX : f.maxX - w
        let y = options.position < 2 ? f.maxY - h : f.minY
        let rect = NSRect(x:x,y:y,width:w,height:h).integral
        let widget = desktopPanel ?? NSPanel(contentRect:rect,styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        widget.level = NSWindow.Level(rawValue:Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        widget.collectionBehavior = [.canJoinAllSpaces,.stationary,.ignoresCycle,.fullScreenNone]
        widget.isOpaque = false
        widget.backgroundColor = .clear
        widget.ignoresMouseEvents = true
        widget.hidesOnDeactivate = false
        widget.hasShadow = false
        widget.isReleasedWhenClosed = false
        widget.contentView = NSHostingView(rootView:DesktopCard(model:model,options:options))
        widget.setFrame(rect,display:true)
        widget.orderFrontRegardless()
        desktopPanel = widget
    }
    func configurePanel() {
        configureDesktop()
        model.visible = false
        panel.orderOut(nil)
        panel.contentView = NSHostingView(rootView:Wedge(model:model,corner:model.schedule.corner))
    }
    func track() {
        guard model.schedule.enabled else { return }
        let mouse = NSEvent.mouseLocation
        guard let s = NSScreen.screens.first(where:{$0.frame.contains(mouse)}) else { return }
        let f = s.frame, c = model.schedule.corner
        let west = c.hasSuffix("l"), north = c.hasPrefix("t")
        let x = west ? f.minX : f.maxX
        let y = north ? f.maxY : f.minY
        let distance = hypot(mouse.x-x,mouse.y-y)
        let on = distance < (model.visible && screen === s ? 252 : 24)
        if on && (!model.visible || screen !== s) {
            screen = s
            panel.setFrameOrigin(NSPoint(x:west ? x:x-248,y:north ? y-248:y))
            panel.orderFrontRegardless()
            model.visible = true
        } else if !on && model.visible {
            model.visible = false
            DispatchQueue.main.asyncAfter(deadline:.now()+0.4) { [weak self] in
                if self?.model.visible == false { self?.panel.orderOut(nil) }
            }
        }
    }
    func update() {
        model.refresh()
        let m = model.moment
        guard let b = status.button else { return }
        let image = NSImage(size:NSSize(width:24,height:24))
        image.lockFocus()
        let circle = NSBezierPath(ovalIn:NSRect(x:2,y:2,width:20,height:20))
        NSColor.gray.withAlphaComponent(0.4).setStroke()
        circle.lineWidth = 2
        circle.stroke()
        let arc = NSBezierPath()
        arc.appendArc(withCenter:NSPoint(x:12,y:12),radius:10,startAngle:90,endAngle:90-360*CGFloat(m.current?.fraction(m.date) ?? 0),clockwise:true)
        NSColor(m.color).setStroke()
        arc.lineWidth = 2
        if let item = m.current, item.fraction(m.date) > 0 {
            NSGraphicsContext.saveGraphicsState()
            if model.schedule.neon {
                let glow = NSShadow()
                glow.shadowColor = NSColor(m.color).withAlphaComponent(0.85)
                glow.shadowBlurRadius = 2
                glow.shadowOffset = .zero
                glow.set()
            }
            arc.stroke()
            NSGraphicsContext.restoreGraphicsState()
        }
        let text = m.minutes as NSString
        let attrs: [NSAttributedString.Key:Any] = [.font:NSFont.monospacedDigitSystemFont(ofSize:8,weight:.bold),.foregroundColor:NSColor.labelColor]
        let size = text.size(withAttributes:attrs)
        text.draw(at:NSPoint(x:12-size.width/2,y:12-size.height/2),withAttributes:attrs)
        image.unlockFocus()
        b.image = image
        b.title = model.schedule.compact ? "" : " "+m.title
        b.toolTip = m.title+" "+m.remaining
    }
    @objc func clicked() {
        guard let b = status.button else { return }
        if NSApp.currentEvent?.type == .rightMouseUp || NSApp.currentEvent?.modifierFlags.contains(.control) == true {
            popover.close()
            let menu = NSMenu()
            menu.addItem(withTitle:tr("시간표 열기","Open Timetable"),action:#selector(open),keyEquivalent:"").target = self
            menu.addItem(withTitle:tr("설정","Settings"),action:#selector(general),keyEquivalent:"").target = self
            let login = menu.addItem(withTitle:tr("로그인 시 시작","Launch at Login"),action:#selector(toggleLogin),keyEquivalent:"")
            login.target = self
            login.state = SMAppService.mainApp.status == .enabled ? .on : .off
            menu.addItem(.separator())
            let auto = menu.addItem(withTitle:tr("자동 업데이트","Automatic Updates"),action:#selector(toggleAuto),keyEquivalent:"")
            auto.target = self
            auto.state = autoEnabled ? .on : .off
            menu.addItem(withTitle:tr("업데이트 확인…","Check for Updates…"),action:#selector(checkUpdates),keyEquivalent:"").target = self
            menu.addItem(withTitle:tr("종료","Quit DayMac"),action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
            menu.popUp(positioning:nil,at:NSPoint(x:0,y:b.bounds.minY),in:b)
        } else if popover.isShown { popover.close() }
        else { popover.show(relativeTo:b.bounds,of:b,preferredEdge:.minY) }
    }
    @objc func toggleLogin() {
        do {
            let service = SMAppService.mainApp
            if service.status == .enabled { try service.unregister() }
            else { try service.register() }
            if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
        } catch { alert(error.localizedDescription) }
    }
    func navigate() {
        if loaded { web.evaluateJavaScript("window.openDayTab?.('"+pending+"')",completionHandler:nil) }
    }
    @objc func general() { show("general") }
    @objc func open() { show("week") }
    func show(_ tab:String) {
        pending = tab
        guard window != nil else { return }
        NSApp.activate(ignoringOtherApps:true)
        window.makeKeyAndOrderFront(nil)
        navigate()
    }
    func applicationShouldHandleReopen(_ sender:NSApplication, hasVisibleWindows flag:Bool) -> Bool { open();return true }
    func application(_ application:NSApplication, open urls:[URL]) { open() }
    func alert(_ message:String) { let a = NSAlert();a.messageText = message;a.runModal() }
}

extension DayApp: SPUUpdaterDelegate {
    var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey:"CFBundleShortVersionString") as? String ?? "–"
    }
    func configureUpdates() {
        guard let url = Bundle.main.object(forInfoDictionaryKey:"SUFeedURL") as? String,
              url.hasPrefix("https://"), let key = Bundle.main.object(forInfoDictionaryKey:"SUPublicEDKey") as? String,
              Data(base64Encoded:key)?.count == 32 else { return }
        let defaults = UserDefaults.standard
        let previous = defaults.string(forKey:"DayMacLastRunVersion")
        defaults.set(appVersion,forKey:"DayMacLastRunVersion")
        if defaults.bool(forKey:"DayMacDidChooseUpdates") {
            if previous != appVersion,
               let url = Bundle.main.url(forResource:"v" + appVersion,withExtension:"md",subdirectory:"notes"),
               let raw = try? String(contentsOf:url,encoding:.utf8),
               let changes = english ? raw.components(separatedBy:"## 변경 사항").first : raw.components(separatedBy:"## 변경 사항").last {
                let notice = NSAlert()
                notice.messageText = "DayMac " + appVersion + tr(" 업데이트 완료"," installed")
                notice.informativeText = changes.components(separatedBy:"\n").filter { !$0.hasPrefix("##") }.joined(separator:"\n").trimmingCharacters(in:.whitespacesAndNewlines)
                notice.addButton(withTitle:tr("확인","OK"))
                notice.beginSheetModal(for:window) { [weak self] _ in self?.startUpdates() }
                return
            }
            startUpdates()
            return
        }
        let prompt = NSAlert()
        prompt.messageText = tr("DayMac 자동 업데이트를 켤까요?","Enable automatic updates for DayMac?")
        prompt.informativeText = tr("앱을 시작할 때와 실행 중 매시간 새 버전을 확인하고 알려드립니다. 일반 설정에서 변경할 수 있습니다.","DayMac checks for new versions at launch and every hour while running. You can change this in General.")
        prompt.addButton(withTitle:tr("자동 업데이트 켜기","Enable Automatic Updates"))
        prompt.addButton(withTitle:tr("직접 확인","Check Manually"))
        prompt.beginSheetModal(for:window) { [weak self] response in
            guard let self else { return }
            let enabled = response == .alertFirstButtonReturn
            defaults.set(enabled,forKey:"SUEnableAutomaticChecks")
            defaults.set(enabled,forKey:"SUAutomaticallyUpdate")
            defaults.set(true,forKey:"DayMacDidChooseUpdates")
            self.startUpdates()

        }
    }
    func startUpdates() {
        updater = SPUStandardUpdaterController(startingUpdater:true,updaterDelegate:self,userDriverDelegate:nil)
        if let engine = updater?.updater {
            engine.updateCheckInterval = 3600
            if engine.automaticallyChecksForUpdates { engine.checkForUpdatesInBackground() }
        }
        syncUpdateControls()
    }
    func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        availableVersion = item.displayVersionString
        syncUpdateControls()
    }
    func syncUpdateControls() {
        guard loaded else { return }
        let data: [String:Any] = ["newVersion":availableVersion,"version":appVersion,"enabled":autoEnabled,"available":updater != nil]
        guard let encoded = try? JSONSerialization.data(withJSONObject:data),
              let json = String(data:encoded,encoding:.utf8) else { return }
        web.evaluateJavaScript("window.dayUpdateState(" + json + ")",completionHandler:nil)
    }
    var autoEnabled: Bool { updater?.updater.automaticallyChecksForUpdates ?? false }
    @objc func toggleAuto() {
        guard let engine = updater?.updater else { return }
        let enabled = !autoEnabled
        engine.automaticallyChecksForUpdates = enabled
        engine.automaticallyDownloadsUpdates = enabled
        syncUpdateControls()
    }
    @objc func checkUpdates() {
        guard let controller = updater else { return alert(tr("업데이트는 공식 배포판에서 사용할 수 있습니다.","Updates are available in official releases.")) }
        controller.checkForUpdates(nil)
    }
}
