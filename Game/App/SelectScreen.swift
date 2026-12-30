import SpriteKit
import UIKit

/// Shown over the arena before a fight: pick your fighter on the left and an opponent on the right.
final class SelectScreen: SKNode {
    /// One side: a button for each fighter, and what the chosen one is good at.
    @MainActor private final class Panel {
        static let size = CGSize(width: 236, height: 270)
        let node = SKNode()
        private(set) var choice: Fighter
        private var tiles: [(fighter: Fighter, shape: SKShapeNode, label: SKLabelNode, reach: CGFloat)] = []
        private var statNames: [SKLabelNode] = []
        private var pips: [[SKShapeNode]] = []
        private var moves: [(input: SKLabelNode, name: SKLabelNode)] = []

        init(title: String, choice: Fighter) {
            self.choice = choice
            let heading = Self.text(title, 17, at: CGPoint(x: 0, y: -10))
            heading.outline(title, size: 17)
            node.addChild(heading)
            // Three to a row
            let width = (Self.size.width - 12) / 3
            for (i, f) in Fighter.allCases.enumerated() {
                let size = CGSize(width: width, height: 29)
                let shape = SKShapeNode(rectOf: size, cornerRadius: 8)
                shape.position = CGPoint(x: (width + 6) * CGFloat(i % 3) + width / 2, y: -40 - CGFloat(i / 3) * 35)
                let label = Self.text(f.name, 12, at: .zero, .center)
                shape.addChild(label)
                node.addChild(shape)
                tiles.append((f, shape, label, size.width / 2 + 3))
            }
            let box = SKShapeNode(rectOf: CGSize(width: Self.size.width, height: 140), cornerRadius: 10)
            box.position = CGPoint(x: Self.size.width / 2, y: -200)
            box.fillColor = UIColor(hex: 0x0B0F14, alpha: 0.75)
            box.strokeColor = .clear
            node.addChild(box)
            for i in 0..<3 {
                let y = -146 - CGFloat(i) * 19
                let name = Self.text("", 13, at: CGPoint(x: 12, y: y))
                node.addChild(name)
                statNames.append(name)
                pips.append((0..<5).map { p in
                    let pip = SKShapeNode(rectOf: CGSize(width: 22, height: 8), cornerRadius: 2)
                    pip.position = CGPoint(x: 92 + CGFloat(p) * 27, y: y)
                    pip.strokeColor = .clear
                    node.addChild(pip)
                    return pip
                })
                let low = -213 - CGFloat(i) * 19
                let input = Self.text("", 13, at: CGPoint(x: 12, y: low)), move = Self.text("", 13, at: CGPoint(x: 81, y: low))
                input.alpha = 0.7
                node.addChild(input)
                node.addChild(move)
                moves.append((input, move))
            }
        }

        private static func text(_ s: String, _ size: CGFloat, at p: CGPoint, _ side: SKLabelHorizontalAlignmentMode = .left) -> SKLabelNode {
            let label = SKLabelNode(text: s)
            label.fontName = "AvenirNext-Bold"
            label.fontSize = size
            label.horizontalAlignmentMode = side
            label.verticalAlignmentMode = .center
            label.position = p
            return label
        }

        func show(_ f: Fighter, color: UInt32) {
            choice = f
            for t in tiles {
                let on = t.fighter == f
                t.shape.fillColor = on ? UIColor(hex: color) : UIColor(hex: 0x0B0F14, alpha: 0.75)
                t.shape.strokeColor = UIColor(hex: on ? color : 0xFFFFFF, alpha: on ? 1 : 0.5)
                t.shape.lineWidth = 2
                t.label.fontColor = UIColor(hex: on ? 0x0B0F14 : 0xFFFFFF)
            }
            for (i, s) in f.stats.enumerated() {
                statNames[i].text = s.name
                for (p, pip) in pips[i].enumerated() { pip.fillColor = p < s.value ? UIColor(hex: color) : UIColor(hex: 0xFFFFFF, alpha: 0.2) }
            }
            for (i, m) in f.specials.enumerated() { moves[i].input.text = m.input; moves[i].name.text = m.name }
        }

        /// The fighter whose button is at this point, if any.
        func fighter(at p: CGPoint) -> Fighter? {
            tiles.first { abs(p.x - node.position.x - $0.shape.position.x) < $0.reach && abs(p.y - node.position.y - $0.shape.position.y) < 17.5 }?.fighter
        }
    }

    private let title = SKLabelNode(text: "")
    private let mine = Panel(title: "You", choice: .hush)
    private let theirs = Panel(title: "Opponent", choice: .fume)
    private let fight = SKShapeNode(rectOf: CGSize(width: 150, height: 54), cornerRadius: 27)

    private let maps = SKShapeNode(rectOf: CGSize(width: 76, height: 32), cornerRadius: 16)

    private(set) var kind = GameMode.normal
    private var kinds: [(kind: GameMode, shape: SKShapeNode, label: SKLabelNode)] = []

    var player: Fighter { mine.choice }
    var opponent: Fighter { theirs.choice }

    override init() {
        super.init()
        title.outline("Choose your fighters", size: 24)
        title.horizontalAlignmentMode = .center
        fight.fillColor = UIColor(hex: 0xFFD84A)
        fight.strokeColor = UIColor(hex: 0x0B0F14)
        fight.lineWidth = 3
        let label = SKLabelNode(text: "Fight")
        label.fontName = "AvenirNext-Heavy"
        label.fontSize = 22
        label.fontColor = UIColor(hex: 0x0B0F14)
        label.horizontalAlignmentMode = .center
        label.verticalAlignmentMode = .center
        fight.addChild(label)
        maps.fillColor = UIColor(hex: 0x0B0F14, alpha: 0.75)
        maps.strokeColor = UIColor(hex: 0xFFFFFF, alpha: 0.6)
        maps.lineWidth = 2
        let back = SKLabelNode(text: "Maps")
        back.fontName = "AvenirNext-Bold"
        back.fontSize = 14
        back.verticalAlignmentMode = .center
        maps.addChild(back)
        [title, mine.node, theirs.node, fight, maps].forEach(addChild)
        for k in GameMode.allCases {
            let shape = SKShapeNode(rectOf: CGSize(width: 78, height: 36), cornerRadius: 18)
            shape.lineWidth = 2
            let label = SKLabelNode(text: k.name)
            label.fontName = "AvenirNext-Bold"
            label.fontSize = 14
            label.verticalAlignmentMode = .center
            shape.addChild(label)
            addChild(shape)
            kinds.append((k, shape, label))
        }
        choose(.normal)
        choose(player: .hush, opponent: .fume)
    }
    required init?(coder: NSCoder) { fatalError("Not used") }

    func layout(size: CGSize, insets: UIEdgeInsets) {
        let left = max(insets.left, 16), right = size.width - max(insets.right, 16)
        let top = size.height - max(insets.top, 8)
        title.position = CGPoint(x: size.width / 2, y: top - 28)
        maps.position = CGPoint(x: left + 118, y: top - 56)
        mine.node.position = CGPoint(x: left, y: top - 46)
        theirs.node.position = CGPoint(x: right - Panel.size.width, y: top - 46)
        // One row, or two by two when an older iPhone has no room between the panels
        let roomy = right - left - Panel.size.width * 2 > 350
        for (i, k) in kinds.enumerated() {
            k.shape.position = roomy ? CGPoint(x: size.width / 2 + (CGFloat(i) - 1.5) * 84, y: top - 64)
                : CGPoint(x: size.width / 2 + (CGFloat(i % 2) - 0.5) * 84, y: top - 64 - CGFloat(i / 2) * 42)
        }
        fight.position = CGPoint(x: size.width / 2, y: max(insets.bottom, 8) + 38)
    }

    func choose(player: Fighter, opponent: Fighter) {
        mine.show(player, color: player.color)
        theirs.show(opponent, color: player == opponent ? opponent.alternateColor : opponent.color)
    }

    func choose(_ kind: GameMode) {
        self.kind = kind
        for k in kinds {
            let on = k.kind == kind
            k.shape.fillColor = on ? UIColor(hex: 0xFFD84A) : UIColor(hex: 0x0B0F14, alpha: 0.75)
            k.shape.strokeColor = UIColor(hex: on ? 0xFFD84A : 0xFFFFFF, alpha: on ? 1 : 0.5)
            k.label.fontColor = UIColor(hex: on ? 0x0B0F14 : 0xFFFFFF)
        }
    }

    enum Tap { case nothing, changed, fight, maps }

    func tapped(at p: CGPoint) -> Tap {
        if abs(p.x - maps.position.x) < 44 && abs(p.y - maps.position.y) < 18 { return .maps }
        if abs(p.x - fight.position.x) < 82 && abs(p.y - fight.position.y) < 34 { return .fight }
        if let k = kinds.first(where: { abs(p.x - $0.shape.position.x) < 42 && abs(p.y - $0.shape.position.y) < 21 }) { choose(k.kind); return .changed }
        if let f = mine.fighter(at: p) { choose(player: f, opponent: opponent); return .changed }
        if let f = theirs.fighter(at: p) { choose(player: player, opponent: f); return .changed }
        return .nothing
    }
}
