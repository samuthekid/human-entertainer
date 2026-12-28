import SpriteKit

/// 2048: as peças deslizam todas, e duas iguais juntam-se.
struct Twos: Codable {
    struct Tile: Equatable, Codable { let id: Int; var x, y, value: Int }

    private(set) var tiles: [Tile] = []
    /// As peças que se juntaram no último movimento, já no sítio para onde foram.
    private(set) var merged: [Tile] = []
    private(set) var score = 0
    private var nextID = 0
    private var random: Seeded

    init(seed: UInt64 = .random(in: 0...UInt64.max)) {
        random = Seeded(state: seed)
        addTile()
        addTile()
    }

    /// Só para os testes.
    init(values: [[Int]]) {
        random = Seeded(state: 1)
        for (y, row) in values.reversed().enumerated() {
            for (x, value) in row.enumerated() where value > 0 { tiles.append(Tile(id: nextID, x: x, y: y, value: value)); nextID += 1 }
        }
    }

    var best: Int { tiles.map(\.value).max() ?? 0 }

    var isOver: Bool {
        tiles.count == 16 && !tiles.contains { a in tiles.contains { b in a.value == b.value && abs(a.x - b.x) + abs(a.y - b.y) == 1 } }
    }

    /// Devolve falso se nada se mexeu.
    mutating func move(dx: Int, dy: Int) -> Bool {
        var result: [Tile] = [], gone: [Tile] = []
        for line in 0..<4 {
            // A primeira peça é a que está mais perto da parede para onde tudo vai.
            let row = tiles.filter { (dx != 0 ? $0.y : $0.x) == line }.sorted { ($0.x * dx + $0.y * dy) > ($1.x * dx + $1.y * dy) }
            var place = 0, last: Int?
            for tile in row {
                if let l = last, result[l].value == tile.value {
                    gone += [moved(result[l], to: result[l]), moved(tile, to: result[l])]
                    result[l] = Tile(id: nextID, x: result[l].x, y: result[l].y, value: tile.value * 2)
                    nextID += 1
                    score += tile.value * 2
                    last = nil
                    continue
                }
                var t = tile
                let at = dx + dy > 0 ? 3 - place : place
                if dx != 0 { t.x = at } else { t.y = at }
                result.append(t)
                last = result.count - 1
                place += 1
            }
        }
        guard !gone.isEmpty || result.contains(where: { !tiles.contains($0) }) else { return false }
        (tiles, merged) = (result, gone)
        addTile()
        return true
    }

    private func moved(_ tile: Tile, to: Tile) -> Tile { Tile(id: tile.id, x: to.x, y: to.y, value: tile.value) }

    private mutating func addTile() {
        let free = (0..<16).filter { i in !tiles.contains { $0.x == i % 4 && $0.y == i / 4 } }
        guard let i = free.randomElement(using: &random) else { return }
        tiles.append(Tile(id: nextID, x: i % 4, y: i / 4, value: Int.random(in: 0..<10, using: &random) == 0 ? 4 : 2))
        nextID += 1
    }
}

final class TwosScene: GameScene {
    private static let cell: CGFloat = 195

    private static let side = CGSize(width: cell - 14, height: cell - 14)

    private var game: Twos
    private var nodes: [Int: SKNode] = [:]
    private let origin: CGPoint

    init(aspect: CGFloat, game: Twos? = nil) {
        self.game = game ?? Twos()
        origin = CGPoint(x: GameScene.height * aspect / 2 - 2 * Self.cell, y: 65)
        super.init(aspect: aspect, name: "2048", backdrop: .desk)
        addChild(Paint.board(CGRect(x: origin.x, y: origin.y, width: 4 * Self.cell, height: 4 * Self.cell), title: "2048"))
        for i in 0..<16 {
            let node = Paint.node(Paint.tile(Self.side.width, 0), Self.side)
            node.position = point(i % 4, i / 4)
            node.zPosition = -1
            addChild(node)
        }
        refresh()
    }

    required init?(coder: NSCoder) { fatalError() }

    override func remade() -> GameScene { TwosScene(aspect: size.width / size.height, game: game) }
    override func encoded() -> Data? { try? JSONEncoder().encode(game) }

    override var result: Int { game.score }
    override var state: String { "[2048, maior \(game.best), pontos \(game.score)]" }

    override func arrow(_ d: CGVector) {
        guard !game.isOver, game.move(dx: Int(d.dx), dy: Int(d.dy)) else { return }
        Sound.play(game.merged.isEmpty ? .tap : .good)
        refresh()
    }

    override func action() {
        guard game.isOver, canRestart() else { return }
        game = Twos()
        nodes.values.forEach { $0.removeFromParent() }
        nodes = [:]
        refresh()
    }

    override func refresh() {
        for tile in game.merged {
            nodes.removeValue(forKey: tile.id)?.run(.sequence([.move(to: point(tile.x, tile.y), duration: 0.1), .removeFromParent()]))
        }
        for tile in game.tiles {
            if let node = nodes[tile.id] {
                node.run(.move(to: point(tile.x, tile.y), duration: 0.1), withKey: "move")
            } else {
                let node = Paint.node(Paint.tile(Self.side.width, tile.value), Self.side)
                node.position = point(tile.x, tile.y)
                node.zPosition = 1
                node.setScale(0)
                node.run(.sequence([.wait(forDuration: 0.09), .scale(to: 1.08, duration: 0.08), .scale(to: 1, duration: 0.06)]))
                addChild(node)
                nodes[tile.id] = node
            }
        }
        score.text = "\(game.score)"
        extra.text = t("Maior: {}", game.best)
        (message.text, hint.text) = (nil, nil)
        if game.isOver { showEnd(t("Fim. {} pontos", game.score)) }
    }

    private func point(_ x: Int, _ y: Int) -> CGPoint {
        CGPoint(x: origin.x + (CGFloat(x) + 0.5) * Self.cell, y: origin.y + (CGFloat(y) + 0.5) * Self.cell)
    }
}
