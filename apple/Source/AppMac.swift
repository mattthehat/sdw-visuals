#if os(macOS)
import AppKit
import WebKit

@main @MainActor enum Main {
    static let delegate = MacApp()
    static func main() { let app = NSApplication.shared; app.delegate = delegate; app.setActivationPolicy(.regular); app.run() }
}

/// The Mac app: a control window here, and the picture on the projector when you send it there.
@MainActor final class MacApp: NSObject, NSApplicationDelegate, NSWindowDelegate, StageHost {
    private var window: NSWindow!
    private var bridge: Bridge!
    private var stage: NSWindow?
    private var awake: NSObjectProtocol?

    let platform = "mac"
    /// Any screen other than the one the controls are on.
    private var projector: NSScreen? { let mine = window?.screen ?? NSScreen.main; return NSScreen.screens.first { $0 != mine } }
    var external: Bool { projector != nil }
    var screenName: String { projector?.localizedName ?? "" }
    var showing: Bool { stage != nil }

    func applicationDidFinishLaunching(_ note: Notification) {
        menu()
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1180, height: 740), styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        window.title = "SDW Visuals"; window.titlebarAppearsTransparent = true; window.titleVisibility = .hidden
        window.backgroundColor = NSColor(srgbRed: 12 / 255, green: 17 / 255, blue: 19 / 255, alpha: 1)
        window.appearance = NSAppearance(named: .darkAqua); window.minSize = NSSize(width: 420, height: 480); window.isReleasedWhenClosed = false
        window.delegate = self
        bridge = Bridge(host: self)
        window.contentView = bridge.web
        if !window.setFrameUsingName("controls") { window.center() }
        window.setFrameAutosaveName("controls")
        window.makeKeyAndOrderFront(nil); window.makeFirstResponder(bridge.web)
        NSApp.activate(ignoringOtherApps: true)
        awake = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .idleDisplaySleepDisabled], reason: "Showing stage visuals")
        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged), name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func show(_ on: Bool) {
        if let s = stage { s.delegate = nil; s.close(); stage = nil }
        guard on else { return }
        if let p = projector {
            let w = NSWindow(contentRect: p.frame, styleMask: .borderless, backing: .buffered, defer: false)
            w.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 1)
            w.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
            w.ignoresMouseEvents = true
            w.setFrame(p.frame, display: true)
            stage = w
        } else {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 960, height: 540), styleMask: [.titled, .closable, .resizable, .miniaturizable], backing: .buffered, defer: false)
            w.title = "Stage"; w.contentAspectRatio = NSSize(width: 16, height: 9); w.collectionBehavior = .fullScreenPrimary; w.delegate = self; w.center()
            stage = w
        }
        guard let w = stage else { return }
        w.isReleasedWhenClosed = false; w.backgroundColor = .black
        w.contentView = StageView(frame: NSRect(origin: .zero, size: w.frame.size))
        w.orderFront(nil); window.makeKey()
    }
    @objc private func screensChanged() {
        if let s = stage, s.styleMask == .borderless || projector != nil { if projector == nil { show(false) } else { show(true) } }    // cable out, or a different screen
        bridge.changed()
    }
    func windowDidChangeScreen(_ note: Notification) { if note.object as? NSWindow === window { bridge?.changed() } }
    func windowWillClose(_ note: Notification) {
        guard let w = note.object as? NSWindow else { return }
        if w === stage { stage = nil; bridge.changed() } else if w === window { show(false) }
    }

    func chooseFiles() async -> [URL] {
        let p = NSOpenPanel(); p.allowedContentTypes = Library.types; p.allowsMultipleSelection = true; p.prompt = "Add loops"
        return await p.beginSheetModal(for: window) == .OK ? p.urls : []
    }

    private func menu() {
        let bar = NSMenu()
        func add(_ title: String, _ items: [NSMenuItem]) { let i = NSMenuItem(), m = NSMenu(title: title); items.forEach(m.addItem); i.submenu = m; bar.addItem(i) }
        add("SDW Visuals", [NSMenuItem(title: "About SDW Visuals", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: ""), .separator(),
                            NSMenuItem(title: "Hide SDW Visuals", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h"), NSMenuItem(title: "Quit SDW Visuals", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")])
        add("Edit", [NSMenuItem(title: "Undo", action: Selector(("undo:")), keyEquivalent: "z"), .separator(), NSMenuItem(title: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x"),
                     NSMenuItem(title: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c"), NSMenuItem(title: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v"), NSMenuItem(title: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")])
        add("Window", [NSMenuItem(title: "Minimise", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m"), NSMenuItem(title: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")])
        NSApp.mainMenu = bar
    }
}
#endif
