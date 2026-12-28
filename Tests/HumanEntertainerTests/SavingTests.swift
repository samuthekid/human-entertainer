import AVFoundation
import XCTest
@testable import HumanEntertainer

final class SavingTests: XCTestCase {
    private var old: [String: Any] = [:]
    private static let keys = ["saved"] + Minigame.allCases.flatMap { ["record.\($0.rawValue)", "history.\($0.rawValue)"] }

    override func setUp() {
        for key in Self.keys {
            old[key] = UserDefaults.standard.object(forKey: key)
            UserDefaults.standard.removeObject(forKey: key)
        }
    }

    override func tearDown() { for key in Self.keys { UserDefaults.standard.set(old[key], forKey: key) } }

    /// Todos os jogos voltam iguais, com o mesmo recorde de partida e em todos os ecrãs.
    func testEveryGameComesBack() throws {
        for minigame in Minigame.allCases {
            let scene = minigame.scene(aspect: GameScene.aspect)
            scene.continueRecord(from: 7)
            scene.action()
            scene.arrow(CGVector(dx: 0, dy: 1))
            for _ in 0..<30 { scene.tick(1 / 60) }
            SavedGame.save(scene)
            let back = try XCTUnwrap(SavedGame.take(), minigame.rawValue)
            XCTAssertTrue(type(of: back) == type(of: scene))
            XCTAssertEqual(back.state, scene.state)
            XCTAssertEqual(back.size, scene.size)
            XCTAssertEqual(back.recordBefore, 7)
            XCTAssertNil(SavedGame.take(), "só volta uma vez")
        }
    }

    /// Depois de guardado e lido, o jogo segue exatamente o mesmo caminho.
    func testSavedGameContinuesTheSame() throws {
        var game = BugHunt(columns: 96, seed: 5)
        game.start()
        for _ in 0..<400 { _ = game.step(1 / 60) }
        var copy = try JSONDecoder().decode(BugHunt.self, from: JSONEncoder().encode(game))
        for _ in 0..<400 { XCTAssertEqual(game.step(1 / 60), copy.step(1 / 60)) }
        XCTAssertEqual(game.things, copy.things)
    }

    func testFinishedOrBrokenGamesDoNotComeBack() {
        let scene = Minigame.flap.scene(aspect: 1.6)
        scene.arrow(CGVector(dx: 0, dy: 1))
        for _ in 0..<600 { scene.tick(1 / 60) }
        XCTAssertTrue(scene.hasEnded)
        SavedGame.save(scene)
        XCTAssertNil(SavedGame.take())
        UserDefaults.standard.set(Data("estragado".utf8), forKey: "saved")
        XCTAssertNil(SavedGame.take())
    }

    /// Um jogo guardado com outra forma já não volta.
    func testGamesWithAnotherShapeDoNotComeBack() {
        let scene = Minigame.snake.scene(aspect: 16 / 9)
        scene.action()
        SavedGame.save(scene)
        XCTAssertNil(SavedGame.take())
    }

    func testTopFive() {
        var history = History()
        let day = Date(timeIntervalSince1970: 0)
        for result in [10, 0, 50, 30, 20, 40, 5, 30] { history.add(result, date: day) }
        XCTAssertEqual(history.top.map(\.result), [50, 40, 30, 30, 20])
        history.add(50, date: nil)
        XCTAssertEqual(history.top.map(\.date), [day, nil, day, day, day], "o mais antigo fica à frente")
    }

    /// É com estes nomes que os recordes e o jogo a meio estão guardados: mudá-los perdia tudo.
    func testNamesInSavedDataStayTheSame() {
        XCTAssertEqual(Set(Minigame.allCases.map(\.rawValue)), ["Bricks", "Bug Hunt", "Snake", "Blocos", "Voa", "Minas", "2048", "Paddles", "Rocks"])
    }

    func testOldRecordEntersTheList() {
        Minigame.snake.save(90)
        Minigame.keepOldRecords()
        Minigame.keepOldRecords()
        XCTAssertEqual(Minigame.snake.history.top, [History.Score(result: 90, date: nil)])
        XCTAssertEqual(Minigame.snake.history.games, 0)
    }

    /// Conta cada jogo uma vez, com o tempo certo, mesmo a mudar de estilo no fim.
    func testGamesAndTimeAreCounted() {
        let sound = Sound.isOn
        Sound.isOn = false
        defer { Sound.isOn = sound }
        let scene = Fake(aspect: 1.6, name: "Snake")
        scene.show(working: 1)
        scene.points = 40
        scene.resume()
        for i in 0...100 { scene.update(1e6 + Double(i) / 10) }
        scene.showEnd("Fim")
        for i in 0...20 { scene.update(1e6 + 11 + Double(i) / 10) }
        let new = Fake(aspect: 1.6, name: "Snake")
        new.points = 40
        new.showEnd("Fim")
        new.inherit(from: scene)
        new.update(2e6)
        new.finish()
        let history = Minigame.snake.history
        XCTAssertEqual(history.games, 1)
        XCTAssertEqual(history.top.map(\.result), [40])
        XCTAssertEqual(history.seconds, 10, accuracy: 0.2)
        XCTAssertEqual(history.secondsWithAgents, history.seconds)
    }

    func testSoundsPlayInEveryStyle() throws {
        for style in Style.allCases {
            for effect in Sound.Effect.allCases {
                let samples = Sound.samples(effect, style)
                XCTAssertLessThan(samples.map(abs).max()!, 0.3)
                XCTAssertGreaterThan(samples.map(abs).max()!, 0.03)
                let player = try AVAudioPlayer(data: Sound.wav(samples))
                XCTAssertEqual(player.duration, Double(samples.count) / 44_100, accuracy: 0.001)
                XCTAssertLessThan(player.duration, 1)
            }
        }
    }
}

private final class Fake: GameScene {
    var points = 0
    override var result: Int { points }
}
