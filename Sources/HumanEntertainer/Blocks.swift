import SpriteKit

/// Peças que caem e linhas que desaparecem. A linha 0 é a de baixo.
struct Blocks: Codable {
    enum Event: Equatable { case lines([Int]), over }

    struct Cell: Hashable, Codable { var x, y: Int }

    struct Piece: Codable {
        var kind: Int
        var cells: [Cell]
        var x, y: Int
        var size: Int { kind == 0 ? 4 : kind == 1 ? 2 : 3 }
        var placed: [Cell] { cells.map { Cell(x: $0.x + x, y: $0.y + y) } }

        func moved(_ dx: Int, _ dy: Int) -> Piece {
            var p = self
            p.x += dx
            p.y += dy
            return p
        }

        var turned: Piece {
            var p = self
            p.cells = cells.map { Cell(x: $0.y, y: size - 1 - $0.x) }
            return p
        }
    }

    static let columns = 10, rows = 20
    private static let shapes: [[(Int, Int)]] = [
        [(0, 2), (1, 2), (2, 2), (3, 2)], [(0, 0), (1, 0), (0, 1), (1, 1)], [(0, 1), (1, 1), (2, 1), (1, 2)],
        [(0, 1), (1, 1), (1, 2), (2, 2)], [(0, 2), (1, 2), (1, 1), (2, 1)], [(0, 1), (1, 1), (2, 1), (0, 2)], [(0, 1), (1, 1), (2, 1), (2, 2)],
    ]

    private(set) var board = [[Int?]](repeating: [Int?](repeating: nil, count: columns), count: rows)
    private(set) var piece: Piece
    private(set) var next: Int
    private(set) var isOver = false
    private(set) var score = 0
    private(set) var lines = 0
    var level: Int { lines / 10 + 1 }

    private var bag: [Int] = []
    private var clock: CGFloat = 0
    private var resting: CGFloat = 0
    private var resets = 0
    private var random: Seeded

    init(seed: UInt64 = .random(in: 0...UInt64.max)) {
        random = Seeded(state: seed)
        piece = Self.spawn(0)
        next = 0
        next = draw()
        piece = Self.spawn(draw())
    }

    /// Onde a peça vai cair.
    var ghost: Piece {
        var p = piece
        while fits(p.moved(0, -1)) { p = p.moved(0, -1) }
        return p
    }

    mutating func shift(_ dx: Int) { attempt([piece.moved(dx, 0)]) }

    /// Roda. Junto à parede, ao topo ou a outra peça, desvia-se um pouco para caber.
    mutating func turn() {
        let t = piece.turned
        attempt([t, t.moved(1, 0), t.moved(-1, 0), t.moved(0, 1), t.moved(0, -1), t.moved(2, 0), t.moved(-2, 0), t.moved(0, -2)])
    }

    mutating func step(_ dt: CGFloat, dropping: Bool) -> [Event] {
        guard !isOver else { return [] }
        let pace = dropping ? min(Self.dropPace, gravity) : gravity
        clock += dt
        // O tempo que já vinha acumulado não conta: senão, ao carregar na seta, a peça saltava várias linhas.
        if dropping { clock = min(clock, pace) }
        while clock >= pace, fits(piece.moved(0, -1)) {
            clock -= pace
            piece = piece.moved(0, -1)
            resting = 0
        }
        guard !fits(piece.moved(0, -1)) else { return [] }
        clock = 0
        resting += dt
        return resting >= 0.45 ? lock() : []
    }

    /// Segundos por linha, com a seta para baixo carregada.
    private static let dropPace: CGFloat = 0.09
    private var gravity: CGFloat { max(0.05, 0.8 * CGFloat(pow(0.8, Double(level - 1)))) }

    /// Um toque na seta para baixo desce uma linha. Só depois de um momento é que começa a repetir.
    mutating func down() {
        guard !isOver, fits(piece.moved(0, -1)) else { return }
        piece = piece.moved(0, -1)
        resting = 0
        clock = -min(0.1, gravity)
    }

    mutating func hardDrop() -> [Event] {
        guard !isOver else { return [] }
        piece = ghost
        return lock()
    }

    private mutating func attempt(_ options: [Piece]) {
        guard !isOver, let p = options.first(where: fits) else { return }
        piece = p
        // Mexer dá mais um momento antes de a peça ficar presa, mas não para sempre.
        if resets < 12 {
            resets += 1
            resting = 0
        }
    }

    private func fits(_ p: Piece) -> Bool {
        p.placed.allSatisfy { (0..<Self.columns).contains($0.x) && (0..<Self.rows).contains($0.y) && board[$0.y][$0.x] == nil }
    }

    private mutating func lock() -> [Event] {
        for c in piece.placed { board[c.y][c.x] = piece.kind }
        var events: [Event] = []
        let full = (0..<Self.rows).filter { !board[$0].contains(nil) }
        if !full.isEmpty {
            score += [100, 300, 500, 800][full.count - 1] * level
            lines += full.count
            for row in full.reversed() { board.remove(at: row) }
            board += [[Int?]](repeating: [Int?](repeating: nil, count: Self.columns), count: full.count)
            events.append(.lines(full))
        }
        piece = Self.spawn(next)
        next = draw()
        (clock, resting, resets) = (0, 0, 0)
        if !fits(piece) {
            isOver = true
            events.append(.over)
        }
        return events
    }

    /// As sete peças saem todas, baralhadas, antes de se repetirem.
    private mutating func draw() -> Int {
        if bag.isEmpty { bag = Array(0..<7).shuffled(using: &random) }
        return bag.removeLast()
    }

    static func spawn(_ kind: Int) -> Piece {
        let cells = shapes[kind].map { Cell(x: $0.0, y: $0.1) }
        let p = Piece(kind: kind, cells: cells, x: 0, y: 0)
        return p.moved((columns - p.size) / 2, rows - 1 - cells.map(\.y).max()!)
    }
}

final class BlocksScene: GameScene {
    private static let cell: CGFloat = 40
    private static let side = CGSize(width: cell, height: cell)
    private let textures = (0..<7).map { Paint.block(BlocksScene.side, $0) }

    private var game: Blocks
    private let stamps = Stamps()
    private let origin: CGPoint
    private var hold: CGFloat = 0

    init(aspect: CGFloat, game: Blocks? = nil) {
        self.game = game ?? Blocks()
        origin = CGPoint(x: GameScene.height * aspect / 2 - 5 * Self.cell, y: 50)
        super.init(aspect: aspect, name: "Blocos", backdrop: .desk)
        let field = CGRect(x: origin.x, y: origin.y, width: 10 * Self.cell, height: 20 * Self.cell)
        addChild(Paint.board(field, title: Minigame.blocks.title, sides: 270, hole: 0.7))
        addChild(stamps)
        let title = Self.label(18, .left)
        title.text = t("A seguir")
        title.position = CGPoint(x: origin.x + 11 * Self.cell, y: 810)
        title.fontColor = Style.current == .office ? .black : Style.current.ink(.dark)
        addChild(title)
        let keys = Self.label(18, .right)
        keys.numberOfLines = 0
        keys.text = t("← →  mover\n↑  rodar\n↓  descer\nespaço  largar")
        keys.fontColor = title.fontColor
        keys.position = CGPoint(x: origin.x - Self.cell, y: 720)
        addChild(keys)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError() }

    override func remade() -> GameScene { BlocksScene(aspect: size.width / size.height, game: game) }
    override func encoded() -> Data? { try? JSONEncoder().encode(game) }

    override var inAction: Bool { !game.isOver }
    override var result: Int { game.score }
    override var state: String { "[Blocos, nível \(game.level), linhas \(game.lines), pontos \(game.score)]" }

    override func tick(_ dt: CGFloat) {
        // Segurar a seta repete o movimento.
        if arrows.dx == 0 { hold = 0 } else {
            hold += dt
            while hold > 0.21 {
                hold -= 0.045
                game.shift(Int(arrows.dx))
            }
        }
        handle(game.step(dt, dropping: arrows.dy < 0))
        place()
    }

    override func arrow(_ d: CGVector) {
        if !game.isOver, d.dy >= 0 { Sound.play(.tap) }
        if d.dx != 0 { game.shift(Int(d.dx)) }
        if d.dy > 0 { game.turn() }
        if d.dy < 0 { game.down() }
    }

    override func action() {
        if game.isOver {
            guard canRestart() else { return }
            game = Blocks()
            refresh()
        } else {
            Sound.play(.hit)
            handle(game.hardDrop())
        }
    }

    // O rato não joga: um clique sem querer não larga a peça.
    override func click(at point: CGPoint) { if game.isOver { action() } }

    private func handle(_ events: [Blocks.Event]) {
        for event in events {
            guard case .lines(let rows) = event else { continue }
            Sound.play(rows.count == 4 ? .level : .good)
            for row in rows {
                let flash = SKSpriteNode(color: Style.current.ink(.dark), size: CGSize(width: 10 * Self.cell, height: Self.cell))
                flash.position = CGPoint(x: origin.x + 5 * Self.cell, y: origin.y + (CGFloat(row) + 0.5) * Self.cell)
                flash.zPosition = 3
                addChild(flash)
                flash.run(.sequence([.fadeOut(withDuration: 0.25), .removeFromParent()]))
            }
        }
        if !events.isEmpty { refresh() }
    }

    override func refresh() {
        place()
        score.text = "\(game.score)"
        extra.text = t("Nível {} · {} linhas", game.level, game.lines)
        if game.isOver { showEnd(t("Fim. {} pontos", game.score)) } else { (message.text, hint.text) = (nil, nil) }
    }

    private func place() {
        var items: [(rect: CGRect, texture: SKTexture, alpha: CGFloat)] = []
        func add(_ x: Int, _ y: Int, _ kind: Int, _ alpha: CGFloat = 1) {
            items.append((CGRect(origin: CGPoint(x: origin.x + CGFloat(x) * Self.cell, y: origin.y + CGFloat(y) * Self.cell), size: Self.side), textures[kind], alpha))
        }
        for (y, row) in game.board.enumerated() {
            for (x, kind) in row.enumerated() { if let kind { add(x, y, kind, game.isOver ? 0.35 : 1) } }
        }
        if !game.isOver {
            for c in game.ghost.placed { add(c.x, c.y, game.piece.kind, 0.25) }
            for c in game.piece.placed { add(c.x, c.y, game.piece.kind) }
        }
        for c in Blocks.spawn(game.next).cells { add(c.x + 11, c.y + 15, game.next) }
        stamps.draw(items)
    }
}
