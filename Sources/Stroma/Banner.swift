// A banner pinned to the top center of a screen: above every window and on every Space, but it never becomes the active
// window, so it never takes the keyboard from whatever the person is doing. Without a button it lets clicks through;
// with one (`Banner.Button`) it takes clicks on itself, and a click on the button acts without bringing the helper
// forward. Needs a running NSApplication (Helper.run()).
import AppKit

public final class Banner {
    private let panel: NSPanel
    private let label = NSTextField(labelWithString: "")
    private let fill = NSView()
    private let button = FirstClickButton()
    private var onClick: (() -> Void)?
    public private(set) var isShown = false

    /// A button at the end of the banner: an SF Symbol, its spoken name, and what a click does.
    public struct Button {
        public let symbol: String, name: String, action: () -> Void
        public init(symbol: String, name: String, action: @escaping () -> Void) {
            self.symbol = symbol; self.name = name; self.action = action
        }
    }

    public init(tone: Tone = .alert) {
        _ = NSApplication.shared   // windows need the app object to exist first (stored defaults run before this)
        // An accessory app before any panel exists: only then can its panels join other apps' full-screen spaces.
        if NSApplication.shared.activationPolicy() != .accessory { NSApplication.shared.setActivationPolicy(.accessory) }
        panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 300, height: Style.bannerHeight),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        self.tone = tone
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        fill.wantsLayer = true
        fill.layer?.cornerRadius = Style.cornerRadius
        label.font = Style.bannerFont
        label.alignment = .center
        button.isBordered = false
        button.imagePosition = .imageOnly
        button.target = self
        button.action = #selector(clicked)
        button.isHidden = true
        let row = NSStackView(views: [label, button])
        row.orientation = .horizontal
        row.spacing = Style.bannerPadding / 2
        row.translatesAutoresizingMaskIntoConstraints = false
        fill.addSubview(row)
        NSLayoutConstraint.activate([row.centerXAnchor.constraint(equalTo: fill.centerXAnchor),
                                     row.centerYAnchor.constraint(equalTo: fill.centerYAnchor)])
        panel.contentView = fill
        paint()
    }

    public var tone: Tone { didSet { paint() } }
    private func paint() {
        fill.layer?.backgroundColor = tone.fill.cgColor; label.textColor = tone.ink; button.contentTintColor = tone.ink
    }
    @objc private func clicked() { onClick?() }

    /// Shows (or updates) the banner on `screen`, or on the main screen, with an optional button.
    public func show(_ text: String, on screen: NSScreen? = nil, button b: Button? = nil) {
        label.stringValue = text
        onClick = b?.action
        button.isHidden = b == nil
        if let b { button.image = NSImage(systemSymbolName: b.symbol, accessibilityDescription: b.name) }
        panel.ignoresMouseEvents = b == nil
        let w = label.intrinsicContentSize.width + 2 * Style.bannerPadding
            + (b == nil ? 0 : button.intrinsicContentSize.width + Style.bannerPadding / 2)
        if let f = (screen ?? NSScreen.main)?.visibleFrame {
            panel.setFrame(NSRect(x: f.midX - w / 2, y: f.maxY - Style.bannerHeight - Style.edgeGap,
                                  width: w, height: Style.bannerHeight), display: true)
        }
        if !isShown { panel.orderFrontRegardless(); isShown = true }
    }

    public func hide() {
        if isShown { panel.orderOut(nil); isShown = false }
    }
}

/// A button in a window that is never active still acts on the first click.
final class FirstClickButton: NSButton {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

public extension NSScreen {
    /// The screen showing a given display (for example the built-in one), if it is on.
    static func showing(_ display: CGDirectDisplayID) -> NSScreen? {
        screens.first { ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value == display }
    }
}
