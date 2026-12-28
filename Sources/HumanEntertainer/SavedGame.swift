import Foundation

/// O jogo a meio, guardado no Mac para continuar depois de a app fechar.
struct SavedGame: Codable {
    let minigame: String
    /// Os jogos de antes dos aparelhos tinham a forma do ecrã do Mac. Esses já não cabem.
    let aspect: CGFloat
    let recordBefore: Int
    let game: Data

    private static let key = "saved"

    /// Guarda o jogo, ou apaga o que estava guardado se não houver jogo a meio.
    static func save(_ scene: GameScene?) {
        guard let scene, !scene.hasEnded, let name = scene.name, let game = scene.encoded(),
              let data = try? JSONEncoder().encode(SavedGame(minigame: name, aspect: scene.size.width / scene.size.height, recordBefore: scene.recordBefore, game: game))
        else { return UserDefaults.standard.removeObject(forKey: key) }
        UserDefaults.standard.set(data, forKey: key)
    }

    /// Lê o jogo e apaga-o logo: se ele fizesse a app ir abaixo, não o fazia duas vezes.
    static func take() -> GameScene? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        UserDefaults.standard.removeObject(forKey: key)
        guard let saved = try? JSONDecoder().decode(SavedGame.self, from: data), abs(saved.aspect - GameScene.aspect) < 0.001,
              let scene = Minigame(rawValue: saved.minigame)?.scene(aspect: saved.aspect, saved: saved.game) else {
            log("jogo guardado: não o consegui ler")
            return nil
        }
        scene.continueRecord(from: saved.recordBefore)
        return scene
    }
}

extension Minigame {
    fileprivate func scene(aspect: CGFloat, saved: Data) -> GameScene? {
        func load<T: Decodable>() -> T? { try? JSONDecoder().decode(T.self, from: saved) }
        return switch self {
        case .bricks: load().map { BricksScene(aspect: aspect, game: $0) }
        case .space: load().map { SpaceScene(aspect: aspect, game: $0) }
        case .snake: load().map { SnakeScene(aspect: aspect, game: $0) }
        case .blocks: load().map { BlocksScene(aspect: aspect, game: $0) }
        case .flap: load().map { FlapScene(aspect: aspect, game: $0) }
        case .mines: load().map { MinesScene(aspect: aspect, game: $0) }
        case .twos: load().map { TwosScene(aspect: aspect, game: $0) }
        case .paddles: load().map { PaddlesScene(aspect: aspect, game: $0) }
        case .rocks: load().map { RocksScene(aspect: aspect, game: $0) }
        }
    }
}
