import Foundation

/// Uma sessão de um agente, como `claude agents --json` a descreve. As outras fontes usam os mesmos estados.
struct Agent: Decodable, Equatable {
    let pid: Int?
    let sessionId: String?
    let name: String?
    let cwd: String
    let status: String?
    var waitingFor: String?

    var id: String { sessionId ?? "\(pid ?? 0)" }
    /// O agente e o estado dele. Muda quando o estado muda.
    var moment: String { "\(id) \(status ?? "")" }
    var isWorking: Bool { status == "busy" }
    var isWaiting: Bool { status == "waiting" }
    var summary: String { "\(pid ?? 0)=\(status ?? "sem estado")" + (waitingFor.map { " (\($0))" } ?? "") }
    var title: String { name ?? URL(fileURLWithPath: cwd).lastPathComponent }
}

struct Failure: Error, CustomStringConvertible { let description: String }

func isAlive(_ pid: Int32) -> Bool { kill(pid, 0) == 0 || errno == EPERM }

/// Pergunta a cada ferramenta, de tempos a tempos, que agentes estão a trabalhar.
/// Um processo que vai abaixo sai da lista, por isso conta logo como parado.
final class AgentMonitor {
    private(set) var agents: [Agent] = []
    private(set) var failed = false
    /// Chamado no main thread, com os agentes que deixaram de trabalhar desde a última vez.
    var onUpdate: (([Agent]) -> Void)?

    /// Desde quando cada agente está como está. Nem todas as ferramentas o dizem, por isso conta desde que a app o viu.
    private var since: [String: Date] = [:]

    var working: [Agent] { agents.filter(\.isWorking) }

    static func text(working count: Int) -> String { count == 1 ? t("1 agente a trabalhar") : t("{} agentes a trabalhar", count) }

    private let queue = DispatchQueue(label: "agents")
    private var timer: Timer?
    private var polling = false
    /// Cada ferramenta que a app sabe ver. `nil` quer dizer que não está instalada, ou não está ligada.
    static let sources: [(name: String, fetch: () throws -> [Agent]?)] = [
        ("claude", fetchClaude), ("opencode", OpenCode.fetch), ("codex", Codex().fetch),
    ]
    /// A última resposta de cada uma, e as falhas seguidas: se uma falhar, as outras continuam.
    private var latest: [String: [Agent]] = [:], failures: [String: Int] = [:]

    func start(every interval: TimeInterval) {
        log("agentes: ver a cada \(Int(interval)) s")
        timer?.invalidate()
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in self?.poll() }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        poll()
    }

    func poll() {
        guard !polling else { return }
        polling = true
        queue.async {
            let start = Date()
            let results = Self.sources.map { source in (source.name, Result { try source.fetch() }) }
            let elapsed = Date().timeIntervalSince(start)
            if elapsed > 1 { log("agentes: a resposta demorou \(Int(elapsed * 1000)) ms") }
            DispatchQueue.main.async {
                self.polling = false
                self.apply(results)
            }
        }
    }

    func apply(_ results: [(name: String, outcome: Result<[Agent]?, Error>)]) {
        var finished: [Agent] = []
        for (name, outcome) in results {
            switch outcome {
            case .success(let new):
                if failures[name, default: 0] > 0 { log("agentes: o \(name) voltou a responder") }
                failures[name] = 0
                finished += Self.finished(before: latest[name] ?? [], after: new ?? [])
                latest[name] = new
            case .failure(let error):
                // Uma falha isolada não pausa o jogo. Três seguidas contam como "sem agentes".
                failures[name, default: 0] += 1
                // Os erros a ler JSON podem trazer texto da resposta, por isso só se regista o tipo.
                log("agentes: \(name), falha \(failures[name]!): \((error as? Failure)?.description ?? "\(type(of: error))")")
                if failures[name]! >= 3 { latest[name] = [] }
            }
        }
        let result = results.flatMap { latest[$0.name] ?? [] }
        failed = result.isEmpty && (failures.values.contains { $0 >= 3 } || latest.isEmpty)
        if agents.map(\.summary) != result.map(\.summary) {
            log("agentes: \(result.isEmpty ? "nenhum" : result.map(\.summary).joined(separator: ", "))")
        }
        if !finished.isEmpty { log("agentes: acabaram \(finished.map { "\($0.pid ?? 0)" }.joined(separator: ", "))") }
        agents = result
        since = Self.since(since, result, now: Date())
        onUpdate?(finished)
    }

    static func since(_ old: [String: Date], _ agents: [Agent], now: Date) -> [String: Date] {
        Dictionary(agents.map { ($0.moment, old[$0.moment] ?? now) }, uniquingKeysWith: min)
    }

    /// Uma linha da lista do menu de pausa.
    struct Row: Equatable { let name: String, time: String, isWaiting: Bool }

    var rows: [Row] { Self.rows(agents, since: since, now: Date()) }

    /// Primeiro quem espera por ti, e dentro de cada grupo quem está assim há mais tempo.
    static func rows(_ agents: [Agent], since: [String: Date], now: Date) -> [Row] {
        func time(_ a: Agent) -> Double { max(0, now.timeIntervalSince(since[a.moment] ?? now)) }
        return agents.filter { $0.isWorking || $0.isWaiting }
            .sorted { ($0.isWaiting ? 1 : 0, time($0)) > ($1.isWaiting ? 1 : 0, time($1)) }
            .map { Row(name: $0.title, time: time($0) < 60 ? "\(Int(time($0))) s" : ResultsScene.duration(time($0)), isWaiting: $0.isWaiting) }
    }

    static func finished(before: [Agent], after: [Agent]) -> [Agent] {
        before.filter(\.isWorking).compactMap { old in
            guard let new = after.first(where: { $0.id == old.id }) else { return old }
            return new.isWorking ? nil : new
        }
    }

    /// O comando `claude` do terminal ou, sem ele, o que vem dentro do Claude Desktop.
    static func claude(home: URL = .homeDirectory, shared: [String] = ["/opt/homebrew/bin/claude", "/usr/local/bin/claude"]) -> URL? {
        let files = FileManager.default
        // Uma app aberta pelo Finder não recebe o PATH da shell.
        let usual = [home.path + "/.local/bin/claude"] + shared
        if let path = usual.first(where: files.isExecutableFile) { return URL(fileURLWithPath: path) }
        func inside(_ folder: URL) -> [URL] { (try? files.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [] }
        return inside(home.appending(path: "Library/Application Support/Claude/claude-code"))
            .sorted { $0.lastPathComponent.compare($1.lastPathComponent, options: .numeric) == .orderedDescending }
            .flatMap { [$0] + inside($0) }
            .map { $0.appending(path: "claude.app/Contents/MacOS/claude") }
            .first { files.isExecutableFile(atPath: $0.path) }
    }

    private static func fetchClaude() throws -> [Agent]? {
        guard let path = claude() else { return nil }
        let process = Process(), output = Pipe()
        process.executableURL = path
        process.arguments = ["agents", "--json"]
        process.currentDirectoryURL = FileManager.default.temporaryDirectory
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        try process.run()
        let kill = DispatchWorkItem { process.terminate() }
        DispatchQueue.global().asyncAfter(deadline: .now() + 4, execute: kill)
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        kill.cancel()
        guard process.terminationStatus == 0 else {
            throw Failure(description: "o claude terminou com o código \(process.terminationStatus)")
        }
        return try JSONDecoder().decode([Agent].self, from: data)
    }
}
