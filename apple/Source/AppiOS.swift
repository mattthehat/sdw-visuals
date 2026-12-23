#if os(iOS)
import AVFoundation
import UIKit
import WebKit

@main final class PhoneApp: UIResponder, UIApplicationDelegate {
    func application(_ app: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: .mixWithOthers)     // never interrupts a click or backing track
        app.isIdleTimerDisabled = true
        return true
    }
    func application(_ app: UIApplication, configurationForConnecting session: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let c = UISceneConfiguration(name: nil, sessionRole: session.role)
        // Up to iOS 26 the system offers a projector as a scene of its own; from iOS 27 the app asks for it (see HostViewController).
        c.delegateClass = session.role == .windowApplication ? ControlScene.self : ProjectorScene.self
        return c
    }
}

final class ControlScene: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let s = scene as? UIWindowScene else { return }
        if let other = HostViewController.shared.viewIfLoaded?.window?.windowScene, other !== s {     // one set of controls is enough
            UIApplication.shared.requestSceneSessionDestruction(session, options: nil); return
        }
        let w = UIWindow(windowScene: s); w.rootViewController = HostViewController.shared; w.makeKeyAndVisible(); window = w
    }
    func sceneDidBecomeActive(_ scene: UIScene) { Stage.shared.resume() }
}

/// The projector or television.
final class ProjectorScene: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let s = scene as? UIWindowScene else { return }
        s.screen.overscanCompensation = .none
        let w = UIWindow(windowScene: s), vc = UIViewController(); vc.view = StageView(frame: s.screen.bounds)
        w.rootViewController = vc; w.isHidden = false; window = w
        HostViewController.shared.projector(connected: true)
    }
    func sceneDidDisconnect(_ scene: UIScene) { window = nil; HostViewController.shared.projector(connected: false) }
}

/// The controls.
final class HostViewController: UIViewController, StageHost, UIDocumentPickerDelegate {
    static let shared = HostViewController()
    private var bridge: Bridge!
    private var picking: CheckedContinuation<[URL], Never>?
    private weak var full: FullScreenStage?
    #if SDK27
    private var accessory: Any?
    #endif

    let platform = "ios"
    private(set) var external = false
    let screenName = ""
    var showing: Bool { full != nil }

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }
    override var prefersHomeIndicatorAutoHidden: Bool { true }

    override func viewDidLoad() {
        super.viewDidLoad()
        overrideUserInterfaceStyle = .dark
        view.backgroundColor = UIColor(red: 12 / 255, green: 17 / 255, blue: 19 / 255, alpha: 1)
        bridge = Bridge(host: self)
        let web = bridge.web!
        web.isOpaque = false; web.backgroundColor = view.backgroundColor; web.scrollView.isScrollEnabled = false; web.scrollView.contentInsetAdjustmentBehavior = .never
        web.frame = view.bounds; web.autoresizingMask = [.flexibleWidth, .flexibleHeight]; view.addSubview(web)
        #if SDK27
        if #available(iOS 27.0, *) {
            let c = UISceneConfiguration(); c.delegateClass = ProjectorScene.self
            accessory = registerSceneAccessory(UISceneAccessory.externalNonInteractive(sceneConfiguration: c))
        }
        #endif
    }
    func projector(connected: Bool) {
        external = connected
        if connected, let f = full { f.dismiss(animated: false); full = nil }
        bridge?.changed()
    }
    func show(_ on: Bool) {
        if !on { full?.dismiss(animated: true); full = nil; return }
        guard !external, full == nil else { return }
        let f = FullScreenStage(); f.modalPresentationStyle = .fullScreen; f.modalTransitionStyle = .crossDissolve
        f.onStep = { [weak self] in self?.bridge.step($0) }
        f.onClose = { [weak self] in self?.full = nil; self?.bridge.changed() }
        full = f; present(f, animated: true)
    }

    func chooseFiles() async -> [URL] {
        await withCheckedContinuation { c in
            picking = c
            let p = UIDocumentPickerViewController(forOpeningContentTypes: Library.types, asCopy: true)
            p.allowsMultipleSelection = true; p.delegate = self; present(p, animated: true)
        }
    }
    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) { picking?.resume(returning: urls); picking = nil }
    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) { picking?.resume(returning: []); picking = nil }
}

/// The picture on the phone itself, for when the phone's screen is being mirrored.
final class FullScreenStage: UIViewController {
    var onStep: ((Int) -> Void)?, onClose: (() -> Void)?
    private let hint = UILabel()
    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .landscape }
    override func loadView() { view = StageView(frame: UIScreen.main.bounds) }
    override func viewDidLoad() {
        super.viewDidLoad()
        hint.text = "Swipe to change loop. Double-tap to leave."; hint.textColor = .white; hint.font = .systemFont(ofSize: 17, weight: .semibold); hint.textAlignment = .center
        hint.layer.zPosition = 2000; hint.layer.shadowOpacity = 1; hint.layer.shadowRadius = 6; hint.layer.shadowOffset = .zero; view.addSubview(hint)
        for d in [UISwipeGestureRecognizer.Direction.left, .right] { let g = UISwipeGestureRecognizer(target: self, action: #selector(swiped)); g.direction = d; view.addGestureRecognizer(g) }
        let t = UITapGestureRecognizer(target: self, action: #selector(leave)); t.numberOfTapsRequired = 2; view.addGestureRecognizer(t)
    }
    override func viewDidLayoutSubviews() { super.viewDidLayoutSubviews(); hint.frame = CGRect(x: 0, y: view.bounds.height - 70, width: view.bounds.width, height: 30) }
    override func viewDidAppear(_ animated: Bool) { super.viewDidAppear(animated); UIView.animate(withDuration: 0.6, delay: 2.5) { self.hint.alpha = 0 } }
    @objc private func swiped(_ g: UISwipeGestureRecognizer) { onStep?(g.direction == .left ? 1 : -1) }
    @objc private func leave() { dismiss(animated: true); onClose?() }
}
#endif
