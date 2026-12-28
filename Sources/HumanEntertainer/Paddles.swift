import SpriteKit

/// Contra o Mac. Ganha quem chegar primeiro aos 7.
struct Paddles: Codable {
    static let floor: CGFloat = 40, ceiling: CGFloat = 890, paddle = CGSize(width: 18, height: 150), radius: CGFloat = 13, goal = 7

    let width: CGFloat
    /// Cada vitória torna o Mac mais rápido.
    let level: Int
    private(set) var started = false
    private(set) var me: CGFloat = 465
    private(set) var mac: CGFloat = 465
    private(set) var ball: CGPoint
    private(set) var velocity = CGVector.zero
    private(set) var myPoints = 0
    private(set) var macPoints = 0
    private var wait: CGFloat = 0.8
    private var serve: CGFloat = 1
    /// Onde, na sua raquete, o Mac quer bater. Muda a cada jogada, por isso às vezes falha.
    private var aim: CGFloat = 0
    private var random: Seeded

    init(width: CGFloat, level: Int = 1, seed: UInt64 = .random(in: 0...UInt64.max)) {
        self.width = width
        self.level = level
        ball = CGPoint(x: width / 2, y: 465)
        random = Seeded(state: seed)
    }

    var isWon: Bool { myPoints == Self.goal }
    var isOver: Bool { isWon || macPoints == Self.goal }
    static let margin: CGFloat = 70

    mutating func start() { started = true }

    mutating func moveMe(to y: CGFloat) { me = Self.clamp(y) }

    private static func clamp(_ y: CGFloat) -> CGFloat { min(max(y, floor + paddle.height / 2), ceiling - paddle.height / 2) }

    /// Devolve verdadeiro se alguém marcou.
    mutating func step(_ dt: CGFloat) -> Bool {
        guard started, !isOver else { return false }
        let pace = (330 + 60 * CGFloat(level)) * dt
        let want = velocity.dx > 0 ? ball.y + aim : 465
        mac = Self.clamp(mac + min(max(want - mac, -pace), pace))
        if wait > 0 {
            wait -= dt
            if wait <= 0 { velocity = CGVector(dx: 620 * serve, dy: .random(in: -260...260, using: &random)) }
            return false
        }
        // Passos curtos, para a bola nunca atravessar uma raquete.
        let steps = max(1, Int(hypot(velocity.dx, velocity.dy) * dt / 10))
        for _ in 0..<steps where wait <= 0 { if advance(dt / CGFloat(steps)) { return true } }
        return false
    }

    private mutating func advance(_ dt: CGFloat) -> Bool {
        ball.x += velocity.dx * dt
        ball.y += velocity.dy * dt
        if ball.y < Self.floor + Self.radius { ball.y = Self.floor + Self.radius; velocity.dy = abs(velocity.dy) }
        if ball.y > Self.ceiling - Self.radius { ball.y = Self.ceiling - Self.radius; velocity.dy = -abs(velocity.dy) }
        let reachX = Self.paddle.width / 2 + Self.radius, reachY = Self.paddle.height / 2 + Self.radius
        if velocity.dx < 0, abs(ball.x - Self.margin) < reachX, abs(ball.y - me) < reachY { bounce(off: me, 1) }
        if velocity.dx > 0, abs(ball.x - (width - Self.margin)) < reachX, abs(ball.y - mac) < reachY { bounce(off: mac, -1) }
        guard ball.x < -20 || ball.x > width + 20 else { return false }
        if ball.x < 0 { macPoints += 1 } else { myPoints += 1 }
        serve = ball.x < 0 ? -1 : 1
        ball = CGPoint(x: width / 2, y: 465)
        velocity = .zero
        wait = 0.8
        return true
    }

    /// Quanto mais na ponta da raquete, mais inclinada sai a bola.
    private mutating func bounce(off y: CGFloat, _ side: CGFloat) {
        let speed = min(hypot(velocity.dx, velocity.dy) * 1.05, 1500)
        let angle = min(max((ball.y - y) / (Self.paddle.height / 2), -1), 1) * 0.95
        velocity = CGVector(dx: side * speed * cos(angle), dy: speed * sin(angle))
        aim = .random(in: -72...72, using: &random)
    }
}

final class PaddlesScene: GameScene {
    private var game: Paddles
    private let stamps = Stamps()
    private let bar = Paint.bar(Paddles.paddle), dash = Paint.ball(8), ball = Paint.ball(2 * Paddles.radius)
    private let mine = GameScene.label(90, .center), macs = GameScene.label(90, .center)

    init(aspect: CGFloat, game: Paddles? = nil) {
        self.game = game ?? Paddles(width: GameScene.height * aspect)
        super.init(aspect: aspect, name: "Paddles")
        for (label, x) in [(mine, -140), (macs, 140)] as [(SKLabelNode, CGFloat)] {
            label.position = CGPoint(x: size.width / 2 + x, y: 760)
            label.alpha = 0.5
            label.fontColor = Style.current.ink(.dark)
            addChild(label)
        }
        addChild(stamps)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError() }

    override func remade() -> GameScene { PaddlesScene(aspect: size.width / size.height, game: game) }
    override func encoded() -> Data? { try? JSONEncoder().encode(game) }

    override var inAction: Bool { game.started && !game.isOver }
    override var result: Int { game.isWon ? game.level : 0 }
    override var isWon: Bool { game.isWon }
    override var state: String { "[Paddles, nível \(game.level), \(game.myPoints) a \(game.macPoints)]" }

    override func tick(_ dt: CGFloat) {
        if let pointer { game.moveMe(to: pointer.y) }
        if arrows.dy != 0 { game.moveMe(to: game.me + arrows.dy * 950 * dt) }
        let way = game.velocity.dx, points = game.myPoints
        if game.step(dt) {
            refresh()
            if !game.isOver { Sound.play(game.myPoints > points ? .good : .hurt) }
        } else if way * game.velocity.dx < 0 { Sound.play(.tap) }
        place()
    }

    override func arrow(_ d: CGVector) { if !game.started { action() } }

    override func action() {
        if game.isOver {
            guard canRestart() else { return }
            game = Paddles(width: game.width, level: game.isWon ? game.level + 1 : game.level)
        }
        game.start()
        refresh()
    }

    override func refresh() {
        place()
        (mine.text, macs.text) = ("\(game.myPoints)", "\(game.macPoints)")
        score.text = t("{} a {}", game.myPoints, game.macPoints)
        extra.text = t("Nível {} · até {}", game.level, Paddles.goal)
        if game.isOver {
            showEnd(game.isWon ? t("Ganhaste!") : t("Ganhou o Mac"), hint: game.isWon ? t("Clica ou carrega no espaço: o Mac fica mais rápido") : t("Clica ou carrega no espaço para a desforra"))
        } else {
            message.text = game.started ? nil : Minigame.paddles.title
            hint.text = game.started ? nil : t("Clica para começar · Rato ou setas ↑ ↓ · Esc: pausa")
        }
    }

    private func place() {
        let p = Paddles.paddle, r = Paddles.radius
        var items: [(rect: CGRect, texture: SKTexture, alpha: CGFloat)] = stride(from: CGFloat(50), to: 880, by: 40).map {
            (CGRect(x: size.width / 2 - 4, y: $0, width: 8, height: 20), dash, 0.4)
        }
        items.append((CGRect(x: Paddles.margin - p.width / 2, y: game.me - p.height / 2, width: p.width, height: p.height), bar, 1))
        items.append((CGRect(x: game.width - Paddles.margin - p.width / 2, y: game.mac - p.height / 2, width: p.width, height: p.height), bar, 1))
        if !game.isOver { items.append((CGRect(x: game.ball.x - r, y: game.ball.y - r, width: 2 * r, height: 2 * r), ball, 1)) }
        stamps.draw(items)
    }
}
