import SpriteKit
import UIKit

/// Draws Core's layers with SpriteKit, only touching the shapes that changed.
final class DisplayListNode: SKNode {
    private final class LayerNode: SKNode {
        private var shown: [Shape] = []
        private var nodes: [SKShapeNode] = []

        func show(_ layer: Layer) {
            position = CGPoint(x: layer.position.x, y: layer.position.y)
            xScale = layer.scale.x
            yScale = -layer.scale.y     // art is drawn with y pointing down
            alpha = layer.alpha
            isHidden = layer.alpha <= 0.01
            guard !isHidden else { return }

            while nodes.count < layer.shapes.count {
                let n = SKShapeNode()
                n.lineCap = .round
                n.lineJoin = .round
                nodes.append(n)
                addChild(n)
            }
            for (i, node) in nodes.enumerated() {
                guard i < layer.shapes.count else { node.isHidden = true; continue }
                let shape = layer.shapes[i]
                node.isHidden = false
                if i < shown.count, shown[i] == shape { continue }
                node.path = shape.path.cgPath
                node.fillColor = shape.fill.map { UIColor(hex: $0) } ?? .clear
                node.strokeColor = shape.stroke.map { UIColor(hex: $0) } ?? .clear
                node.lineWidth = shape.width
                node.alpha = shape.alpha
            }
            shown = layer.shapes
        }
    }

    private var layerNodes: [LayerNode] = []

    func show(_ layers: [Layer]) {
        while layerNodes.count < layers.count {
            let n = LayerNode()
            layerNodes.append(n)
            addChild(n)
        }
        for (node, layer) in zip(layerNodes, layers) { node.show(layer) }
    }
}

private extension Path {
    var cgPath: CGPath {
        let out = CGMutablePath()
        func p(_ v: Vec2) -> CGPoint { CGPoint(x: v.x, y: v.y) }
        for step in steps {
            switch step {
            case .move(let a): out.move(to: p(a))
            case .line(let a): out.addLine(to: p(a))
            case .quad(let c, let a): out.addQuadCurve(to: p(a), control: p(c))
            case .cubic(let c, let d, let a): out.addCurve(to: p(a), control1: p(c), control2: p(d))
            case .close: out.closeSubpath()
            }
        }
        return out
    }
}

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(red: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
                  blue: CGFloat(hex & 255) / 255, alpha: alpha)
    }
}
