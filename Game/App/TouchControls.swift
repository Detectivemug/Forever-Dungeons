import SpriteKit
import UIKit

/// Left thumb: an eight-way joystick that appears wherever the thumb lands.
/// Right thumb: Punch, Kick, Block and Dash along the bottom, Special, Grab and Jump up the side. The thumb can slide from one to another.
final class TouchControls: SKNode {
    @MainActor private final class Button {
        let node: SKShapeNode
        let radius: CGFloat
        var touch: UITouch?
        init(_ title: String, radius: CGFloat, color: UInt32) {
            self.radius = radius
            node = SKShapeNode(circleOfRadius: radius)
            node.fillColor = UIColor(hex: 0x0B0F14, alpha: 0.7)
            node.strokeColor = UIColor(hex: color)
            node.lineWidth = 3
            let label = SKLabelNode(text: title)
            label.fontName = "AvenirNext-Bold"
            label.fontSize = title.count > 6 ? 14 : 15
            label.verticalAlignmentMode = .center
            node.addChild(label)
        }
        var pressed: Bool { touch != nil }
        func refresh() {
            node.alpha = pressed ? 1 : 0.75
            node.setScale(pressed ? 0.92 : 1)
        }
    }

    private let stickRadius: CGFloat = 54
    private let base = SKShapeNode(circleOfRadius: 54)
    private let knob = SKShapeNode(circleOfRadius: 25)
    private let punch = Button("Punch", radius: 36, color: 0xFF5FA8)
    private let kick = Button("Kick", radius: 36, color: 0xFFB22E)
    private let dash = Button("Dash", radius: 30, color: 0x4FDCFF)
    private let block = Button("Block", radius: 32, color: 0xFFFFFF)
    private let special = Button("Special", radius: 32, color: 0xB07CFF)
    private let grab = Button("Grab", radius: 30, color: 0xFF7A45)
    private var buttons: [Button] { [punch, kick, block, dash, special, grab] }
    private let dots = (0..<8).map { _ in SKShapeNode(circleOfRadius: 4) }
    private var thumb = CGPoint.zero    // where the thumb really is; the knob snaps to a direction
    private let reset = SKShapeNode(rectOf: CGSize(width: 84, height: 34), cornerRadius: 17)
    private let resetLabel = SKLabelNode(text: "")
    private var resetTapped = false
    private let select = SKShapeNode(rectOf: CGSize(width: 84, height: 34), cornerRadius: 17)
    private var selectTapped = false
    private let mode = SKShapeNode(rectOf: CGSize(width: 156, height: 30), cornerRadius: 15)
    private let modeLabel = SKLabelNode(text: "")
    private var modeTapped = false
    private var stickTouch: UITouch?
    private var stickHome = CGPoint.zero
    private var screen = CGSize.zero

    override init() {
        super.init()
        base.fillColor = UIColor(hex: 0x0B0F14, alpha: 0.35)
        base.strokeColor = UIColor(hex: 0xFFFFFF, alpha: 0.55)
        base.lineWidth = 2.5
        knob.fillColor = UIColor(hex: 0xFFFFFF, alpha: 0.75)
        knob.strokeColor = .clear
        let selectLabel = SKLabelNode(text: "Fighters")
        for (pill, label) in [(reset, resetLabel), (select, selectLabel)] {
            pill.fillColor = UIColor(hex: 0x0B0F14, alpha: 0.6)
            pill.strokeColor = UIColor(hex: 0xFFFFFF, alpha: 0.6)
            pill.lineWidth = 2
            label.fontName = "AvenirNext-Bold"
            label.fontSize = 14
            label.verticalAlignmentMode = .center
            pill.addChild(label)
        }
        mode.fillColor = reset.fillColor
        mode.strokeColor = UIColor(hex: 0xB9EE2F, alpha: 0.8)
        mode.lineWidth = 2
        modeLabel.fontName = "AvenirNext-Bold"
        modeLabel.fontSize = 13
        modeLabel.verticalAlignmentMode = .center
        mode.addChild(modeLabel)
        ([base, knob, reset, select, mode] + buttons.map(\.node)).forEach(addChild)
        for (i, dot) in dots.enumerated() {
            let angle = CGFloat(i) * .pi / 4
            dot.position = CGPoint(x: cos(angle) * 44, y: sin(angle) * 44)
            dot.strokeColor = .clear
            base.addChild(dot)
        }
        show(direction: nil)
        buttons.forEach { $0.refresh() }
    }
    required init?(coder: NSCoder) { fatalError("Not used") }

    var controls: Controls {
        var c = Controls()
        if stickTouch != nil {
            c.stick = Vec2(Double((thumb.x - base.position.x) / stickRadius),
                           Double((thumb.y - base.position.y) / stickRadius))
        }
        c.dash = dash.pressed
        c.punch = punch.pressed
        c.kick = kick.pressed
        c.block = block.pressed
        c.special = special.pressed
        c.grab = grab.pressed
        return c
    }

    /// Snaps the knob to one of the eight directions and lights its dot.
    func show(direction: Int?) {
        let active = stickTouch == nil ? nil : direction
        for (i, dot) in dots.enumerated() { dot.fillColor = UIColor(hex: i == active ? 0xD5F25A : 0xFFFFFF, alpha: i == active ? 1 : 0.4) }
        knob.position = base.position
        if let active {
            let angle = CGFloat(active) * .pi / 4
            knob.position.x += cos(angle) * 40
            knob.position.y += sin(angle) * 40
        }
    }

    func layout(size: CGSize, insets: UIEdgeInsets) {
        screen = size
        let left = max(insets.left, 16), right = size.width - max(insets.right, 16)
        stickHome = CGPoint(x: left + 78, y: 68)
        punch.node.position = CGPoint(x: right - 40, y: 46)
        kick.node.position = CGPoint(x: right - 120, y: 46)
        block.node.position = CGPoint(x: right - 196, y: 42)
        dash.node.position = CGPoint(x: right - 266, y: 40)
        special.node.position = CGPoint(x: right - 34, y: 118)
        grab.node.position = CGPoint(x: right - 34, y: 184)
        reset.position = CGPoint(x: size.width / 2 + 46, y: size.height - max(insets.top, 8) - 16)
        select.position = CGPoint(x: size.width / 2 - 46, y: reset.position.y)
        mode.position = CGPoint(x: size.width / 2, y: reset.position.y - 38)
        if stickTouch == nil { base.position = stickHome; knob.position = stickHome }
    }

    /// True once after each tap on Reset, which puts both fighters back at the start.
    func takeReset() -> Bool {
        defer { resetTapped = false }
        return resetTapped
    }

    /// True once after each tap on Fighters, which goes back to the selection screen.
    func takeSelectTap() -> Bool {
        defer { selectTapped = false }
        return selectTapped
    }

    /// Forgets every finger, so nothing stays held when the screen changes.
    func letGo() {
        stickTouch = nil
        base.position = stickHome
        for b in buttons { b.touch = nil; b.refresh() }
    }

    /// True once after each tap on the button that changes what the opponent does.
    func takeModeTap() -> Bool {
        defer { modeTapped = false }
        return modeTapped
    }

    /// The practice partner's button. nil during a real match, which has no use for it.
    func show(mode setting: PracticeMode?, of who: Fighter) {
        mode.isHidden = setting == nil
        modeLabel.text = setting?.title(who) ?? ""
        resetLabel.text = setting == nil ? "Restart" : "Reset"
    }

    func began(_ touch: UITouch, at p: CGPoint) {
        if abs(p.x - reset.position.x) < 46 && abs(p.y - reset.position.y) < 20 { resetTapped = true; return }
        if abs(p.x - select.position.x) < 46 && abs(p.y - select.position.y) < 20 { selectTapped = true; return }
        if !mode.isHidden && abs(p.x - mode.position.x) < 82 && abs(p.y - mode.position.y) < 18 { modeTapped = true; return }
        if p.x < screen.width / 2 {
            guard stickTouch == nil else { return }
            stickTouch = touch
            base.position = p
            thumb = p
        } else {
            press(touch, at: p)
        }
    }

    func moved(_ touch: UITouch, at p: CGPoint) {
        guard touch === stickTouch else { return press(touch, at: p) }
        let dx = p.x - base.position.x, dy = p.y - base.position.y
        let distance = hypot(dx, dy)
        thumb = p
        if distance > stickRadius {
            // The base follows a thumb that drifts, so turning around stays instant.
            let extra = (distance - stickRadius) / distance
            base.position.x += dx * extra
            base.position.y += dy * extra
        }
    }

    func ended(_ touch: UITouch) {
        if touch === stickTouch {
            stickTouch = nil
            base.position = stickHome
            knob.position = stickHome
        }
        for b in buttons where b.touch === touch { b.touch = nil; b.refresh() }
    }

    private func press(_ touch: UITouch, at p: CGPoint) {
        func distance(_ b: Button) -> CGFloat { hypot(p.x - b.node.position.x, p.y - b.node.position.y) - b.radius }
        let nearest = buttons.min { distance($0) < distance($1) }
        for b in buttons {
            if b === nearest && distance(b) < 18 { if b.touch == nil { b.touch = touch } }
            else if b.touch === touch { b.touch = nil }
            b.refresh()
        }
    }
}
