import Foundation

/// O Codex avisa a app por hooks: pequenos comandos que ele corre quando muda de estado.
/// Só se escrevem no `hooks.json` dele quando o utilizador liga isto no menu.
struct Codex {
    var home = URL.homeDirectory
    /// No modo "Approve for me", o Codex decide sozinho em poucos segundos, e os hooks não dizem quem decide.
    /// Por isso, um pedido só conta como "à espera de ti" ao fim deste tempo. Medido: cerca de 4 s.
    var patience: TimeInterval = 8

    private var folder: URL { home.appending(path: "Library/Application Support/Human Entertainer") }
    var script: URL { folder.appending(path: "codex-hook") }
    var states: URL { folder.appending(path: "codex") }
    /// Quem gere os ficheiros de configuração pode ter aqui um atalho: escreve-se no ficheiro verdadeiro.
    var config: URL { home.appending(path: ".codex/hooks.json").resolvingSymlinksInPath() }
    var isInstalled: Bool { FileManager.default.fileExists(atPath: home.appending(path: ".codex").path) }

    private static let command = #""$HOME/Library/Application Support/Human Entertainer/codex-hook""#
    private static let asks = "^request_(user_input|permissions)$"
    /// Não há um hook para "autorizado": o estado muda no pedido seguinte ao modelo.
    private static let events: [(event: String, matcher: String?, state: String)] = [
        ("UserPromptSubmit", nil, "busy"), ("PreModelRequest", nil, "busy"),
        ("PermissionRequest", nil, "waiting"),
        // As perguntas, e os pedidos de acesso à internet ou a pastas, são ferramentas do Codex.
        ("PreToolUse", asks, "waiting"), ("PostToolUse", asks, "busy"),
        // Esta pergunta não pára o Codex: ele acaba, e a pergunta fica aberta.
        ("PreToolUse", "^request_user_input_async$", "ask"),
        ("Stop", nil, "stop"), ("Interrupt", nil, "end"), ("SessionEnd", nil, "end"),
    ]

    /// Guarda só o estado, o processo e a pasta. Do que o Codex manda (que traz a conversa), nada mais fica.
    static let hook = #"""
        #!/bin/sh
        # Human Entertainer: diz à app se o Codex trabalha ou espera. Não escreve nada para o Codex e nunca o trava.
        umask 077
        dir="$HOME/Library/Application Support/Human Entertainer/codex"
        input=$(cat)
        get() { v=$(printf '%s' "$input" | /usr/bin/plutil -extract "$1" raw -o - - 2>/dev/null) && printf '%s' "$v"; }
        id=$(get session_id)
        case $id in '' | *[!A-Za-z0-9_-]*) exit 0 ;; esac
        file="$dir/$id" asked="$dir/.$id.asked" state=$1 event=$(get hook_event_name)
        if [ "$state" = ask ]; then mkdir -p "$dir" && : >"$asked"; exit 0; fi
        if [ "$event" = UserPromptSubmit ]; then rm -f "$asked"; fi
        # Acabou com uma pergunta aberta: espera por ti até ao próximo pedido.
        if [ "$state" = stop ]; then if [ -f "$asked" ]; then state=waiting; else state=end; fi; fi
        if [ "$state" = end ]; then rm -f "$file" "$asked"; exit 0; fi
        # Um subagente não acorda uma sessão que já acabou.
        if [ "$state" = busy ] && [ ! -f "$file" ] && [ -n "$(get agent_id)" ]; then exit 0; fi
        pid=$PPID
        while [ "${pid:-0}" -gt 1 ]; do
            name=$(ps -o comm= -p "$pid")
            case ${name##*/} in [Cc]odex*) break ;; esac
            pid=$(ps -o ppid= -p "$pid" | tr -d ' ')
        done
        mkdir -p "$dir" && printf '%s\n%s\n%s' "$state" "${pid:-0}" "$(get cwd)" >"$dir/.$id.$$" && mv -f "$dir/.$id.$$" "$file"
        exit 0

        """#

    // MARK: Ligar e desligar

    var isLinked: Bool { (try? read()).map { Self.without($0).removed } ?? false }

    func link() throws {
        // Lê primeiro: se o ficheiro não se entender, não se toca em nada.
        let new = Self.with(try read())
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(Self.hook.utf8).write(to: script, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: script.path)
        try write(new)
    }

    func unlink() throws {
        let rest = Self.without(try read()).rest
        if rest.isEmpty { try? FileManager.default.removeItem(at: config) } else { try write(rest) }
        try? FileManager.default.removeItem(at: script)
        try? FileManager.default.removeItem(at: states)
    }

    private func read() throws -> [String: Any] {
        guard FileManager.default.fileExists(atPath: config.path) else { return [:] }
        guard let root = try JSONSerialization.jsonObject(with: Data(contentsOf: config)) as? [String: Any],
              root["hooks"] == nil || root["hooks"] is [String: [[String: Any]]] else { throw Failure(description: "não entendo o hooks.json do codex") }
        return root
    }

    private func write(_ root: [String: Any]) throws {
        try JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]).write(to: config, options: .atomic)
    }

    /// Os nossos hooks vão para o fim, para a aprovação dos outros continuar a valer.
    static func with(_ root: [String: Any]) -> [String: Any] {
        var root = without(root).rest
        var hooks = root["hooks"] as? [String: [[String: Any]]] ?? [:]
        for (event, matcher, state) in events {
            var group: [String: Any] = ["hooks": [["type": "command", "command": "\(command) \(state)", "timeout": 3] as [String: Any]]]
            if let matcher { group["matcher"] = matcher }
            hooks[event, default: []].append(group)
        }
        root["hooks"] = hooks
        return root
    }

    static func without(_ root: [String: Any]) -> (rest: [String: Any], removed: Bool) {
        guard let hooks = root["hooks"] as? [String: [[String: Any]]] else { return (root, false) }
        func isOurs(_ group: [String: Any]) -> Bool {
            (group["hooks"] as? [[String: Any]])?.contains { ($0["command"] as? String)?.hasPrefix(command) == true } ?? false
        }
        guard hooks.values.joined().contains(where: isOurs) else { return (root, false) }
        var root = root
        let rest = hooks.mapValues { $0.filter { !isOurs($0) } }.filter { !$0.value.isEmpty }
        root["hooks"] = rest.isEmpty ? nil : rest
        return (root, true)
    }

    // MARK: Estados

    func fetch() throws -> [Agent]? {
        guard FileManager.default.fileExists(atPath: script.path) else { return nil }
        let files = (try? FileManager.default.contentsOfDirectory(at: states, includingPropertiesForKeys: [.contentModificationDateKey], options: .skipsHiddenFiles)) ?? []
        return files.compactMap { file in
            // Entre a lista e a leitura, a sessão pode ter acabado.
            guard let text = try? String(contentsOf: file, encoding: .utf8) else { return nil }
            let parts = text.split(separator: "\n", maxSplits: 2, omittingEmptySubsequences: false).map(String.init)
            guard parts.count == 3, let pid = Int32(parts[1]) else { return nil }
            let date = (try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            // Se o Codex foi abaixo, ninguém apagou o ficheiro. Sem saber o processo, valem 2 horas.
            guard pid > 1 ? isAlive(pid) : date.timeIntervalSinceNow > -7200 else {
                try? FileManager.default.removeItem(at: file)
                return nil
            }
            let status = parts[0] == "waiting" && date.timeIntervalSinceNow > -patience ? "busy" : parts[0]
            return Agent(pid: Int(pid), sessionId: "codex " + file.lastPathComponent, name: nil, cwd: parts[2].isEmpty ? "Codex" : parts[2], status: status)
        }
    }
}
