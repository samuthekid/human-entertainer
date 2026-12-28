import SpriteKit

/// Uma nave no meio das rochas. Tudo o que sai por um lado entra pelo outro. Os tiros saem sozinhos.
struct Rocks: Codable {
    enum Event: Equatable { case boom(CGPoint, Int), hurt, level, over }

    struct Body: Codable {
        let id: Int
        var at: CGPoint
        var velocity: CGVector
        /// 3 é grande, 1 é pequena. Nos tiros não conta.
        var size = 0
        var age: CGFloat = 0
        var radius: CGFloat { [4, 24, 44, 80][size] }
    }

    static let height: CGFloat = 890

    let width: CGFloat
    private(set) var started = false
    private(set) var isOver = false
    private(set) var ship: CGPoint
    private(set) var velocity = CGVector.zero
    private(set) var angle: CGFloat = .pi / 2
    private(set) var rocks: [Body] = []
    private(set) var shots: [Body] = []
    private(set) var lives = 3
    private(set) var score = 0
    private(set) var level = 1
    private(set) var shield: CGFloat = 2
    private var reload: CGFloat = 0
    private var nextID = 0
    private var random: Seeded

    init(width: CGFloat, seed: UInt64 = .random(in: 0...UInt64.max)) {
        self.width = width
        ship = CGPoint(x: width / 2, y: Self.height / 2)
        random = Seeded(state: seed)
        addRocks()
    }

    mutating func start() { started = true }

    mutating func turn(_ amount: CGFloat) { angle += amount }

    /// Vira para um sítio, sem passar de uma velocidade certa.
    mutating func face(_ p: CGPoint, _ dt: CGFloat) {
        let want = atan2(p.y - ship.y, p.x - ship.x)
        let off = atan2(sin(want - angle), cos(want - angle)), limit = 9 * dt
        angle += min(max(off, -limit), limit)
    }

    mutating func step(_ dt: CGFloat, thrust: Bool) -> [Event] {
        guard started, !isOver else { return [] }
        var events: [Event] = []
        shield = max(0, shield - dt)
        if thrust {
            velocity.dx += cos(angle) * 620 * dt
            velocity.dy += sin(angle) * 620 * dt
        }
        // Trava devagar sozinha, e tem uma velocidade máxima.
        let speed = hypot(velocity.dx, velocity.dy), keep = CGFloat(pow(0.55, Double(dt))) * min(1, 520 / max(speed, 1))
        velocity = CGVector(dx: velocity.dx * keep, dy: velocity.dy * keep)
        ship = wrap(CGPoint(x: ship.x + velocity.dx * dt, y: ship.y + velocity.dy * dt))

        reload -= dt
        if reload <= 0 {
            reload = 0.24
            let nose = CGPoint(x: ship.x + cos(angle) * 28, y: ship.y + sin(angle) * 28)
            shots.append(make(nose, CGVector(dx: cos(angle) * 900, dy: sin(angle) * 900), 0))
        }
        move(&shots, dt)
        move(&rocks, dt)
        shots.removeAll { $0.age > 0.75 }

        for shot in shots {
            guard let i = rocks.firstIndex(where: { near($0.at, shot.at, $0.radius + 4) }) else { continue }
            shots.removeAll { $0.id == shot.id }
            split(i, &events)
        }
        if shield == 0, let i = rocks.firstIndex(where: { near($0.at, ship, $0.radius * 0.9 + 16) }) {
            split(i, &events)
            lives -= 1
            isOver = lives == 0
            events += [.boom(ship, 2), isOver ? .over : .hurt]
            shield = 2.5
            velocity = .zero
            ship = CGPoint(x: width / 2, y: Self.height / 2)
        }
        if rocks.isEmpty {
            level += 1
            shield = 2
            addRocks()
            events.append(.level)
        }
        return events
    }

    private mutating func split(_ i: Int, _ events: inout [Event]) {
        let rock = rocks.remove(at: i)
        score += [0, 100, 50, 20][rock.size]
        events.append(.boom(rock.at, rock.size))
        guard rock.size > 1 else { return }
        for _ in 0..<2 { rocks.append(make(rock.at, drift(CGFloat(4 - rock.size) * 55), rock.size - 1)) }
    }

    private mutating func addRocks() {
        for _ in 0..<min(2 + level, 9) {
            // Nascem sempre longe da nave.
            var at: CGPoint
            repeat {
                at = CGPoint(x: .random(in: 0..<width, using: &random), y: .random(in: 0..<Self.height, using: &random))
            } while near(at, ship, 330)
            rocks.append(make(at, drift(45), 3))
        }
    }

    private mutating func drift(_ base: CGFloat) -> CGVector {
        let a = CGFloat.random(in: 0..<2 * .pi, using: &random), speed = base + 12 * CGFloat(min(level, 8)) + .random(in: 0..<50, using: &random)
        return CGVector(dx: cos(a) * speed, dy: sin(a) * speed)
    }

    private mutating func make(_ at: CGPoint, _ velocity: CGVector, _ size: Int) -> Body {
        nextID += 1
        return Body(id: nextID, at: at, velocity: velocity, size: size)
    }

    private func move(_ bodies: inout [Body], _ dt: CGFloat) {
        for i in bodies.indices {
            bodies[i].age += dt
            bodies[i].at = wrap(CGPoint(x: bodies[i].at.x + bodies[i].velocity.dx * dt, y: bodies[i].at.y + bodies[i].velocity.dy * dt))
        }
    }

    private func wrap(_ p: CGPoint) -> CGPoint {
        CGPoint(x: (p.x + width).truncatingRemainder(dividingBy: width), y: (p.y + Self.height).truncatingRemainder(dividingBy: Self.height))
    }

    /// A distância conta também pelo outro lado do ecrã.
    private func near(_ a: CGPoint, _ b: CGPoint, _ r: CGFloat) -> Bool {
        let dx = abs(a.x - b.x), dy = abs(a.y - b.y)
        return hypot(min(dx, width - dx), min(dy, Self.height - dy)) < r
    }
}

final class RocksScene: GameScene {
    private var game: Rocks
    private let ship = Paint.sprite(Rocks.shipArt, 7, 9, centered: true)
    private let flame = Paint.sprite(Rocks.flameArt, 7, 1, centered: true)
    private let aim = Paint.sprite(Rocks.aimArt, 8, Paint.plain, centered: true)
    private var nodes: [Int: SKNode] = [:]
    /// O sítio do rato quando se usou uma seta. O rato só volta a mandar se se mexer bem.
    private var parked: CGPoint?
    private var mouse: CGPoint

    init(aspect: CGFloat, game old: Rocks? = nil, parked: CGPoint? = nil) {
        game = old ?? Rocks(width: GameScene.height * aspect)
        self.parked = parked
        mouse = parked ?? CGPoint(x: game.width / 2, y: 700)
        super.init(aspect: aspect, name: "Rocks")
        flame.position.x = -38
        ship.zPosition = 1
        ship.addChild(flame)
        aim.zPosition = 3
        addChild(ship)
        addChild(aim)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError() }

    override func remade() -> GameScene { RocksScene(aspect: size.width / size.height, game: game, parked: parked) }
    override func encoded() -> Data? { try? JSONEncoder().encode(game) }

    override var inAction: Bool { game.started && !game.isOver }
    override var result: Int { game.score }
    override var state: String { "[Rocks, nível \(game.level), vidas \(game.lives), pontos \(game.score), rochas \(game.rocks.count)]" }

    override func tick(_ dt: CGFloat) {
        if let here = pointer ?? (parked == nil ? point(at: NSEvent.mouseLocation) : nil) {
            mouse = here
            if let parked, hypot(here.x - parked.x, here.y - parked.y) > 60 { self.parked = nil }
        }
        let usesMouse = parked == nil
        if usesMouse { game.face(mouse, dt) } else { game.turn(-arrows.dx * 4.6 * dt) }
        let thrust = arrows.dy > 0 || (usesMouse && isPressing)
        let events = game.step(dt, thrust: thrust)
        for case .boom(let at, let size) in events { burst(at, size) }
        for event in events where event == .hurt || event == .level { log("jogo: \(event). \(state)") }
        Sound.play(events.compactMap { switch $0 { case .boom: .hit; case .hurt: .hurt; case .level: .level; case .over: nil } })
        if !events.isEmpty { refresh() }
        flame.isHidden = !thrust || Int(ProcessInfo.processInfo.systemUptime * 20) % 2 == 0
        aim.isHidden = !usesMouse || game.isOver
        aim.position = mouse
        place()
    }

    override func arrow(_ d: CGVector) {
        parked = mouse
        if !game.started { action() }
    }

    override func action() {
        if game.isOver {
            guard canRestart() else { return }
            game = Rocks(width: game.width)
        }
        guard !game.started else { return }
        game.start()
        refresh()
    }

    override func refresh() {
        place()
        score.text = "\(game.score)"
        extra.text = t("Nível {}", game.level)
        show(lives: game.lives)
        if game.isOver {
            showEnd(t("Fim. {} pontos", game.score))
        } else {
            message.text = game.started ? nil : Minigame.rocks.title
            hint.text = game.started ? nil : t("Rato: apontar, segurar para andar · Setas: ← → rodar, ↑ andar · Os tiros saem sozinhos")
        }
    }

    private func place() {
        ship.position = game.ship
        ship.zRotation = game.angle
        ship.isHidden = game.isOver || Int(game.shield * 8) % 2 == 1
        var gone = Set(nodes.keys)
        for body in game.rocks + game.shots {
            gone.remove(body.id)
            let node = nodes[body.id] ?? {
                let node = body.size == 0 ? Paint.node(Paint.ball(12), CGSize(width: 12, height: 12)) : Paint.rock(body.radius, body.id % 12)
                addChild(node)
                nodes[body.id] = node
                return node
            }()
            node.position = body.at
            if body.size > 0 { node.zRotation = body.age * (body.id % 2 == 0 ? 0.5 : -0.4) }
        }
        for id in gone { nodes.removeValue(forKey: id)?.removeFromParent() }
    }

    private func burst(_ at: CGPoint, _ size: Int) {
        for i in 0..<(4 + size * 3) {
            let bit = SKSpriteNode(color: Style.current.ink(.dark), size: CGSize(width: 7, height: 7))
            bit.position = at
            addChild(bit)
            let a = CGFloat(i) * 2.4, reach = CGFloat.random(in: 25...45) * CGFloat(size)
            bit.run(.sequence([.group([.moveBy(x: cos(a) * reach, y: sin(a) * reach, duration: 0.4), .fadeOut(withDuration: 0.4)]), .removeFromParent()]))
        }
    }

}
