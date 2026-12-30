import SpriteKit
import UIKit

/// The first screen: pick where to fight. The chosen map fills the screen behind it.
final class MapScreen: SKNode {
    private let title = SKLabelNode(text: "")
    private let name = SKLabelNode(text: "")
    private let next = SKShapeNode(rectOf: CGSize(width: 150, height: 54), cornerRadius: 27)
    private let frames = (0...Arena.allCases.count).map { _ in SKSpriteNode(color: .white, size: .zero) }  // the last one is Random
    private var pictures: [SKSpriteNode] = []
    private let question = SKLabelNode(text: "")
    private(set) var choice = Arena.vatWorks

    override init() {
        super.init()
        title.outline("Choose your map", size: 24)
        next.fillColor = UIColor(hex: 0xFFD84A)
        next.strokeColor = UIColor(hex: 0x0B0F14)
        next.lineWidth = 3
        let label = SKLabelNode(text: "Next")
        label.fontName = "AvenirNext-Heavy"
        label.fontSize = 22
        label.fontColor = UIColor(hex: 0x0B0F14)
        label.horizontalAlignmentMode = .center
        label.verticalAlignmentMode = .center
        next.addChild(label)
        [title, name, next].forEach(addChild)
        for l in [title, name, question] {
            l.horizontalAlignmentMode = .center
            l.verticalAlignmentMode = .center
        }
        pictures = Arena.allCases.map { SKSpriteNode(imageNamed: "Thumb" + $0.picture) } + [SKSpriteNode(color: UIColor(hex: 0x0B0F14), size: .zero)]
        for (frame, picture) in zip(frames, pictures) {
            addChild(frame)
            picture.zPosition = 1
            frame.addChild(picture)
        }
        question.outline("Random", size: 14)
        question.zPosition = 2
        frames[frames.count - 1].addChild(question)
        choose(.vatWorks)
    }
    required init?(coder: NSCoder) { fatalError("Not used") }

    func layout(size: CGSize, insets: UIEdgeInsets) {
        let left = max(insets.left, 16), right = size.width - max(insets.right, 16)
        let top = size.height - max(insets.top, 8)
        title.position = CGPoint(x: size.width / 2, y: top - 28)
        name.position = CGPoint(x: size.width / 2, y: top - 66)
        next.position = CGPoint(x: size.width / 2, y: max(insets.bottom, 8) + 38)
        let gap: CGFloat = 8, count = CGFloat(frames.count)
        let width = min(100, (right - left - gap * (count - 1)) / count)
        for (i, frame) in frames.enumerated() {
            frame.size = CGSize(width: width, height: width / 2 + 3)
            pictures[i].size = CGSize(width: width - 6, height: width / 2 - 3)
            frame.position = CGPoint(x: size.width / 2 + (CGFloat(i) - (count - 1) / 2) * (width + gap), y: next.position.y + 66)
        }
    }

    func choose(_ arena: Arena) {
        choice = arena
        name.outline(arena.name, size: 32, color: 0xFFD84A)
        for (i, frame) in frames.enumerated() {
            let on = i == arena.rawValue
            frame.color = UIColor(hex: on ? 0xFFD84A : 0x0B0F14)
            frame.setScale(on ? 1.08 : 1)
        }
    }

    /// Always lands on a different map from the one already chosen.
    func chooseRandom() { choose(choice.next(.random(in: 1..<Arena.allCases.count))) }

    enum Tap { case nothing, changed, next }

    func tapped(at p: CGPoint) -> Tap {
        if abs(p.x - next.position.x) < 82 && abs(p.y - next.position.y) < 32 { return .next }
        guard let i = frames.firstIndex(where: { abs(p.x - $0.position.x) < $0.size.width / 2 + 4 && abs(p.y - $0.position.y) < 32 }) else { return .nothing }
        if let arena = Arena(rawValue: i) { choose(arena) } else { chooseRandom() }
        return .changed
    }
}

extension SKLabelNode {
    /// Text with a dark edge, so it reads over any map. Changing a label redraws it, so this skips it when nothing changed.
    func outline(_ text: String, size: CGFloat, color: UInt32 = 0xFFFFFF) {
        let new = NSAttributedString(string: text, attributes: [
            .font: UIFont(name: "AvenirNext-Heavy", size: size) ?? .boldSystemFont(ofSize: size),
            .foregroundColor: UIColor(hex: color),
            .strokeColor: UIColor(hex: 0x0B0F14), .strokeWidth: size < 20 ? -5 : -4,
        ])
        if attributedText != new { attributedText = new }
    }
}
