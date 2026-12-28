import XCTest
@testable import HumanEntertainer

final class NewGamesTests: XCTestCase {
    /// Os textos esperados estão em português, seja qual for a língua do Mac.
    private let language = Language.current
    override func setUp() { Language.current = .pt }
    override func tearDown() { Language.current = language }

    private let dt: CGFloat = 1 / 60

    /// Um jogador simples: experimenta todas as posições e escolhe a mais baixa e com menos buracos.
    func testBlocksCanBePlayedForLong() {
        var game = Blocks(seed: 3), pieces = 0
        while !game.isOver, pieces < 300 {
            var best: (cost: Int, game: Blocks)?
            for turns in 0..<4 {
                for x in -5...5 {
                    var g = game
                    for _ in 0..<turns { g.turn() }
                    for _ in 0..<abs(x) { g.shift(x.signum()) }
                    _ = g.hardDrop()
                    var holes = 0, height = 0
                    for column in 0..<Blocks.columns {
                        let top = (0..<Blocks.rows).last { g.board[$0][column] != nil } ?? -1
                        height += (top + 1) * (top + 1)
                        holes += (0..<max(top, 0)).filter { g.board[$0][column] == nil }.count
                    }
                    let cost = height + holes * 40
                    if cost < best?.cost ?? .max { best = (cost, g) }
                }
            }
            game = best!.game
            pieces += 1
            // As casas cheias batem certo com as peças menos as linhas.
            XCTAssertEqual(game.board.joined().compactMap { $0 }.count, pieces * 4 - game.lines * 10)
        }
        XCTAssertEqual(pieces, 300)
        XCTAssertGreaterThan(game.level, 5)
    }

    /// Todos os jogos se desenham em todos os estilos, e mudar de estilo não muda o jogo.
    func testStylesKeepTheGame() {
        let old = Style.current
        defer { Style.current = old }
        for style in Style.allCases {
            Style.current = style
            for minigame in Minigame.allCases {
                let game = minigame.scene(aspect: 1.54)
                game.refresh()
                Style.current = Style.allCases.first { $0 != style }!
                let new = game.remade()
                XCTAssertFalse(new === game)
                XCTAssertTrue(type(of: new) == type(of: game))
                XCTAssertEqual(new.state, game.state)
                Style.current = style
            }
        }
    }

    func testRecordsKeepOnlyTheBest() {
        let keys = Minigame.allCases.map { "record.\($0.rawValue)" }, old = keys.map { UserDefaults.standard.object(forKey: $0) }
        defer { for (key, value) in zip(keys, old) { UserDefaults.standard.set(value, forKey: key) } }
        keys.forEach(UserDefaults.standard.removeObject)
        XCTAssertNil(Minigame.snake.recordText)
        for score in [30, 50, 40] { Minigame.snake.save(score) }
        XCTAssertEqual(Minigame.snake.recordText, "50")
        XCTAssertNil(Minigame.flap.recordText)
        // Menos tempo é melhor, mas mais minas ganha sempre.
        for (mines, seconds) in [(30, 90), (30, 70), (30, 80)] { Minigame.mines.save(Mines.result(mines: mines, seconds: seconds)) }
        XCTAssertEqual(Minigame.mines.recordText, "30 minas, 70 s")
        Minigame.mines.save(Mines.result(mines: 36, seconds: 500))
        XCTAssertEqual(Minigame.mines.recordText, "36 minas, 500 s")
        // O nome de cada ecrã tem de ser o do jogo, senão o recorde não se guarda.
        for game in Minigame.allCases { XCTAssertEqual(game.scene(aspect: 1.54).name, game.rawValue) }
    }

    /// Um jogo até ao fim guarda o recorde e avisa.
    func testEndOfGameShowsNewRecord() {
        let key = "record.Voa", old = UserDefaults.standard.object(forKey: key)
        defer { UserDefaults.standard.set(old, forKey: key) }
        UserDefaults.standard.removeObject(forKey: key)
        let scene = FakeEnd(aspect: 1.54, name: "Voa")
        scene.points = 12
        scene.showEnd("Fim")
        XCTAssertEqual(scene.message.text, "Fim · Novo recorde!")
        XCTAssertEqual(Minigame.flap.record, 12)
        let worse = FakeEnd(aspect: 1.54, name: "Voa")
        worse.points = 5
        worse.showEnd("Fim")
        XCTAssertEqual(worse.message.text, "Fim")
        XCTAssertEqual(Minigame.flap.record, 12)
    }

    /// Um toque desce uma linha, mesmo com a peça quase a cair sozinha. Segurar desce umas 11 por segundo.
    func testBlocksDownArrowIsControlled() {
        for waited in 0..<48 {
            var game = Blocks(seed: 1)
            for _ in 0..<waited { _ = game.step(dt, dropping: false) }
            let start = game.piece.y
            game.down()
            for _ in 0..<8 { _ = game.step(dt, dropping: true) }
            XCTAssertEqual(start - game.piece.y, 1, "esperou \(waited)")
            for _ in 0..<52 { _ = game.step(dt, dropping: true) }
            XCTAssertTrue((8...11).contains(start - game.piece.y), "\(start - game.piece.y) linhas num segundo")
        }
    }

    func testBlocksEndsWithoutPlaying() {
        var game = Blocks(seed: 1), events: [Blocks.Event] = []
        for _ in 0..<60 * 400 where !game.isOver { events += game.step(dt, dropping: false) }
        XCTAssertEqual(events, [.over])
    }

    func testFlapCanBePlayedAndLost() {
        for seed in 1...20 {
            var game = Flap(width: 1540, seed: UInt64(seed))
            game.flap()
            while !game.isOver, game.score < 60 {
                let next = game.pipes.first { $0.x + Flap.pipeWidth > Flap.birdX - Flap.radius }
                if game.y < (next.map { $0.gapY - $0.gap / 2 + 60 } ?? 465), game.speed < 100 { game.flap() }
                _ = game.step(dt)
            }
            XCTAssertEqual(game.score, 60, "semente \(seed)")
            for _ in 0..<600 { _ = game.step(dt) }
            XCTAssertTrue(game.isOver)
        }
    }

    func testMines() {
        for seed in 1...50 {
            var game = Mines(seed: UInt64(seed))
            game.reveal(100)
            XCTAssertEqual(game.mines.count, 30)
            XCTAssertGreaterThanOrEqual(game.open.count, 9)
            let mine = game.mines.first!
            game.flag(mine)
            game.reveal(mine)
            XCTAssertFalse(game.isLost, "uma bandeira protege")
            var lost = game
            lost.flag(mine)
            lost.reveal(mine)
            XCTAssertTrue(lost.isLost)
            for i in 0..<18 * 12 where !game.mines.contains(i) && !game.open.contains(i) { game.reveal(i) }
            XCTAssertTrue(game.isWon)
        }
    }

    func testMinesOpensAroundANumber() {
        var game = Mines(seed: 4)
        game.reveal(100)
        let i = game.open.first { game.number($0) > 0 && game.around($0).contains { !game.open.contains($0) && !game.mines.contains($0) } }!
        let before = game.open
        game.reveal(i)
        XCTAssertEqual(game.open, before, "sem bandeiras não abre")
        for n in game.around(i) where game.mines.contains(n) { game.flag(n) }
        game.reveal(i)
        XCTAssertGreaterThan(game.open.count, before.count)
        XCTAssertFalse(game.isLost)
    }

    func testTwosMerges() {
        func row(_ values: [Int], _ dx: Int) -> [Int] {
            var game = Twos(values: [[0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], values])
            let old = game.tiles.count
            XCTAssertTrue(game.move(dx: dx, dy: 0))
            // A última peça é a nova.
            let tiles = game.tiles.dropLast()
            XCTAssertLessThanOrEqual(tiles.count, old)
            return (0..<4).map { x in tiles.first { $0.x == x && $0.y == 0 }?.value ?? 0 }
        }
        XCTAssertEqual(row([2, 2, 2, 2], -1), [4, 4, 0, 0])
        XCTAssertEqual(row([2, 2, 4, 0], -1), [4, 4, 0, 0])
        XCTAssertEqual(row([2, 2, 2, 0], 1), [0, 0, 2, 4])
        XCTAssertEqual(row([4, 0, 0, 4], 1), [0, 0, 0, 8])
        var up = Twos(values: [[0, 0, 0, 0], [2, 0, 0, 0], [0, 0, 0, 0], [2, 0, 0, 0]])
        XCTAssertTrue(up.move(dx: 0, dy: 1))
        XCTAssertTrue(up.tiles.contains { $0.x == 0 && $0.y == 3 && $0.value == 4 })
        var still = Twos(values: [[0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [2, 4, 0, 0]])
        XCTAssertFalse(still.move(dx: -1, dy: 0))
        XCTAssertTrue(Twos(values: [[2, 4, 2, 4], [4, 2, 4, 2], [2, 4, 2, 4], [4, 2, 4, 2]]).isOver)
        XCTAssertFalse(Twos(values: [[2, 4, 2, 4], [4, 2, 4, 2], [2, 4, 2, 4], [4, 2, 4, 4]]).isOver)
    }

    func testTwosPlaysToTheEnd() {
        for seed in 1...20 {
            var game = Twos(seed: UInt64(seed)), moves = 0
            while !game.isOver, moves < 5000 {
                let moved = [(-1, 0), (0, -1), (1, 0), (0, 1)].contains { game.move(dx: $0.0, dy: $0.1) }
                XCTAssertTrue(moved)
                XCTAssertEqual(Set(game.tiles.map { $0.x + $0.y * 4 }).count, game.tiles.count)
                moves += 1
            }
            XCTAssertTrue(game.isOver)
        }
    }

    /// Quem segue a bola e bate com a ponta ganha ao Mac; quem fica parado perde.
    func testPaddles() {
        func play(level: Int, seed: Int, _ me: (Paddles) -> CGFloat) -> Paddles {
            var game = Paddles(width: 1540, level: level, seed: UInt64(seed)), time = 0
            game.start()
            while !game.isOver, time < 60 * 900 {
                game.moveMe(to: me(game))
                _ = game.step(dt)
                XCTAssertTrue((Paddles.floor...Paddles.ceiling).contains(game.ball.y))
                time += 1
            }
            return game
        }
        for seed in 1...10 {
            for level in [1, 4] {
                XCTAssertTrue(play(level: level, seed: seed) { $0.ball.y + ($0.mac > 465 ? 62 : -62) }.isWon, "nível \(level), semente \(seed)")
            }
            let idle = play(level: 1, seed: seed) { _ in 465 }
            XCTAssertTrue(idle.isOver && !idle.isWon)
        }
    }

    func testRocks() {
        var wins = 0
        for seed in 1...10 {
            var game = Rocks(width: 1540, seed: UInt64(seed))
            game.start()
            var time = 0
            while !game.isOver, game.level < 3, time < 60 * 300 {
                let near = game.rocks.min { hypot($0.at.x - game.ship.x, $0.at.y - game.ship.y) < hypot($1.at.x - game.ship.x, $1.at.y - game.ship.y) }!
                game.face(near.at, dt)
                _ = game.step(dt, thrust: false)
                time += 1
            }
            wins += game.level == 3 ? 1 : 0
            XCTAssertLessThan(time, 60 * 300)
        }
        XCTAssertGreaterThan(wins, 3)

        var idle = Rocks(width: 1540, seed: 1), last: [Rocks.Event] = []
        idle.start()
        for _ in 0..<60 * 1200 where !idle.isOver { idle.turn(0.002); last = idle.step(dt, thrust: true) }
        XCTAssertTrue(idle.isOver)
        XCTAssertEqual(last.last, .over)
    }
}

private final class FakeEnd: GameScene {
    var points = 0
    override var result: Int { points }
}
