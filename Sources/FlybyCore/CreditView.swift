import AppKit

/// The image's title and credit, small, in a bottom corner. It moves to the
/// other corner now and then (fading out and back in), so nothing sits in
/// one place on the screen for long. The clock, when it's on, sits in the
/// opposite corner and moves with it.
final class CreditView: NSView {
    private let title = NSTextField(labelWithString: "")
    private let credit = NSTextField(labelWithString: "")
    private let clock = NSTextField(labelWithString: "")
    private let clockFormat: DateFormatter = {
        let f = DateFormatter()
        f.timeStyle = .short
        f.dateStyle = .none
        return f
    }()
    var showsClock = false {
        didSet { clock.isHidden = !showsClock }
    }
    private(set) var onRight = false
    private var image: CatalogImage?

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        alphaValue = 0
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.8)
        shadow.shadowBlurRadius = 4
        shadow.shadowOffset = .zero
        let clockFont = NSFont.monospacedDigitSystemFont(ofSize: 30, weight: .light)
        for (label, font, alpha) in [(title, NSFont.systemFont(ofSize: 15, weight: .semibold), 0.85),
                                     (credit, NSFont.systemFont(ofSize: 11, weight: .regular), 0.6),
                                     (clock, clockFont, 0.8)] {
            label.font = font
            label.textColor = NSColor.white.withAlphaComponent(alpha)
            label.shadow = shadow
            addSubview(label)
        }
        clock.isHidden = true
    }

    required init?(coder: NSCoder) { fatalError() }

    private var shownAt: Double?
    private var pending: (image: CatalogImage, onRight: Bool, since: Double)?
    private let fadeOut = 1.2, fadeIn = 2.0

    /// Shows `image`'s credit, fading out of the old corner and into the other one.
    /// Fades run on the screensaver's own clock (`update(time:)`), not AppKit's
    /// animations, which a screensaver host doesn't reliably run.
    func show(_ image: CatalogImage, flip: Bool, at time: Double) {
        let side = flip ? !(pending?.onRight ?? onRight) : (pending?.onRight ?? onRight)
        pending = (image, side, self.image == nil ? time - fadeOut : time)
    }

    func flipSide(at time: Double) {
        guard let image = pending?.image ?? image else { return }
        show(image, flip: true, at: time)
    }

    func update(time: Double) {
        var alpha = shownAt.map { min(1, max(0, (time - $0) / fadeIn)) } ?? 0
        if let p = pending {
            let out = image == nil ? 0 : min(alpha, max(0, 1 - (time - p.since) / fadeOut))
            if out <= 0 {
                image = p.image
                onRight = p.onRight
                title.stringValue = p.image.title
                credit.stringValue = "Nancy Grace Roman Space Telescope · \(p.image.credit)"
                layoutLabels()
                pending = nil
                shownAt = time
                alpha = 0
            } else {
                alpha = out
            }
        }
        if showsClock {
            let now = clockFormat.string(from: Date())
            if now != clock.stringValue {
                clock.stringValue = now
                layoutLabels()
            }
        }
        if abs(alphaValue - alpha) > 0.001 { alphaValue = alpha }
    }

    override func layout() {
        super.layout()
        layoutLabels()
    }

    private func layoutLabels() {
        let margin: CGFloat = 28
        title.sizeToFit()
        credit.sizeToFit()
        let width = max(title.frame.width, credit.frame.width)
        let x = onRight ? bounds.width - margin - width : margin
        credit.frame.origin = NSPoint(x: onRight ? x + width - credit.frame.width : x, y: margin)
        title.frame.origin = NSPoint(x: onRight ? x + width - title.frame.width : x, y: margin + credit.frame.height)
        // The clock's baseline lines up with the credit's last line.
        clock.sizeToFit()
        clock.frame.origin = NSPoint(x: onRight ? margin : bounds.width - margin - clock.frame.width,
                                     y: margin - 4)
    }

    /// Draws the credit into a snapshot, as it appears on screen.
    func render(into ctx: CGContext, scale: CGFloat) {
        guard alphaValue > 0.01 else { return }
        for label in [title, credit] + (showsClock ? [clock] : []) {
            let text = NSAttributedString(string: label.stringValue, attributes: [
                .font: label.font!, .foregroundColor: label.textColor!.withAlphaComponent(label.textColor!.alphaComponent * alphaValue),
                .shadow: label.shadow!,
            ])
            NSGraphicsContext.saveGraphicsState()
            ctx.saveGState()
            ctx.scaleBy(x: scale, y: scale)
            NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
            text.draw(at: NSPoint(x: label.frame.minX + 2, y: label.frame.minY + 1))
            ctx.restoreGState()
            NSGraphicsContext.restoreGraphicsState()
        }
    }
}
