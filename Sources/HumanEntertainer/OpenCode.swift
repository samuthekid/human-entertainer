import Foundation

/// As sessões do OpenCode 2, pedidas ao serviço dele neste Mac.
enum OpenCode {
    /// O que o serviço escreve ao abrir. A palavra-passe só vai para esse serviço, e a app não a guarda.
    struct Service: Decodable {
        let url: URL, pid: Int32, password: String
        /// Só se fala com este Mac, mesmo que o ficheiro diga outra coisa.
        var isLocal: Bool { url.scheme == "http" && ["127.0.0.1", "localhost", "::1"].contains(url.host() ?? "") }
    }

    struct Session: Decodable {
        struct Location: Decodable { let directory: String? }
        let id: String, parentID: String?, title: String?, location: Location?
    }

    struct Reply<Value: Decodable>: Decodable { let data: Value }
    /// Dos pedidos só interessa se há algum. O texto deles deita-se fora aqui.
    private struct Ignored: Decodable {}

    /// Sem o serviço aberto, não há sessões. Não se usa `opencode api`, porque abria o serviço.
    static func fetch() throws -> [Agent]? {
        let file = URL.homeDirectory.appending(path: ".local/state/opencode/service.json")
        guard let data = try? Data(contentsOf: file) else { return nil }
        let service = try JSONDecoder().decode(Service.self, from: data)
        guard service.isLocal else { throw Failure(description: "o serviço do opencode não está neste Mac") }
        guard isAlive(service.pid) else { return [] }

        let active = try get([String: Ignored].self, "active", service)
        var sessions: [String: Session] = [:], waiting: Set<String> = []
        for id in active.keys {
            var next: String? = id
            while let id = next, sessions[id] == nil {
                sessions[id] = try get(Session.self, id, service)
                next = sessions[id]?.parentID
            }
            if try !get([Ignored].self, "\(id)/permission", service).isEmpty || !get([Ignored].self, "\(id)/form", service).isEmpty { waiting.insert(id) }
        }
        return agents(active: Set(active.keys), waiting: waiting, sessions: sessions, pid: Int(service.pid))
    }

    /// Um subagente conta como parte da sessão que o abriu. Senão, o jogo pausava sempre que um acabasse.
    static func agents(active: Set<String>, waiting: Set<String>, sessions: [String: Session], pid: Int) -> [Agent] {
        func root(_ id: String) -> String {
            var id = id, seen: Set<String> = []
            while let parent = sessions[id]?.parentID, seen.insert(id).inserted { id = parent }
            return id
        }
        let waiting = Set(waiting.map(root))
        return Set(active.map(root)).sorted().map { id in
            let title = sessions[id]?.title ?? ""
            return Agent(pid: pid, sessionId: "opencode " + id, name: title.isEmpty ? nil : title,
                         cwd: sessions[id]?.location?.directory ?? "OpenCode", status: waiting.contains(id) ? "waiting" : "busy")
        }
    }

    private static let web: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 2
        config.connectionProxyDictionary = [:]
        return URLSession(configuration: config)
    }()

    private static func get<Value: Decodable>(_ type: Value.Type, _ path: String, _ service: Service) throws -> Value {
        var request = URLRequest(url: service.url.appending(path: "api/session/" + path))
        request.setValue("Basic " + Data("opencode:\(service.password)".utf8).base64EncodedString(), forHTTPHeaderField: "Authorization")
        var result: Result<Data, Error> = .failure(Failure(description: "o opencode não respondeu"))
        let done = DispatchSemaphore(value: 0)
        web.dataTask(with: request) { data, response, error in
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            if let data, code == 200 { result = .success(data) } else { result = .failure(Failure(description: "o opencode respondeu \(code), erro \((error as? URLError)?.code.rawValue ?? 0)")) }
            done.signal()
        }.resume()
        done.wait()
        return try JSONDecoder().decode(Reply<Value>.self, from: result.get()).data
    }
}
