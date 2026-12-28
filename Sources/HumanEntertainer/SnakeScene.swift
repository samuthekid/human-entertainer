import SpriteKit

final class SnakeScene: GameScene {
    private static let cell: CGFloat = 40

    private var game: Snake
    private let field: CGRect
    private let food = Paint.sprite(Snake.foodArt, 12, 4, centered: true)
    private let head = Paint.block(CGSize(width: cell, height: cell), 2), tail = Paint.block(CGSize(width: cell, height: cell), 3)
    private var segments: [SKSpriteNode] = []

    init(aspect: CGFloat, game old: Snake? = nil) {
        let width = GameScene.height * aspect
        game = old ?? Snake(columns: Int((width - 40) / Self.cell), rows: 20)
        let size = CGSize(width: CGFloat(game.columns) * Self.cell, height: CGFloat(game.rows) * Self.cell)
        field = CGRect(origin: CGPoint(x: (width - size.width) / 2, y: 25), size: size)
        super.init(aspect: aspect, name: "Snake")
        addChild(Paint.board(field, title: Minigame.snake.title, hole: 0))
        addChild(food)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError() }

    override func remade() -> GameScene { SnakeScene(aspect: size.width / size.height, game: game) }
    override func encoded() -> Data? { try? JSONEncoder().encode(game) }

    override var inAction: Bool { game.started && !game.isOver }

    override var result: Int { game.score }
    override var state: String { "[Snake, tamanho \(game.body.count), pontos \(game.score)]" }

    override func tick(_ dt: CGFloat) {
        for event in game.step(dt) {
            switch event {
            case .ate:
                Sound.play(.good)
                food.run(.sequence([.scale(to: 1.5, duration: 0.06), .scale(to: 1, duration: 0.1)]))
            case .over: log("jogo: fim. \(state)")
            }
            refresh()
        }
        place()
    }

    override func arrow(_ d: CGVector) {
        begin()
        game.turn(Snake.Cell(x: Int(d.dx), y: Int(d.dy)))
    }

    override func action() {
        if game.isOver {
            guard canRestart() else { return }
            game = Snake(columns: game.columns, rows: game.rows)
        }
        begin()
    }

    private func begin() {
        guard !game.started else { return }
        game.start()
        log("jogo: começou. \(state)")
        refresh()
    }

    override func refresh() {
        place()
        score.text = "\(game.score)"
        extra.text = t("Tamanho {}", game.body.count)
        if game.isOver {
            showEnd(t("Fim. {} pontos", game.score))
        } else {
            message.text = game.started ? nil : Minigame.snake.title
            hint.text = game.started ? nil : t("Usa as setas · Esc: pausa")
        }
    }

    private func place() {
        food.position = point(game.food)
        while segments.count < game.body.count {
            let node = Paint.node(tail, CGSize(width: Self.cell, height: Self.cell))
            addChild(node)
            segments.append(node)
        }
        for (i, node) in segments.enumerated() {
            node.isHidden = i >= game.body.count
            guard !node.isHidden else { continue }
            node.position = point(game.body[i])
            node.texture = i == 0 ? head : tail
            node.alpha = game.isOver ? 0.4 : 1
        }
    }

    private func point(_ c: Snake.Cell) -> CGPoint {
        CGPoint(x: field.minX + (CGFloat(c.x) + 0.5) * Self.cell, y: field.minY + (CGFloat(c.y) + 0.5) * Self.cell)
    }
}
