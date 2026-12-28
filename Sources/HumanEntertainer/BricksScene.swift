import SpriteKit

final class BricksScene: GameScene {
    private var game: Bricks
    private var bricks: [Int: SKNode] = [:]
    private let paddle = Paint.node(Paint.bar(Bricks.paddleSize), Bricks.paddleSize)
    private let ball = Paint.node(Paint.ball(Bricks.radius * 2), CGSize(width: Bricks.radius * 2, height: Bricks.radius * 2))

    init(aspect: CGFloat, game: Bricks? = nil) {
        self.game = game ?? Bricks(width: GameScene.height * aspect)
        super.init(aspect: aspect, name: "Bricks")
        addChild(paddle)
        addChild(ball)
        rebuildBricks()
        refresh()
    }

    required init?(coder: NSCoder) { fatalError() }

    override func remade() -> GameScene { BricksScene(aspect: size.width / size.height, game: game) }
    override func encoded() -> Data? { try? JSONEncoder().encode(game) }

    override var inAction: Bool { !game.held }

    override var result: Int { game.score }
    override var state: String {
        "[Bricks, nível \(game.level), vidas \(game.lives), pontos \(game.score), bola \(game.held ? "presa" : "no ar"), tijolos \(game.bricks.count)]"
    }

    override func tick(_ dt: CGFloat) {
        if let pointer { game.movePaddle(to: pointer.x) }
        if arrows.dx != 0 { game.movePaddle(to: game.paddleX + arrows.dx * 1100 * dt) }
        let events = game.step(dt)
        Sound.play(events.compactMap { switch $0 { case .paddle: .tap; case .brick: .hit; case .lost: .hurt; case .level: .level; case .over: nil } })
        events.forEach(handle)
        place()
    }

    private func handle(_ event: Bricks.Event) {
        switch event {
        case .brick(let id, _):
            bricks.removeValue(forKey: id)?.run(.sequence([
                .group([.fadeOut(withDuration: 0.18), .scale(to: 1.25, duration: 0.18)]), .removeFromParent(),
            ]))
        case .paddle:
            paddle.run(.sequence([.moveBy(x: 0, y: -5, duration: 0.04), .moveBy(x: 0, y: 5, duration: 0.08)]))
        case .level:
            rebuildBricks()
            log("jogo: nível novo. \(state)")
        case .lost:
            log("jogo: bola perdida. \(state)")
        case .over:
            break
        }
        refresh()
    }

    private func place() {
        paddle.position.x = game.paddle.midX
        ball.position = game.ball
    }

    override func refresh() {
        paddle.position.y = game.paddle.midY
        place()
        ball.isHidden = game.isOver
        score.text = "\(game.score)"
        show(lives: game.lives)
        if game.isOver {
            showEnd(t("Fim. {} pontos", game.score), hint: t("Clica para jogar outra vez"))
        } else {
            message.text = game.held ? t("Nível {}", game.level) : nil
            hint.text = game.held ? t("Clica para lançar · Esc faz pausa") : nil
        }
    }

    private func rebuildBricks() {
        bricks.values.forEach { $0.removeFromParent() }
        bricks = [:]
        for brick in game.bricks {
            let node = Paint.node(Paint.block(brick.rect.size, brick.row), brick.rect.size)
            node.position = CGPoint(x: brick.rect.midX, y: brick.rect.midY)
            addChild(node)
            bricks[brick.id] = node
        }
    }

    override func action() {
        if game.isOver {
            guard canRestart() else { return }
            game = Bricks(width: game.width)
            rebuildBricks()
        } else {
            if game.held { log("jogo: bola lançada. \(state)") }
            game.launch()
        }
        refresh()
    }
}
