import SpriteKit
import UIKit

/// Health bars, rounds won, the timer, combo counters and the words in the middle of the screen.
final class HUDNode: SKNode {
    @MainActor private final class Bar {
        let node = SKNode()
        private let back = SKSpriteNode(color: UIColor(hex: 0x0B0F14, alpha: 0.75), size: .zero)
        private let trail = SKSpriteNode(color: UIColor(hex: 0xFFFFFF), size: .zero)
        private let fill = SKSpriteNode(color: .clear, size: .zero)
        private let label = SKLabelNode(text: "")
        private let plate = SKSpriteNode(color: UIColor(hex: 0x0B0F14, alpha: 0.55), size: .zero)     // so the name reads over a pale sky
        private var width: CGFloat = 0
        private let pips = (0..<Match.winsNeeded).map { _ in SKShapeNode(circleOfRadius: 6) }
        private let grows: CGFloat      // 1 = empties toward the left edge, -1 = toward the right edge

        init(name: String, color: UInt32, grows: CGFloat) {
            self.grows = grows
            fill.color = UIColor(hex: color)
            for s in [plate, back, trail, fill] {
                s.anchorPoint = CGPoint(x: grows > 0 ? 0 : 1, y: 0.5)
                node.addChild(s)
            }
            label.text = name
            label.fontName = "AvenirNext-Bold"
            label.fontSize = 14
            label.horizontalAlignmentMode = grows > 0 ? .left : .right
            label.position = CGPoint(x: 0, y: -24)
            node.addChild(label)
            for p in pips {
                p.strokeColor = .white
                p.lineWidth = 1.5
                node.addChild(p)
            }
        }

        /// Rounds won, or nil in practice.
        func show(wins: Int?) {
            plate.size = CGSize(width: label.frame.width + (wins == nil ? 12 : 52), height: 20)
            plate.position = CGPoint(x: -6 * grows, y: -19)
            for (i, p) in pips.enumerated() {
                p.isHidden = wins == nil
                p.fillColor = i < (wins ?? 0) ? UIColor(hex: 0xFFD84A) : UIColor(hex: 0x0B0F14, alpha: 0.6)
                let out: CGFloat = label.frame.width + 16 + CGFloat(i) * 18
                p.position = CGPoint(x: grows * out, y: -19)
            }
        }

        func layout(x: CGFloat, y: CGFloat, width: CGFloat) {
            self.width = width
            node.position = CGPoint(x: x, y: y)
            back.size = CGSize(width: width + 6, height: 18)
            back.position.x = -3 * grows
            show(1, trailing: 1)
        }

        func rename(_ name: String, color: UInt32) {
            label.text = name
            fill.color = UIColor(hex: color)
        }

        func show(_ value: Double, trailing: Double) {
            fill.size = CGSize(width: width * value, height: 12)
            trail.size = CGSize(width: width * trailing, height: 12)
        }
    }

    private let mine = Bar(name: "", color: 0xFFFFFF, grows: 1)
    private let theirs = Bar(name: "", color: 0xFFFFFF, grows: -1)
    private let comboLabel = SKLabelNode(text: "")
    private let theirCombo = SKLabelNode(text: "")
    private let timer = SKLabelNode(text: "")
    private let message = SKLabelNode(text: "")
    private let rematch = SKShapeNode(rectOf: CGSize(width: 160, height: 52), cornerRadius: 26)
    private var screenWidth: CGFloat = 844
    private var shownMessage = ""

    override init() {
        super.init()
        comboLabel.horizontalAlignmentMode = .left
        theirCombo.horizontalAlignmentMode = .right
        timer.horizontalAlignmentMode = .center
        timer.verticalAlignmentMode = .center
        message.horizontalAlignmentMode = .center
        message.verticalAlignmentMode = .center
        rematch.fillColor = UIColor(hex: 0xFFD84A)
        rematch.strokeColor = UIColor(hex: 0x0B0F14)
        rematch.lineWidth = 3
        let again = SKLabelNode(text: "Rematch")
        again.fontName = "AvenirNext-Heavy"
        again.fontSize = 20
        again.fontColor = UIColor(hex: 0x0B0F14)
        again.verticalAlignmentMode = .center
        rematch.addChild(again)
        [mine.node, theirs.node, comboLabel, theirCombo, timer, message, rematch].forEach(addChild)
        showPractice()
    }
    required init?(coder: NSCoder) { fatalError("Not used") }

    func layout(size: CGSize, insets: UIEdgeInsets) {
        let left = max(insets.left, 16) + 6, right = size.width - max(insets.right, 16) - 6
        let width = size.width / 2 - 98 - left, y = size.height - max(insets.top, 8) - 14
        mine.layout(x: left, y: y, width: width)
        theirs.layout(x: right, y: y, width: right - size.width / 2 - 98)
        comboLabel.position = CGPoint(x: left, y: y - 70)
        theirCombo.position = CGPoint(x: right - 70, y: y - 70)
        screenWidth = size.width
        timer.position = CGPoint(x: size.width / 2, y: size.height - max(insets.top, 8) - 58)
        message.position = CGPoint(x: size.width / 2, y: size.height * 0.6)
        rematch.position = CGPoint(x: size.width / 2, y: size.height * 0.6 - 62)
    }

    func show(names player: Fighter, _ opponent: Fighter, opponentColor: UInt32) {
        mine.rename(player.name, color: player.color)
        theirs.rename(opponent.name, color: opponentColor)
    }

    func show(player: Double, playerTrailing: Double, health: Double, trailing: Double, combo: Int) {
        mine.show(player, trailing: max(player, playerTrailing))
        theirs.show(health, trailing: max(health, trailing))
        Self.show(combo, on: comboLabel)
    }

    private static func show(_ combo: Int, on label: SKLabelNode) {
        label.isHidden = combo == 0
        if combo > 0 { label.outline("\(combo) hits", size: 26) }
    }

    /// Everything only a real match has.
    func show(match m: Match) {
        show(player: m.bodies[0].health / FighterBody.fullHealth, playerTrailing: m.trailing[0] / FighterBody.fullHealth,
             health: m.bodies[1].health / FighterBody.fullHealth, trailing: m.trailing[1] / FighterBody.fullHealth, combo: m.shownCombo(0))
        Self.show(m.shownCombo(1), on: theirCombo)
        mine.show(wins: m.wins[0])
        theirs.show(wins: m.wins[1])
        timer.isHidden = false
        timer.outline(m.timerText, size: 30, color: m.secondsLeft <= 10 ? 0xFF5A4A : 0xFFFFFF)
        let text = m.message
        message.isHidden = text.isEmpty
        let good = m.banner == .youWin || m.banner == .youWinMatch
        let size = min(text.count > 14 ? 34 : 48, screenWidth / (CGFloat(max(1, text.count)) * 0.62))
        if shownMessage != text {
            shownMessage = text
            // Only when it changes, because the size is worked out each time
            message.outline(text, size: size, color: good ? 0xD5F25A : 0xFFFFFF)
        }
        rematch.isHidden = m.phase != .matchOver
    }

    func showPractice() {
        [theirCombo, timer, message, rematch].forEach { $0.isHidden = true }
        mine.show(wins: nil)
        theirs.show(wins: nil)
    }

    func rematchTapped(at p: CGPoint) -> Bool {
        !rematch.isHidden && abs(p.x - rematch.position.x) < 88 && abs(p.y - rematch.position.y) < 34
    }
}
