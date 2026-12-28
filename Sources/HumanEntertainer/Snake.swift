import CoreGraphics

/// Regras do Snake, sem gráficos. Sair por um lado é entrar pelo outro.
struct Snake: Codable {
    enum Event: Equatable { case ate, over }

    struct Cell: Hashable, Codable { var x, y: Int }

    let columns, rows: Int
    /// A cabeça é a primeira.
    private(set) var body: [Cell]
    private(set) var direction = Cell(x: 1, y: 0)
    private(set) var food = Cell(x: 0, y: 0)
    private(set) var started = false
    private(set) var isOver = false
    private(set) var eaten = 0
    var score: Int { eaten * 10 }

    /// Até duas curvas guardadas, para as viragens rápidas não se perderem.
    private var turns: [Cell] = []
    private var clock: CGFloat = 0
    private var random: Seeded

    init(columns: Int, rows: Int, seed: UInt64 = .random(in: 0...UInt64.max)) {
        self.columns = columns
        self.rows = rows
        random = Seeded(state: seed)
        body = (0..<4).map { Cell(x: columns / 4 - $0, y: rows / 2) }
        placeFood()
    }

    mutating func start() { started = true }

    mutating func turn(_ d: Cell) {
        let last = turns.last ?? direction
        guard turns.count < 2, d != last, d != Cell(x: -last.x, y: -last.y) else { return }
        turns.append(d)
    }

    mutating func step(_ dt: CGFloat) -> [Event] {
        guard started, !isOver else { return [] }
        clock += dt
        var events: [Event] = []
        let pace = max(0.06, 0.13 - 0.002 * CGFloat(eaten))
        while clock >= pace, !isOver {
            clock -= pace
            move(&events)
        }
        return events
    }

    private mutating func move(_ events: inout [Event]) {
        if !turns.isEmpty { direction = turns.removeFirst() }
        let head = next(direction)
        guard !hits(head) else {
            isOver = true
            events.append(.over)
            return
        }
        body.insert(head, at: 0)
        guard head == food else {
            body.removeLast()
            return
        }
        eaten += 1
        events.append(.ate)
        placeFood()
    }

    private func next(_ d: Cell) -> Cell {
        Cell(x: (body[0].x + d.x + columns) % columns, y: (body[0].y + d.y + rows) % rows)
    }

    /// A ponta da cauda sai do lugar ao mesmo tempo, a não ser que a cobra coma.
    private func hits(_ cell: Cell) -> Bool { (cell == food ? body : body.dropLast()).contains(cell) }

    private mutating func placeFood() {
        let taken = Set(body)
        let free = (0..<columns * rows).map { Cell(x: $0 % columns, y: $0 / columns) }.filter { !taken.contains($0) }
        if let cell = free.randomElement(using: &random) { food = cell } else { isOver = true }
    }
}
