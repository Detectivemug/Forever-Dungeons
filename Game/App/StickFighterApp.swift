import SpriteKit
import SwiftUI

@main
struct StickFighterApp: App {
    var body: some Scene {
        WindowGroup {
            GameView()
                .ignoresSafeArea()
                .statusBarHidden()
                .persistentSystemOverlays(.hidden)
                .defersSystemGestures(on: .all)
        }
    }
}

struct GameView: UIViewRepresentable {
    func makeUIView(context: Context) -> GameSKView {
        let view = GameSKView()
        view.isMultipleTouchEnabled = true
        view.ignoresSiblingOrder = false
        view.preferredFramesPerSecond = 120
        view.presentScene(GameScene(size: CGSize(width: 844, height: 390)))
        return view
    }
    func updateUIView(_ view: GameSKView, context: Context) {}
}

/// Also takes keyboard input, which makes testing in the Simulator much easier:
/// arrows or WASD to move, space to jump, shift to block,
/// J to punch, K to kick, L to dash, U for specials, I to grab, R to reset, T to change what the opponent does,
/// C to choose fighters, and again to choose the map. On the map screen: left or right, R for a random one,
/// return for the fighters. While choosing fighters: left or right for yours, up or down for the opponent,
/// T for easy, normal, hard or practice, return to fight. Return also starts a rematch.
final class GameSKView: SKView {
    private var held = Set<UIKeyboardHIDUsage>()
    override var canBecomeFirstResponder: Bool { true }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil { becomeFirstResponder() }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        (scene as? GameScene)?.layout(insets: window?.safeAreaInsets ?? .zero)
    }

    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        for case let key? in presses.map(\.key) {
            held.insert(key.keyCode)
            guard let game = scene as? GameScene else { continue }
            switch key.keyCode {
            case .keyboardT: game.keyboardMode = true
            case .keyboardR: game.keyboardReset = true
            case .keyboardC: game.keyboardSelect = true
            case .keyboardReturnOrEnter: game.keyboardFight = true
            case .keyboardLeftArrow, .keyboardRightArrow, .keyboardA, .keyboardD:
                game.keyboardPick.player = true
                game.keyboardStep = key.keyCode == .keyboardLeftArrow || key.keyCode == .keyboardA ? -1 : 1
            case .keyboardUpArrow, .keyboardDownArrow, .keyboardW, .keyboardS: game.keyboardPick.opponent = true
            default: break
            }
        }
        sendKeys()
    }
    override func pressesEnded(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        for case let key? in presses.map(\.key) { held.remove(key.keyCode) }
        sendKeys()
    }
    override func pressesCancelled(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        held.removeAll()
        sendKeys()
    }

    private func sendKeys() {
        func down(_ keys: UIKeyboardHIDUsage...) -> Double { keys.contains(where: held.contains) ? 1 : 0 }
        var c = Controls()
        c.stick.x = down(.keyboardRightArrow, .keyboardD) - down(.keyboardLeftArrow, .keyboardA)
        // Up on the stick only for specials, so W still jumps like the Jump button.
        c.stick.y = down(.keyboardUpArrow, .keyboardW) - down(.keyboardDownArrow, .keyboardS)
        c.jump = down(.keyboardSpacebar, .keyboardUpArrow, .keyboardW) > 0
        c.dash = down(.keyboardL) > 0
        c.punch = down(.keyboardJ) > 0
        c.kick = down(.keyboardK) > 0
        c.block = down(.keyboardLeftShift, .keyboardRightShift) > 0
        c.special = down(.keyboardU) > 0
        c.grab = down(.keyboardI) > 0
        (scene as? GameScene)?.keyboard = c
    }
}
