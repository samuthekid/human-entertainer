import Foundation

/// Quando é que o jogo pausa sozinho por causa dos agentes. Os conjuntos têm os `id` de quem está a trabalhar.
enum AutoPause: String, CaseIterable {
    case one, all

    static var current = AutoPause(rawValue: UserDefaults.standard.string(forKey: "autoPause") ?? "") ?? .one {
        didSet { UserDefaults.standard.set(current.rawValue, forKey: "autoPause") }
    }

    var title: String { self == .one ? t("Quando um agente pára") : t("Quando todos os agentes param") }

    /// Quem abre o jogo sem agentes a trabalhar pode jogar à vontade.
    func pauses(before: Set<String>, now: Set<String>) -> Bool {
        self == .one ? !before.isSubset(of: now) : now.isEmpty && !before.isEmpty
    }

    /// O jogo só volta com quem parou, para não tapar o ecrã a meio de uma resposta por causa de outro agente.
    /// Se já não havia ninguém a trabalhar, volta com qualquer um.
    static func returns(before: Set<String>, now: Set<String>, stopped: Set<String>) -> Bool {
        let started = now.subtracting(before)
        return !started.isEmpty && (before.isEmpty || !started.isDisjoint(with: stopped))
    }
}
