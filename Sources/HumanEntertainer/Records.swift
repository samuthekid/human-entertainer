import Foundation

/// O recorde de cada jogo, guardado só neste Mac. É sempre um número: quanto maior, melhor.
extension Minigame {
    private var key: String { "record.\(rawValue)" }

    var record: Int { UserDefaults.standard.integer(forKey: key) }

    /// Guarda o resultado se for o melhor.
    func save(_ result: Int) {
        if result > record { UserDefaults.standard.set(result, forKey: key) }
    }

    /// O recorde em palavras, ou nada se ainda não houver.
    var recordText: String? { record > 0 ? text(record) : nil }

    /// Um resultado em palavras.
    func text(_ result: Int) -> String {
        switch self {
        case .mines:
            let (mines, seconds) = Mines.read(result)
            return t("{} minas, {} s", mines, seconds)
        case .paddles: return t("nível {}", result)
        default: return "\(result)"
        }
    }
}

/// O que já se jogou de um jogo, guardado só neste Mac.
struct History: Codable, Equatable {
    struct Score: Codable, Equatable {
        let result: Int
        /// Os recordes de antes desta lista não têm data.
        let date: Date?
    }

    var games = 0
    var seconds = 0.0
    var secondsWithAgents = 0.0
    /// Os 5 melhores, do melhor para o pior.
    private(set) var top: [Score] = []

    /// Conta um jogo que acabou. Com o mesmo resultado, o mais antigo fica à frente.
    mutating func add(_ result: Int, date: Date?) {
        guard result > 0 else { return }
        let place = top.firstIndex { $0.result < result } ?? top.count
        top.insert(Score(result: result, date: date), at: place)
        top = Array(top.prefix(5))
    }
}

extension Minigame {
    private var historyKey: String { "history.\(rawValue)" }

    var history: History {
        get {
            UserDefaults.standard.data(forKey: historyKey).flatMap { try? JSONDecoder().decode(History.self, from: $0) } ?? History()
        }
        nonmutating set { UserDefaults.standard.set(try? JSONEncoder().encode(newValue), forKey: historyKey) }
    }

    /// Ao abrir a app: um recorde de antes de haver lista entra nela, sem data.
    static func keepOldRecords() {
        for game in allCases where game.record > 0 && UserDefaults.standard.data(forKey: game.historyKey) == nil {
            game.history.add(game.record, date: nil)
        }
    }
}

extension Mines {
    /// Mais minas é melhor. Com as mesmas minas, conta o tempo.
    static func result(mines: Int, seconds: Int) -> Int { mines * 100_000 + 99_999 - min(max(seconds, 0), 99_999) }
    static func read(_ result: Int) -> (mines: Int, seconds: Int) { (result / 100_000, 99_999 - result % 100_000) }
}
