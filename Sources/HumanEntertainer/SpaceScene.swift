import SpriteKit

final class SpaceScene: GameScene {
    /// As cores de cada desenho. Os chefes têm todas.
    private static func kind(_ sprite: Sprite) -> Int {
        switch sprite {
        case .ship, .shot: 9
        case _ where BugHunt.bosses.contains(sprite): 8
        default: Sprite.allCases.firstIndex(of: sprite)! % 7
        }
    }

    private let textures = Dictionary(uniqueKeysWithValues: Sprite.allCases.map { s in (s, s.frames.map { Paint.pixels($0, SpaceScene.pixel, SpaceScene.kind(s)) }) })
    private let ink = Style.current.ink(.dark)
    private static let pixel: CGFloat = 16, floor: CGFloat = 40
    private static let groundColumns = 60

    private var game: BugHunt
    private let ship = Paint.sprite(Sprite.ship.frames[0], SpaceScene.pixel, 9)
    private let shipSize = CGSize(width: CGFloat(Sprite.ship.width) * SpaceScene.pixel, height: CGFloat(Sprite.ship.height) * SpaceScene.pixel)
    private var nodes: [Int: SKSpriteNode] = [:]
    private var ground: [SKSpriteNode] = []
    /// O centro da nave.
    private var target = CGPoint.zero

    init(aspect: CGFloat, game: BugHunt? = nil, target: CGPoint? = nil) {
        self.game = game ?? BugHunt(columns: Int(GameScene.height * aspect / Self.pixel))
        if let target {
            self.target = target
        } else {
            let ship = self.game.ship
            self.target = CGPoint(x: CGFloat(ship.x + ship.width / 2) * Self.pixel, y: Self.floor + CGFloat(ship.y + ship.height / 2) * Self.pixel)
        }
        super.init(aspect: aspect, name: "Bug Hunt")
        addGround()
        addChild(ship)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError() }

    override func remade() -> GameScene { SpaceScene(aspect: size.width / size.height, game: game, target: target) }
    override func encoded() -> Data? { try? JSONEncoder().encode(game) }

    override var inAction: Bool { game.started && !game.isOver }

    override var result: Int { game.score }
    override var state: String {
        "[Bug Hunt, nível \(game.level), vidas \(game.lives), pontos \(game.score), lasers \(game.lasers), inimigos \(game.enemies.count)]"
    }

    override func tick(_ dt: CGFloat) {
        guard inAction else { return }
        if let pointer { target = pointer }
        let d = arrows
        if d != .zero { target = CGPoint(x: target.x + d.dx * 700 * dt, y: target.y + d.dy * 700 * dt) }
        let half = CGSize(width: shipSize.width / 2, height: shipSize.height / 2)
        target.x = min(max(target.x, half.width), size.width * 0.7)
        target.y = min(max(target.y, Self.floor + half.height), Self.floor + CGFloat(BugHunt.rows) * Self.pixel - half.height)
        game.moveShip(x: Int(target.x / Self.pixel), y: Int((target.y - Self.floor) / Self.pixel))
        handle(game.step(dt))
        place()
    }

    override func action() {
        if game.isOver {
            // Quem estava a clicar para o laser não recomeça sem querer.
            guard canRestart() else { return }
            game = BugHunt(columns: game.columns)
        }
        if game.started {
            handle(game.fireLaser())
            return place()
        }
        game.start()
        log("jogo: começou. \(state)")
        refresh()
    }

    private func handle(_ events: [BugHunt.Event]) {
        guard !events.isEmpty else { return }
        Sound.play(events.compactMap {
            switch $0 { case .boom: .hit; case .laser: .laser; case .pickup: .good; case .hurt: .hurt; case .boss, .level: .level; case .hit, .over: nil }
        })
        for event in events {
            switch event {
            case .boom(let thing): explode(thing)
            case .hit(let x, let y): burst(point(x, y), count: 3)
            case .laser:
                let beam = SKSpriteNode(color: ink, size: CGSize(width: size.width, height: 5 * Self.pixel))
                beam.anchorPoint = .zero
                beam.position = point(game.ship.x + game.ship.width, game.ship.y + 1)
                addChild(beam)
                // Pisca, em vez de desaparecer aos poucos.
                beam.run(.sequence([.wait(forDuration: 0.1), .hide(), .wait(forDuration: 0.05), .unhide(), .wait(forDuration: 0.08), .removeFromParent()]))
            case .boss, .level, .hurt: log("jogo: \(event). \(state)")
            case .over, .pickup: break
            }
        }
        refresh()
    }

    override func refresh() {
        place()
        score.text = "\(game.score)"
        show(lives: game.lives)
        extra.text = t("Nível {} · Laser {}", game.level, game.lasers)
        if game.isOver {
            showEnd(t("Fim. {} pontos", game.score), hint: t("Clica para jogar outra vez"))
        } else {
            message.text = game.started ? nil : Minigame.space.title
            hint.text = game.started ? nil : t("Clica para começar · Os tiros saem sozinhos · Clique: laser · Esc: pausa")
        }
    }

    private func place() {
        ship.position = CGPoint(x: target.x - shipSize.width / 2, y: target.y - shipSize.height / 2)
        let progress = game.progress
        ship.isHidden = game.isOver || game.shield / 2 % 2 == 1
        var gone = Set(nodes.keys)
        for thing in game.things {
            gone.remove(thing.id)
            let node = nodes[thing.id] ?? {
                let node = Paint.sprite(thing.sprite.frames[0], Self.pixel, Self.kind(thing.sprite))
                addChild(node)
                nodes[thing.id] = node
                return node
            }()
            let frames = textures[thing.sprite]!
            node.texture = frames[game.ticks / 4 % frames.count]
            let from = point(thing.fromX, thing.fromY), to = point(thing.x, thing.y)
            node.position = CGPoint(x: from.x + (to.x - from.x) * progress, y: from.y + (to.y - from.y) * progress)
        }
        for id in gone { nodes.removeValue(forKey: id)?.removeFromParent() }
        let width = CGFloat(Self.groundColumns) * Self.pixel
        let scroll = (CGFloat(game.scroll) + (game.bossIsHere || !inAction ? 0 : progress)) / 2 * Self.pixel
        for (i, tile) in ground.enumerated() {
            tile.position.x = CGFloat(i) * width - scroll.truncatingRemainder(dividingBy: width)
        }
    }

    private func point(_ x: Int, _ y: Int) -> CGPoint {
        CGPoint(x: CGFloat(x) * Self.pixel, y: Self.floor + CGFloat(y) * Self.pixel)
    }

    private func explode(_ thing: BugHunt.Thing) {
        let big = BugHunt.bosses.contains(thing.sprite)
        for i in 0..<(big ? 6 : 1) {
            let x = big ? Int.random(in: 0..<thing.width) : thing.width / 2, y = big ? Int.random(in: 0..<thing.height) : thing.height / 2
            run(.sequence([.wait(forDuration: Double(i) * 0.12), .run { [unowned self] in burst(point(thing.x + x, thing.y + y), count: 8) }]))
        }
    }

    /// Dois passos: perto e longe.
    private func burst(_ at: CGPoint, count: Int) {
        for i in 0..<count {
            let bit = SKSpriteNode(color: ink, size: CGSize(width: Self.pixel, height: Self.pixel))
            let angle = CGFloat(i) / CGFloat(count) * 2 * .pi
            func away(_ r: CGFloat) -> CGPoint {
                CGPoint(x: at.x + (cos(angle) * r).rounded() * Self.pixel, y: at.y + (sin(angle) * r).rounded() * Self.pixel)
            }
            bit.position = away(count > 3 ? 2 : 1)
            addChild(bit)
            bit.run(.sequence([.wait(forDuration: 0.1), .move(to: away(count > 3 ? 4 : 2), duration: 0), .wait(forDuration: 0.1), .removeFromParent()]))
        }
    }

    /// Montanhas em pixéis, que passam devagar em baixo.
    private func addGround() {
        let columns = Self.groundColumns, height = 7
        let tops = (0..<columns).map { x -> Int in
            let t = Double(x) / Double(columns) * 2 * .pi
            return Int((3 + 2 * sin(t * 3) + 1.5 * sin(t * 7 + 1)).rounded())
        }
        let rows = (0..<height).map { y in String(tops.map { height - y <= $0 ? "#" : "." }) }
        let tile = CGSize(width: CGFloat(columns) * Self.pixel, height: CGFloat(height) * Self.pixel)
        let texture = Paint.texture("mountains", tile, scale: 1) { b in
            b.pixels(rows, 0, 0, Self.pixel) { [ink] _, y in Style.current == .seventies ? Style.current.colors[y] : ink }
        }
        for _ in 0...Int((size.width / tile.width).rounded(.up)) {
            let node = SKSpriteNode(texture: texture, size: tile)
            node.anchorPoint = .zero
            node.alpha = Style.current == .seventies ? 0.5 : 0.3
            node.zPosition = -1
            addChild(node)
            ground.append(node)
        }
    }

}
