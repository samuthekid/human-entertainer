import SpriteKit

/// Descobrir todas as casas sem minas. O primeiro clique nunca tem mina à volta.
struct Mines: Codable {
    let columns: Int, rows: Int, count: Int
    private(set) var mines: Set<Int> = []
    private(set) var open: Set<Int> = []
    private(set) var flags: Set<Int> = []
    private(set) var isLost = false
    var seconds: CGFloat = 0
    private var random: Seeded

    var isWon: Bool { !isLost && open.count == columns * rows - count }
    var isOver: Bool { isLost || isWon }

    init(columns: Int = 18, rows: Int = 12, count: Int = 30, seed: UInt64 = .random(in: 0...UInt64.max)) {
        self.columns = columns
        self.rows = rows
        self.count = count
        random = Seeded(state: seed)
    }

    func around(_ i: Int) -> [Int] {
        let x = i % columns, y = i / columns
        return (max(y - 1, 0)...min(y + 1, rows - 1)).flatMap { ny in
            (max(x - 1, 0)...min(x + 1, columns - 1)).map { ny * columns + $0 }
        }.filter { $0 != i }
    }

    func number(_ i: Int) -> Int { around(i).filter(mines.contains).count }

    mutating func flag(_ i: Int) {
        guard !isOver, !open.contains(i) else { return }
        flags.formSymmetricDifference([i])
    }

    /// Abre uma casa. Num número que já tem as bandeiras certas, abre as casas à volta.
    mutating func reveal(_ i: Int) {
        guard !isOver, !flags.contains(i) else { return }
        if mines.isEmpty {
            let safe = Set(around(i) + [i])
            mines = Set((0..<columns * rows).filter { !safe.contains($0) }.shuffled(using: &random).prefix(count))
        }
        if open.contains(i) {
            guard around(i).filter(flags.contains).count == number(i) else { return }
            for n in around(i) where !flags.contains(n) && !open.contains(n) { uncover(n) }
        } else {
            uncover(i)
        }
    }

    private mutating func uncover(_ i: Int) {
        var queue = [i]
        while let c = queue.popLast() {
            guard !open.contains(c), !flags.contains(c) else { continue }
            if mines.contains(c) {
                isLost = true
                return
            }
            open.insert(c)
            if number(c) == 0 { queue += around(c) }
        }
    }
}

final class MinesScene: GameScene {
    private static let cell: CGFloat = 64

    private var game: Mines
    private let stamps = Stamps()
    private let origin: CGPoint

    init(aspect: CGFloat, game: Mines? = nil) {
        self.game = game ?? Mines()
        origin = CGPoint(x: GameScene.height * aspect / 2 - 9 * Self.cell, y: 80)
        super.init(aspect: aspect, name: "Minas", backdrop: .desk)
        // Os outros estilos não precisam de caixa: as casas já enchem o tabuleiro.
        if Style.current == .office {
            addChild(Paint.board(CGRect(x: origin.x, y: origin.y, width: 18 * Self.cell, height: 12 * Self.cell), title: Minigame.mines.title))
        }
        addChild(stamps)
        hint.position.y = 35
        message.position.y = 35
        refresh()
    }

    required init?(coder: NSCoder) { fatalError() }

    override func remade() -> GameScene { MinesScene(aspect: size.width / size.height, game: game) }
    override func encoded() -> Data? { try? JSONEncoder().encode(game) }

    override var needsCursor: Bool { true }
    override var result: Int { game.isWon ? Mines.result(mines: game.count, seconds: Int(game.seconds)) : 0 }
    override var isWon: Bool { game.isWon }
    override var state: String { "[Minas, abertas \(game.open.count), minas \(game.count)]" }

    override func tick(_ dt: CGFloat) {
        guard !game.open.isEmpty, !game.isOver else { return }
        let before = Int(game.seconds)
        game.seconds += dt
        if Int(game.seconds) != before { showCounts() }
    }

    override func click(at point: CGPoint) {
        if game.isOver { return action() }
        guard let i = index(at: point) else { return }
        game.reveal(i)
        Sound.play(.tap)
        refresh()
    }

    override func secondaryClick(at point: CGPoint) {
        guard let i = index(at: point) else { return }
        game.flag(i)
        Sound.play(.tap)
        refresh()
    }

    override func action() {
        // Cada vitória traz mais minas.
        let count = game.isWon ? min(game.count + 6, 54) : game.count
        guard game.isOver, canRestart() else { return }
        game = Mines(count: count)
        refresh()
    }

    private func rect(_ i: Int) -> CGRect {
        CGRect(x: origin.x + CGFloat(i % game.columns) * Self.cell, y: origin.y + CGFloat(i / game.columns) * Self.cell, width: Self.cell, height: Self.cell)
    }

    private func index(at p: CGPoint) -> Int? {
        let x = Int(((p.x - origin.x) / Self.cell).rounded(.down)), y = Int(((p.y - origin.y) / Self.cell).rounded(.down))
        return (0..<game.columns).contains(x) && (0..<game.rows).contains(y) ? y * game.columns + x : nil
    }

    private func showCounts() {
        score.text = "\(Int(game.seconds)) s"
        extra.text = t("Minas por marcar: {}", game.count - game.flags.count)
    }

    override func refresh() {
        showCounts()
        stamps.draw((0..<game.columns * game.rows).map { i in
            let cell: Paint.Cell = game.isLost && game.mines.contains(i) ? .mine
                : game.open.contains(i) ? .open(game.number(i))
                : game.flags.contains(i) ? .flag : .closed
            return (rect: rect(i), texture: Paint.cell(Self.cell, cell, row: game.rows - 1 - i / game.columns), alpha: 1)
        })
        (message.text, hint.text) = (nil, t("Clique: abrir · Botão direito: bandeira · Esc: pausa"))
        if game.isOver {
            showEnd("", hint: game.isWon ? t("Ganhaste em {} s! Clica para jogar com mais minas", Int(game.seconds)) : t("Era uma mina. Clica para jogar outra vez"))
        }
    }
}
