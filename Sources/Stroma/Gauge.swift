// A gauge pill at the top center of a screen: one fixed size (it never reflows), a frosted background that is what is
// kept, a colored part from the right that is what is being used up, a short text, and an optional button. Like
// Banner it never becomes the active window; the pill itself lets clicks through and only the button takes them (it
// sits in a window of its own, which fades in and out with the pill). Changes can be announced to VoiceOver. Needs a
// running NSApplication (Helper.run()).
//
// Every change is animated, with the durations of the shared tokens (Tokens.motion…): the pill and its button fade in
// (0.2 s) and out (0.4 s) together; the fill glides to a new width and crossfades to a new color (0.4 s); text, the note
// and the button's symbol crossfade (0.15 s). With Reduce Motion on, the fill jumps to its width instead of gliding and
// every fade takes half as long.
import AppKit

public final class Gauge {
    private let size: NSSize
    private let panel: NSPanel
    private let buttonPanel: NSPanel
    private let frost = NSVisualEffectView()
    private let used = FillView()
    private let label = NSTextField(labelWithString: "")
    private let detail = NSTextField(labelWithString: "")   // a very small, quiet note beside the button
    private let button = FirstClickButton()
    private var onClick: (() -> Void)?
    private var symbol: String?
    private var usedWidth: NSLayoutConstraint!
    public private(set) var isShown = false
    private var fadingOut = false
    private var buttonShown = false
    private var generation = 0   // each show or hide moves it on; a finished animation acts only if it is still current

    public init(size: NSSize = Style.gaugeSize) {
        _ = NSApplication.shared
        // An accessory app before any panel exists: only then can its panels join other apps' full-screen spaces.
        if NSApplication.shared.activationPolicy() != .accessory { NSApplication.shared.setActivationPolicy(.accessory) }
        self.size = size
        panel = Gauge.makePanel(size)
        panel.ignoresMouseEvents = true
        let bs = NSSize(width: size.height, height: size.height)
        buttonPanel = Gauge.makePanel(bs)
        buttonPanel.ignoresMouseEvents = false
        buttonPanel.backgroundColor = .clear

        let root = NSView(frame: NSRect(origin: .zero, size: size))
        root.wantsLayer = true
        root.layer?.cornerRadius = Style.cornerRadius
        root.layer?.masksToBounds = true
        frost.material = .hudWindow
        frost.blendingMode = .behindWindow
        frost.state = .active
        for v in [frost, used, label, detail] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false; v.wantsLayer = true; root.addSubview(v)
        }
        label.font = Style.bannerFont
        label.textColor = .labelColor
        detail.font = NSFont.monospacedDigitSystemFont(ofSize: 9, weight: .regular)
        detail.textColor = .secondaryLabelColor
        usedWidth = used.widthAnchor.constraint(equalToConstant: 0)
        NSLayoutConstraint.activate([
            frost.leadingAnchor.constraint(equalTo: root.leadingAnchor), frost.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            frost.topAnchor.constraint(equalTo: root.topAnchor), frost.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            used.trailingAnchor.constraint(equalTo: root.trailingAnchor), used.topAnchor.constraint(equalTo: root.topAnchor),
            used.bottomAnchor.constraint(equalTo: root.bottomAnchor), usedWidth,
            label.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: Style.bannerPadding * 0.75),
            label.centerYAnchor.constraint(equalTo: root.centerYAnchor),
            detail.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -size.height),
            detail.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -2),   // below the main text's line, so it never covers it
        ])
        panel.contentView = root

        button.isBordered = false
        button.imagePosition = .imageOnly
        button.contentTintColor = .labelColor
        button.target = self
        button.action = #selector(clicked)
        button.frame = NSRect(origin: .zero, size: bs)
        button.wantsLayer = true
        buttonPanel.contentView = button
    }

    private static func makePanel(_ size: NSSize) -> NSPanel {
        let p = NSPanel(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel],
                        backing: .buffered, defer: true)
        p.level = .statusBar
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = true
        p.hidesOnDeactivate = false
        p.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        return p
    }

    @objc private func clicked() { onClick?() }

    private var reduceMotion: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
    /// A duration, shortened under Reduce Motion.
    private func t(_ seconds: Double) -> Double { reduceMotion ? seconds * Tokens.motionReduceMotionFactor : seconds }

    /// Shows (or updates) the gauge: `used` (0…1) is the colored share from the right, in `color`; `note`, if any, is a
    /// very small quiet text beside the button. A gauge that was hidden or fading out fades in.
    public func show(_ text: String, used fraction: Double, color: NSColor, button b: Banner.Button? = nil,
                     note: String? = nil, on screen: NSScreen? = nil) {
        let appearing = !isShown || fadingOut
        if let f = (screen ?? NSScreen.main)?.visibleFrame {
            let origin = NSPoint(x: f.midX - size.width / 2, y: f.maxY - size.height - Style.edgeGap)
            panel.setFrameOrigin(origin)
            buttonPanel.setFrameOrigin(NSPoint(x: origin.x + size.width - size.height, y: origin.y))
        }
        let fresh = !isShown   // nothing on screen yet: set the contents without animating them
        setText(label, text, animated: !fresh)
        setText(detail, note ?? "", animated: !fresh)
        setFill(fraction, color: color, animated: !fresh, duration: Tokens.motionGlide)
        onClick = b?.action
        if let b, b.symbol != symbol {
            if !fresh && buttonShown { crossfade(button) }
            button.image = NSImage(systemSymbolName: b.symbol, accessibilityDescription: b.name)
            button.setAccessibilityLabel(b.name)
            symbol = b.symbol
        }
        if fresh { panel.alphaValue = 0; panel.orderFrontRegardless(); isShown = true }
        if appearing {
            generation += 1; fadingOut = false
            let withButton = buttonShown && b != nil   // a button that was fading out with the pill comes back with it
            animate(t(Tokens.motionFadeIn)) {
                self.panel.animator().alphaValue = 1
                if withButton { self.buttonPanel.animator().alphaValue = 1 }
            }
        }
        if b != nil && !buttonShown {
            buttonShown = true
            buttonPanel.alphaValue = 0; buttonPanel.orderFrontRegardless()
            animate(t(Tokens.motionFadeIn)) { self.buttonPanel.animator().alphaValue = 1 }
        } else if b == nil && buttonShown {
            buttonShown = false
            let g = generation
            // a button leaving on its own goes as quickly as one arriving
            animate(t(Tokens.motionFadeIn), { self.buttonPanel.animator().alphaValue = 0 }) { [weak self] in
                guard let self, self.generation == g, !self.buttonShown else { return }
                self.buttonPanel.orderOut(nil)
            }
        }
    }

    /// Fades the gauge and its button out (Tokens.motionFadeOut); `animated: false` takes them away at once.
    public func hide(animated: Bool = true) {
        guard isShown else { return }
        if !animated { generation += 1; finishHide(); return }
        guard !fadingOut else { return }
        generation += 1; let g = generation; fadingOut = true
        animate(t(Tokens.motionFadeOut), {
            self.panel.animator().alphaValue = 0; self.buttonPanel.animator().alphaValue = 0
        }) { [weak self] in
            guard let self, self.generation == g else { return }
            self.finishHide()
        }
    }

    /// A reward for doing the right thing: the fill grows into `color` (Tokens.motionReward), then the gauge fades out over `seconds`.
    public func fadeOut(_ color: NSColor, over seconds: Double = 1) {
        guard isShown else { return }
        generation += 1; let g = generation; fadingOut = true
        setFill(1, color: color, animated: true, duration: Tokens.motionReward)
        DispatchQueue.main.asyncAfter(deadline: .now() + t(Tokens.motionReward)) { [weak self] in
            guard let self, self.generation == g else { return }
            self.animate(self.t(seconds), {
                self.panel.animator().alphaValue = 0; self.buttonPanel.animator().alphaValue = 0
            }) { [weak self] in
                guard let self, self.generation == g else { return }
                self.finishHide()
            }
        }
    }

    /// Tells VoiceOver (and other assistive tools) what changed.
    public func announce(_ text: String) {
        NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested,
                             userInfo: [.announcement: text, .priority: NSAccessibilityPriorityLevel.medium.rawValue])
    }

    // MARK: animation

    private func finishHide() {
        panel.orderOut(nil); buttonPanel.orderOut(nil)
        panel.alphaValue = 1; buttonPanel.alphaValue = 1
        isShown = false; fadingOut = false; buttonShown = false
    }

    private func animate(_ seconds: Double, _ changes: @escaping () -> Void, done: (() -> Void)? = nil) {
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = seconds
            ctx.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            changes()
        }, completionHandler: done)
    }

    private func setFill(_ fraction: Double, color: NSColor, animated: Bool, duration: Double) {
        let w = size.width * CGFloat(min(max(fraction, 0), 1))
        if animated && !reduceMotion && abs(w - usedWidth.constant) > 0.5 {
            animate(duration) { self.usedWidth.animator().constant = w }
        } else {
            usedWidth.constant = w
        }
        used.set(color, animated: animated, duration: t(duration))
    }

    private func setText(_ field: NSTextField, _ s: String, animated: Bool) {
        guard field.stringValue != s else { return }
        if animated { crossfade(field) }
        field.stringValue = s
    }

    private func crossfade(_ view: NSView) {
        let c = CATransition(); c.type = .fade; c.duration = t(Tokens.motionCrossfade)
        view.layer?.add(c, forKey: "crossfade")
    }
}

/// A plain fill whose color is resolved again whenever the appearance changes (dark mode, Increase Contrast), and
/// crossfades to a new color when asked.
private final class FillView: NSView {
    private var color: NSColor = .clear
    private var animateNext = false
    private var duration = Tokens.motionGlide
    func set(_ c: NSColor, animated: Bool, duration d: Double) {
        color = c; animateNext = animated; duration = d; needsDisplay = true
    }
    override var wantsUpdateLayer: Bool { true }
    override func updateLayer() {
        guard let layer else { return }
        var cg = NSColor.clear.cgColor
        effectiveAppearance.performAsCurrentDrawingAppearance { cg = color.cgColor }
        if animateNext, let old = layer.presentation()?.backgroundColor ?? layer.backgroundColor, old != cg {
            let a = CABasicAnimation(keyPath: "backgroundColor")
            a.fromValue = old; a.toValue = cg; a.duration = duration
            a.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            layer.add(a, forKey: "fill")
        }
        animateNext = false
        layer.backgroundColor = cg
    }
    override func viewDidChangeEffectiveAppearance() { needsDisplay = true }
}
