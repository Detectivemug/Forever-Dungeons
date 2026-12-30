import SpriteKit
import UIKit

/// Shows the world and passes touches to it. The rules of the game live in Core.
final class GameScene: SKScene {
    var keyboard = Controls()
    var keyboardReset = false
    var keyboardMode = false
    var keyboardSelect = false
    var keyboardFight = false
    var keyboardPick: (player: Bool, opponent: Bool) = (false, false)
    var keyboardStep = 0            // left or right on the map screen

    private var world = World(showcase: true)
    private var match: Match?       // nil while practicing or choosing
    private var choosing = true
    private var practice = PracticeMode.stands      // kept while choosing fighters
    private let select = SelectScreen()
    private let maps = MapScreen()
    private var choosingMap = true      // the first step of choosing
    private var shownArena: Arena?
    private let art = SKSpriteNode(color: .clear, size: .zero)
    private let stageNode = SKNode()
    private let fighters = DisplayListNode()
    private let touchControls = TouchControls()
    private let hud = HUDNode()
    private var lastTime: TimeInterval?
    private let softTap = UIImpactFeedbackGenerator(style: .soft)
    private let heavyTap = UIImpactFeedbackGenerator(style: .heavy)
    private let lightTap = UIImpactFeedbackGenerator(style: .light)

    override init(size: CGSize) {
        super.init(size: size)
        scaleMode = .resizeFill
        backgroundColor = UIColor(hex: 0x0B1416)

        // The art is taller than the arena so older, squarer iPhones have no black bars.
        art.size = CGSize(width: World.width, height: 500)
        art.position = CGPoint(x: World.width / 2, y: World.floor - 195)
        stageNode.addChild(art)
        stageNode.addChild(fighters)
        addChild(stageNode)
        addChild(hud)
        addChild(touchControls)
        addChild(select)
        addChild(maps)
        show(choosing: true)
    }
    required init?(coder: NSCoder) { fatalError("Not used") }

    /// Fits the arena to the screen's width so both walls are always visible.
    func layout(insets: UIEdgeInsets) {
        guard size.width > 0 else { return }
        let scale = size.width / World.width
        stageNode.setScale(scale)
        stageNode.position = CGPoint(x: 0, y: size.height / 2 - (World.floor - 195) * scale)
        touchControls.layout(size: size, insets: insets)
        hud.layout(size: size, insets: insets)
        select.layout(size: size, insets: insets)
        maps.layout(size: size, insets: insets)
    }

    /// Switches between the selection screen and the fight. The arena stays, so the chosen fighters are shown standing in it.
    private func show(choosing: Bool) {
        self.choosing = choosing
        if !choosing { choosingMap = false }
        if shownArena != maps.choice {
            shownArena = maps.choice
            art.texture = SKTexture(imageNamed: "Arena" + maps.choice.picture)
        }
        maps.isHidden = !choosingMap
        fighters.isHidden = choosingMap
        select.isHidden = !choosing || choosingMap
        hud.isHidden = choosing
        touchControls.isHidden = choosing
        touchControls.letGo()
        if !choosing, let level = select.kind.level {
            let m = Match(player: select.player, opponent: select.opponent, level: level, seed: .random(in: 1 ... .max), arena: maps.choice)
            match = m
            hud.show(names: select.player, select.opponent, opponentColor: m.opponentColor)
            hud.show(match: m)
            touchControls.show(mode: nil, of: select.opponent)
            return
        }
        match = nil
        hud.showPractice()
        world = World(player: select.player, opponent: select.opponent, mode: choosing ? .stands : practice, showcase: choosing, arena: maps.choice)
        hud.show(names: select.player, select.opponent, opponentColor: world.opponentColor)
        touchControls.show(mode: practice, of: select.opponent)
    }

    override func didMove(to view: SKView) { layout(insets: view.window?.safeAreaInsets ?? .zero) }

    override func update(_ currentTime: TimeInterval) {
        let dt = currentTime - (lastTime ?? currentTime)
        lastTime = currentTime
        if choosingMap {
            if keyboardStep != 0 { maps.choose(maps.choice.next(keyboardStep)); show(choosing: true) }
            if keyboardReset { maps.chooseRandom(); show(choosing: true) }
            if keyboardFight { choosingMap = false; show(choosing: true) }
            return clearKeys()
        }
        if choosing {
            if keyboardSelect { choosingMap = true; clearKeys(); return show(choosing: true) }
            if keyboardPick.player || keyboardPick.opponent {
                func other(_ f: Fighter) -> Fighter { Fighter(rawValue: (f.rawValue + 1) % Fighter.allCases.count)! }
                select.choose(player: keyboardPick.player ? other(select.player) : select.player,
                              opponent: keyboardPick.opponent ? other(select.opponent) : select.opponent)
                show(choosing: true)
            }
            if keyboardMode { select.choose(GameMode(rawValue: (select.kind.rawValue + 1) % GameMode.allCases.count)!) }
            let start = keyboardFight
            clearKeys()
            if start { return show(choosing: false) }
            world.advance(dt, Controls(), pace: World.pace)
            fighters.show(world.layers())
            return
        }
        if touchControls.takeSelectTap() || keyboardSelect { clearKeys(); return show(choosing: true) }

        var controls = touchControls.controls
        if keyboard.stick != .zero { controls.stick = keyboard.stick }
        controls.jump = controls.jump || keyboard.jump
        controls.dash = controls.dash || keyboard.dash
        controls.punch = controls.punch || keyboard.punch
        controls.kick = controls.kick || keyboard.kick
        controls.block = controls.block || keyboard.block
        controls.special = controls.special || keyboard.special
        controls.grab = controls.grab || keyboard.grab

        if match != nil { return play(controls, dt) }
        if touchControls.takeReset() || keyboardReset { world.restart() }
        if touchControls.takeModeTap() || keyboardMode {
            world.nextMode()
            practice = world.dummy.mode
            touchControls.show(mode: practice, of: world.dummy.who)
        }
        clearKeys()
        world.advance(dt, controls, pace: World.pace)
        fighters.show(world.layers())
        hud.show(player: world.player.health / FighterBody.fullHealth,
                 playerTrailing: world.playerTrailingHealth / FighterBody.fullHealth,
                 health: world.dummy.health / TrainingDummy.fullHealth,
                 trailing: world.trailingHealth / TrainingDummy.fullHealth, combo: world.shownCombo)
        if let hit = world.hitEvent { (hit.data.freeze > 0.07 ? heavyTap : lightTap).impactOccurred() }
        if world.hurtEvent != nil || world.armorEvent != nil || world.breakoutEvent || world.poundEvent || world.dodgeEvent != nil || world.escapeEvent { heavyTap.impactOccurred() }
        if world.blockEvent != nil || world.guardEvent != nil { lightTap.impactOccurred() }
        touchControls.show(direction: world.stickDirection)
        if world.events.dashed || world.events.rolled { lightTap.impactOccurred() }
        if world.events.landed { softTap.impactOccurred(intensity: 0.6) }
    }

    /// One frame of a real match.
    private func play(_ controls: Controls, _ dt: Double) {
        let again = touchControls.takeReset() || keyboardReset || (keyboardFight && match?.phase == .matchOver)
        clearKeys()
        if again { return show(choosing: false) }
        match?.advance(dt, controls, pace: World.pace)
        guard let m = match else { return }
        fighters.show(m.layers())
        hud.show(match: m)
        touchControls.show(direction: m.stickDirection)
        if m.hits.contains(where: { $0.side == 1 || $0.kind.data.freeze > 0.07 }) || m.breakouts + m.escapes + m.dodges > 0 || m.pounded {
            heavyTap.impactOccurred()
        } else if !m.hits.isEmpty || !m.blocks.isEmpty { lightTap.impactOccurred() }
    }

    private func clearKeys() {
        keyboardReset = false
        keyboardMode = false
        keyboardSelect = false
        keyboardFight = false
        keyboardPick = (false, false)
        keyboardStep = 0
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        if choosing {
            guard let t = touches.first else { return }
            if choosingMap {
                switch maps.tapped(at: t.location(in: self)) {
                case .nothing: break
                case .changed: lightTap.impactOccurred(); show(choosing: true)
                case .next: lightTap.impactOccurred(); choosingMap = false; show(choosing: true)
                }
                return
            }
            switch select.tapped(at: t.location(in: self)) {
            case .nothing: break
            case .changed: lightTap.impactOccurred(); show(choosing: true)
            case .maps: lightTap.impactOccurred(); choosingMap = true; show(choosing: true)
            case .fight: heavyTap.impactOccurred(); show(choosing: false)
            }
            return
        }
        if let t = touches.first, hud.rematchTapped(at: t.location(in: self)) { heavyTap.impactOccurred(); return show(choosing: false) }
        for t in touches { touchControls.began(t, at: t.location(in: self)) }
    }
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches { touchControls.moved(t, at: t.location(in: self)) }
    }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches { touchControls.ended(t) }
    }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches { touchControls.ended(t) }
    }
}
