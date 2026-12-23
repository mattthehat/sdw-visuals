import Foundation
import WebKit

/// What each platform supplies: choosing files, and where the stage can appear.
@MainActor protocol StageHost: AnyObject {
    var platform: String { get }
    var external: Bool { get }
    var screenName: String { get }
    var showing: Bool { get }
    func show(_ on: Bool)
    func chooseFiles() async -> [URL]
}

/// Carries calls from the shared interface to the native side, and answers them.
@MainActor final class Bridge: NSObject, WKScriptMessageHandlerWithReply {
    weak var host: StageHost?
    private(set) var web: WKWebView!

    init(host: StageHost) {
        super.init()
        self.host = host
        let c = WKWebViewConfiguration()
        c.mediaTypesRequiringUserActionForPlayback = []
        #if os(iOS)
        c.allowsInlineMediaPlayback = true
        #endif
        c.userContentController.addScriptMessageHandler(self, contentWorld: .page, name: "stage")
        web = WKWebView(frame: .zero, configuration: c)
        web.allowsLinkPreview = false
        if #available(iOS 16.4, macOS 13.3, *) { web.isInspectable = true }
        let www = Bundle.main.resourceURL!.appendingPathComponent("www", isDirectory: true)
        web.loadFileURL(www.appendingPathComponent("index.html"), allowingReadAccessTo: www)
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) async -> (Any?, String?) {
        guard let m = message.body as? [String: Any], let method = m["method"] as? String, let host else { return (nil, "Not understood") }
        let a = m["args"] as? [String: Any] ?? [:]
        let fade = (a["fade"] as? NSNumber)?.doubleValue ?? 0
        switch method {
        case "info": return (info, nil)
        case "list": return (["loops": await Library.describe()], nil)
        case "load": return (["json": UserDefaults.standard.string(forKey: "set") ?? NSNull()] as [String: Any], nil)
        case "save": UserDefaults.standard.set(a["json"] as? String, forKey: "set"); return (NSNull(), nil)
        case "play":
            guard let id = a["id"] as? String, let loop = Library.find(id) else { return (nil, "That loop is missing") }
            Stage.shared.play(id: id, url: loop.url, rate: (a["rate"] as? NSNumber)?.floatValue ?? 1, fade: fade); return (NSNull(), nil)
        case "black": Stage.shared.setBlack(a["on"] as? Bool ?? false, fade: fade); return (NSNull(), nil)
        case "show": host.show(a["on"] as? Bool ?? false); return (info, nil)
        case "importLoops": let n = await Library.add(await host.chooseFiles()); return (["loops": await Library.describe(), "added": n] as [String: Any], nil)
        case "remove":
            do { try Library.remove(a["id"] as? String ?? ""); return (["loops": await Library.describe()], nil) } catch { return (nil, error.localizedDescription) }
        default: return (nil, "Unknown request: \(method)")
        }
    }
    private var info: [String: Any] {
        guard let host else { return [:] }
        return ["platform": host.platform, "external": host.external, "screen": host.screenName, "showing": host.showing]
    }
    func changed() { send("info", info) }
    func step(_ by: Int) { send("step", ["by": by]) }
    private func send(_ name: String, _ value: [String: Any]) {
        guard let d = try? JSONSerialization.data(withJSONObject: value), let json = String(data: d, encoding: .utf8) else { return }
        web.evaluateJavaScript("window.stageEvent && window.stageEvent('\(name)', \(json))", completionHandler: nil)
    }
}
