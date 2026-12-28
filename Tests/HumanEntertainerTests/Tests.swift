import XCTest
@testable import HumanEntertainer

final class Tests: XCTestCase {
    private func agent(_ id: String, _ status: String?) -> Agent {
        Agent(pid: 1, sessionId: id, name: nil, cwd: "/tmp/x", status: status)
    }

    func testFinishedAgents() {
        let before = ["a", "b", "c", "d"].map { agent($0, "busy") } + [agent("e", "idle")]
        // a continua, b acabou, c espera, d foi abaixo, e já estava parado.
        let after = [agent("a", "busy"), agent("b", "idle"), agent("c", "waiting"), agent("e", "idle")]
        XCTAssertEqual(AgentMonitor.finished(before: before, after: after).map(\.id), ["b", "c", "d"])
    }

    /// A lista da pausa: quem espera primeiro, e o tempo recomeça quando o estado muda.
    func testAgentRows() {
        let start = Date(timeIntervalSince1970: 0)
        var since = AgentMonitor.since([:], [agent("a", "busy"), agent("b", "busy"), agent("c", "idle")], now: start)
        let later = [agent("a", "busy"), agent("b", "waiting"), agent("c", "idle"), agent("d", "busy")]
        since = AgentMonitor.since(since, later, now: start + 4000)
        XCTAssertEqual(AgentMonitor.rows(later, since: since, now: start + 4030), [
            .init(name: "x", time: "30 s", isWaiting: true), .init(name: "x", time: "1 h 7 min", isWaiting: false), .init(name: "x", time: "30 s", isWaiting: false),
        ])
        XCTAssertEqual(since.count, 4, "os que já não existem saem")
    }

    func testDecodesClaudeOutput() throws {
        let json = #"[{"pid":1,"cwd":"/a/b","kind":"interactive","startedAt":1,"status":"busy"},{"id":"x","cwd":"/a","kind":"background","startedAt":1,"state":"done"}]"#
        let agents = try JSONDecoder().decode([Agent].self, from: Data(json.utf8))
        XCTAssertEqual(agents.map(\.isWorking), [true, false])
        XCTAssertEqual(agents[0].title, "b")
    }

    /// Uma raquete que segue a bola joga vários níveis: a bola nunca sai do campo nem fica presa.
    func testAutoplayClearsLevels() {
        var game = Bricks(width: 1540)
        var seconds: CGFloat = 0
        while game.level < 4 && seconds < 3600 {
            game.launch()
            game.movePaddle(to: game.ball.x + 70 * sin(seconds * 3))
            _ = game.step(1 / 60)
            seconds += 1 / 60
            XCTAssertTrue((0...game.width).contains(game.ball.x) && game.ball.y <= Bricks.ceiling)
        }
        XCTAssertEqual(game.level, 4)
        XCTAssertEqual(game.lives, 3)
    }

    func testLosesAfterThreeBalls() {
        var game = Bricks(width: 1540)
        var events: [Bricks.Event] = []
        for _ in 0..<20_000 where !game.isOver {
            game.launch()
            game.movePaddle(to: game.ball.x < 770 ? 1540 : 0)
            events += game.step(1 / 60)
        }
        XCTAssertTrue(game.isOver)
        XCTAssertEqual(events.filter { $0 == .lost }.count, 2)
        XCTAssertEqual(events.last, .over)
    }

    func testSpritesAreRectangular() {
        for sprite in Sprite.allCases {
            XCTAssertEqual(Set(sprite.frames.flatMap { $0.map(\.count) }).count, 1, "\(sprite)")
            XCTAssertEqual(Set(sprite.frames.map(\.count)).count, 1, "\(sprite)")
        }
    }

    /// Experimenta subir, descer ou ficar numa cópia do jogo, e escolhe o que não a faz bater.
    private func play(_ game: inout BugHunt, ticks: Int, watch: (BugHunt) -> Void = { _ in }) {
        let dt = 0.0501, level = game.level
        for _ in 0..<ticks where !game.isOver && game.level == level {
            let y = game.ship.y
            let aim = (game.enemies.filter { $0.x > 14 }.min { $0.x < $1.x }).map { $0.y + $0.height / 2 - 3 } ?? 23
            var best = (score: Int.min, move: 0)
            for move in [0, 1, -1, 2, -2] {
                var copy = game, safe = 0
                while safe < 20, copy.lives == game.lives, copy.level == level {
                    copy.moveShip(x: 9, y: copy.ship.y + 3 + (safe < 8 ? move : 0))
                    _ = copy.step(dt)
                    safe += 1
                }
                let score = (copy.lives < game.lives ? safe : 20) * 100 - abs(y + move * 6 - aim)
                if score > best.score { best = (score, move) }
            }
            game.moveShip(x: 9, y: y + 3 + best.move)
            _ = game.step(dt)
            watch(game)
        }
    }

    /// Cada um dos seis níveis, com o seu chefe, pode ser ganho.
    func testEveryBossAppearsAndCanBeBeaten() {
        XCTAssertEqual(Set(BugHunt.bosses).count, 6)
        for level in 1...6 {
            var game = BugHunt(columns: 96, level: level, seed: 2)
            var seen: Set<Sprite> = []
            game.start()
            play(&game, ticks: 4000) { seen.formUnion($0.enemies.map(\.sprite)) }
            XCTAssertTrue(seen.contains(BugHunt.bosses[level - 1]))
            XCTAssertEqual(game.level, level + 1)
        }
    }

    /// As naves andam no máximo 3 pixéis por passo e nunca saem do ecrã em altura.
    func testMovementIsMechanical() {
        for level in 1...6 {
            var game = BugHunt(columns: 96, level: level, seed: 3)
            game.start()
            var before: [Int: BugHunt.Thing] = [:], ticks = 0
            play(&game, ticks: 500) { game in
                guard game.ticks == ticks + 1 else { ticks = game.ticks; before = [:]; return }
                ticks = game.ticks
                for e in game.enemies {
                    XCTAssertTrue(e.y >= 0 && e.y + e.height <= BugHunt.rows, "\(e.sprite)")
                    if let old = before[e.id] { XCTAssertTrue(abs(e.x - old.x) <= 3 && abs(e.y - old.y) <= 1, "\(e.sprite)") }
                }
                before = Dictionary(uniqueKeysWithValues: game.enemies.map { ($0.id, $0) })
            }
        }
    }

    func testBugHuntIdleShipLoses() {
        var game = BugHunt(columns: 96, seed: 1)
        XCTAssertEqual(game.step(1), [])
        game.start()
        var events: [BugHunt.Event] = []
        for _ in 0..<(60 * 600) where !game.isOver { events += game.step(1 / 60) }
        XCTAssertTrue(game.isOver)
        XCTAssertGreaterThanOrEqual(events.filter { $0 == .hurt }.count, 2)
        XCTAssertEqual(events.last, .over)
    }

    func testLaserClearsTheRow() {
        var game = BugHunt(columns: 96, seed: 1)
        game.start()
        while game.enemies.isEmpty { _ = game.step(1 / 60) }
        for _ in 0..<20 { _ = game.step(1 / 60) }
        game.moveShip(x: 9, y: game.enemies[0].y + 2)
        let target = game.enemies[0].id
        XCTAssertEqual(game.fireLaser().first, .laser)
        XCTAssertFalse(game.enemies.contains { $0.id == target })
        XCTAssertEqual(game.lasers, 2)
        _ = game.fireLaser(); _ = game.fireLaser()
        XCTAssertEqual(game.fireLaser(), [])
    }

    func testEachTileIsClickableOnlyInsideItself() {
        var chosen: [Minigame] = []
        var styles: [Style] = []
        var others: [String] = []
        let home = HomeScene(aspect: 1.54, change: { styles.append($0) }, results: { others.append("resultados") }, sound: { others.append("som") }) { chosen.append($0) }
        for tile in home.buttons {
            XCTAssertEqual(home.buttons.filter { $0.hits(tile.position) }.count, 1)
            home.buttons.first { $0.hits(tile.position) }?.action()
        }
        XCTAssertEqual(chosen, Minigame.allCases)
        XCTAssertEqual(styles, Style.allCases)
        XCTAssertEqual(others, ["resultados", "som"])
        XCTAssertFalse(home.buttons.contains { $0.hits(CGPoint(x: 10, y: 10)) })
    }

    /// Ao ligar e desligar ecrãs, o jogo fica no seu, ou passa para um que exista.
    func testGameFollowsTheScreens() {
        let mac = Display(id: 1, frame: NSRect(x: 0, y: 0, width: 1512, height: 982)), big = Display(id: 2, frame: NSRect(x: 1512, y: 0, width: 2560, height: 1440))
        let onBig = NSPoint(x: 2000, y: 100), lost = NSPoint(x: -50, y: -50)
        XCTAssertEqual(mac.now(in: [mac, big], mouse: onBig), mac, "ligar outro ecrã não mexe no jogo")
        XCTAssertEqual(big.now(in: [mac], mouse: lost), mac, "o ecrã do jogo desligou-se")
        let moved = Display(id: 2, frame: NSRect(x: 0, y: 0, width: 1920, height: 1080))
        XCTAssertEqual(big.now(in: [moved, mac], mouse: lost), moved, "o mesmo ecrã com outro tamanho")
        let third = Display(id: 3, frame: NSRect(x: 1512, y: 0, width: 1920, height: 1080))
        XCTAssertEqual(big.now(in: [mac, third], mouse: onBig), third, "vai para o ecrã do rato")
        XCTAssertNil(mac.now(in: [], mouse: lost))
    }

    /// Com um agente parado, o jogo pausa logo ou espera que parem todos. Só volta com quem parou.
    func testAutoPause() {
        XCTAssertTrue(AutoPause.one.pauses(before: ["a", "b"], now: ["b"]))
        XCTAssertFalse(AutoPause.all.pauses(before: ["a", "b"], now: ["b"]))
        for mode in AutoPause.allCases {
            XCTAssertTrue(mode.pauses(before: ["a"], now: []))
            XCTAssertFalse(mode.pauses(before: [], now: []), "sem agentes joga-se à vontade")
            XCTAssertFalse(mode.pauses(before: ["a"], now: ["a", "b"]))
        }
        XCTAssertFalse(AutoPause.returns(before: ["b"], now: ["b"], stopped: ["a"]))
        XCTAssertFalse(AutoPause.returns(before: ["b"], now: ["b", "c"], stopped: ["a"]), "outro agente não interrompe a resposta")
        XCTAssertTrue(AutoPause.returns(before: ["b"], now: ["a", "b"], stopped: ["a"]))
        XCTAssertTrue(AutoPause.returns(before: [], now: ["c"], stopped: ["a"]))
    }

    /// Em qualquer ecrã do Mac, o jogo tem a mesma forma, cabe todo e não fica pequeno.
    func testDevicesFitEveryScreen() {
        for size in [CGSize(width: 1512, height: 982), CGSize(width: 2560, height: 1080), CGSize(width: 3008, height: 1692), CGSize(width: 1080, height: 1920)] {
            for style in Style.allCases {
                let game = Device.gameFrame(in: size, style, .big)
                XCTAssertGreaterThan(game.width, size.width * 0.35)
                for place in Place.allCases {
                    let game = Device.gameFrame(in: size, style, place)
                    XCTAssertEqual(game.width / game.height, GameScene.aspect)
                    XCTAssertTrue(place.area(in: size).contains(game), "\(style) em \(size), \(place)")
                }
            }
        }
    }

    /// Vai à comida só com setas.
    private func feed(_ game: inout Snake, until eaten: Int) {
        for _ in 0..<20_000 where game.eaten < eaten && !game.isOver {
            let head = game.body[0], d = game.direction
            var want = game.food.x != head.x ? Snake.Cell(x: (game.food.x - head.x).signum(), y: 0) : Snake.Cell(x: 0, y: (game.food.y - head.y).signum())
            if want == Snake.Cell(x: -d.x, y: -d.y) { want = Snake.Cell(x: d.y, y: d.x) }
            game.turn(want)
            _ = game.step(1 / 60)
        }
    }

    func testSnakeEatsAndGrows() {
        var game = Snake(columns: 37, rows: 21, seed: 1)
        game.start()
        feed(&game, until: 5)
        XCTAssertEqual(game.eaten, 5)
        XCTAssertEqual(game.body.count, 9)
    }

    func testSnakeArrows() {
        var game = Snake(columns: 37, rows: 21, seed: 1)
        XCTAssertEqual(game.step(1), [])
        game.start()
        game.turn(Snake.Cell(x: -1, y: 0))
        _ = game.step(0.13)
        XCTAssertEqual(game.direction, Snake.Cell(x: 1, y: 0), "não pode voltar para trás")
        // Duas curvas rápidas no mesmo passo ficam as duas guardadas.
        game.turn(Snake.Cell(x: 0, y: 1))
        game.turn(Snake.Cell(x: -1, y: 0))
        _ = game.step(0.13)
        XCTAssertEqual(game.direction, Snake.Cell(x: 0, y: 1))
        _ = game.step(0.13)
        XCTAssertEqual(game.direction, Snake.Cell(x: -1, y: 0))
        // Atravessa a parede.
        for _ in 0..<20 { _ = game.step(0.13) }
        XCTAssertFalse(game.isOver)
        XCTAssertGreaterThan(game.body[0].x, 20)
    }

    func testSnakeDiesOnItself() {
        var game = Snake(columns: 37, rows: 21, seed: 1)
        game.start()
        feed(&game, until: 5)
        var events: [Snake.Event] = []
        for d in [(0, 1), (1, 0), (0, -1), (-1, 0), (0, 1), (1, 0), (0, -1), (-1, 0)] where !game.isOver {
            game.turn(Snake.Cell(x: d.0, y: d.1))
            events += game.step(0.13)
        }
        XCTAssertTrue(game.isOver)
        XCTAssertEqual(events.last, .over)
    }

    /// Entre dois passos o caminho é contínuo: cada nave começa onde acabou o passo anterior.
    func testBugHuntMovesSmoothly() {
        var game = BugHunt(columns: 96, seed: 1), before: [Int: BugHunt.Thing] = [:], checked = 0
        game.start()
        for _ in 0..<400 where !game.isOver {
            _ = game.step(0.05)
            XCTAssertTrue((0...1).contains(game.progress))
            for thing in game.things {
                guard let old = before[thing.id] else { continue }
                XCTAssertTrue(thing.fromX == old.x && thing.fromY == old.y)
                checked += 1
            }
            before = Dictionary(uniqueKeysWithValues: game.things.map { ($0.id, $0) })
        }
        XCTAssertGreaterThan(checked, 100)
    }
}
