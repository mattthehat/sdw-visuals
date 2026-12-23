import AVFoundation
import QuartzCore
#if os(macOS)
import AppKit
typealias PlatformView = NSView
#else
import UIKit
typealias PlatformView = UIView
#endif

/// One loop, playing without a gap. `AVPlayerLooper` queues the next pass before the current one ends.
private final class Deck {
    let id: String
    let layer: AVPlayerLayer
    private let player = AVQueuePlayer()
    private let looper: AVPlayerLooper
    private var ready: NSKeyValueObservation?

    init(id: String, url: URL, rate: Float) {
        self.id = id
        player.isMuted = true
        player.preventsDisplaySleepDuringVideoPlayback = true
        player.automaticallyWaitsToMinimizeStalling = false
        looper = AVPlayerLooper(player: player, templateItem: AVPlayerItem(url: url))
        layer = AVPlayerLayer(player: player)
        layer.videoGravity = .resizeAspectFill
        layer.backgroundColor = nil
        setRate(rate)
    }
    func setRate(_ rate: Float) { player.defaultRate = rate; player.playImmediately(atRate: rate) }
    /// Runs once, when the first picture is ready to show.
    func whenReady(_ go: @escaping () -> Void) {
        ready = layer.observe(\.isReadyForDisplay, options: [.initial, .new]) { [weak self] layer, _ in
            guard layer.isReadyForDisplay else { return }
            DispatchQueue.main.async { guard let self, self.ready != nil else { return }; self.ready = nil; go() }
        }
    }
    func stop() { ready = nil; looper.disableLooping(); player.pause(); player.removeAllItems(); layer.removeFromSuperlayer() }
}

/// What the audience should see. Every open stage view follows this.
final class Stage {
    static let shared = Stage()
    private(set) var id = ""
    private(set) var url: URL?
    private(set) var rate: Float = 1
    private(set) var black = false
    private var views = NSHashTable<StageView>.weakObjects()

    func play(id: String, url: URL, rate: Float, fade: Double) {
        self.id = id; self.url = url; self.rate = rate
        views.allObjects.forEach { $0.follow(fade: fade) }
    }
    func setBlack(_ on: Bool, fade: Double) { black = on; views.allObjects.forEach { $0.shade(on, fade: fade) } }
    func resume() { views.allObjects.forEach { $0.follow(fade: 0) } }
    fileprivate func attach(_ view: StageView) { views.add(view); view.shade(black, fade: 0); view.follow(fade: 0) }
}

/// The picture itself: loops fading over one another, and a black shade on top.
final class StageView: PlatformView {
    private var decks: [Deck] = []
    private let shadeLayer = CALayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        #if os(macOS)
        wantsLayer = true
        layer = CALayer()
        #endif
        root.backgroundColor = CGColor(red: 0, green: 0, blue: 0, alpha: 1)
        root.masksToBounds = true
        shadeLayer.backgroundColor = CGColor(red: 0, green: 0, blue: 0, alpha: 1)
        shadeLayer.opacity = 0
        shadeLayer.zPosition = 1000
        root.addSublayer(shadeLayer)
        Stage.shared.attach(self)
    }
    required init?(coder: NSCoder) { fatalError("not used") }

    #if os(macOS)
    private var root: CALayer { layer! }
    override func layout() { super.layout(); fit() }
    #else
    private var root: CALayer { layer }
    override func layoutSubviews() { super.layoutSubviews(); fit() }
    #endif

    private func fit() {
        CATransaction.begin(); CATransaction.setDisableActions(true)
        shadeLayer.frame = root.bounds
        decks.forEach { $0.layer.frame = root.bounds }
        CATransaction.commit()
    }

    fileprivate func follow(fade: Double) {
        guard let url = Stage.shared.url else { return }
        if let top = decks.last, top.id == Stage.shared.id { top.setRate(Stage.shared.rate); return }
        while decks.count > 2 { decks.removeFirst().stop() }        // quick changes never pile up more than three
        let deck = Deck(id: Stage.shared.id, url: url, rate: Stage.shared.rate)
        decks.append(deck)
        CATransaction.begin(); CATransaction.setDisableActions(true)
        deck.layer.opacity = 0; deck.layer.frame = root.bounds; root.addSublayer(deck.layer)
        CATransaction.commit()
        deck.whenReady { [weak self, weak deck] in
            guard let self, let deck else { return }
            self.fade(deck.layer, to: 1, over: fade) { [weak self, weak deck] in
                guard let self, let deck, let i = self.decks.firstIndex(where: { $0 === deck }) else { return }
                self.decks[..<i].forEach { $0.stop() }              // now hidden underneath
                self.decks.removeSubrange(..<i)
            }
        }
    }
    fileprivate func shade(_ on: Bool, fade: Double) { self.fade(shadeLayer, to: on ? 1 : 0, over: fade) {} }

    private func fade(_ layer: CALayer, to value: Float, over seconds: Double, done: @escaping () -> Void) {
        let from = layer.presentation()?.opacity ?? layer.opacity
        CATransaction.begin(); CATransaction.setDisableActions(true); CATransaction.setCompletionBlock(done)
        layer.opacity = value
        if seconds > 0 {
            let a = CABasicAnimation(keyPath: "opacity"); a.fromValue = from; a.toValue = value; a.duration = seconds
            a.timingFunction = CAMediaTimingFunction(name: .linear)
            layer.add(a, forKey: "fade")
        } else { layer.removeAnimation(forKey: "fade") }
        CATransaction.commit()
    }
}
