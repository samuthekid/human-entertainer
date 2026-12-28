import XCTest
@testable import HumanEntertainer

final class SourcesTests: XCTestCase {
    private var home: URL!
    override func setUpWithError() throws {
        home = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: home.appending(path: ".codex"), withIntermediateDirectories: true)
    }
    override func tearDownWithError() throws { try FileManager.default.removeItem(at: home) }

    private func agent(_ id: String, _ status: String = "busy") -> Agent { Agent(pid: 1, sessionId: id, name: nil, cwd: "/x", status: status) }

    /// Se uma ferramenta falhar, os agentes das outras continuam, e ninguém "acaba" por isso.
    func testOneSourceFailing() {
        let monitor = AgentMonitor()
        var finished: [String] = []
        monitor.onUpdate = { finished += $0.map(\.id) }
        monitor.apply([("a", .success([agent("1")])), ("b", .success([agent("2")])), ("c", .success(nil))])
        for i in 1...3 {
            monitor.apply([("a", .success([agent("1")])), ("b", .failure(Failure(description: "x"))), ("c", .success(nil))])
            XCTAssertEqual(monitor.agents.map(\.id), i < 3 ? ["1", "2"] : ["1"])
        }
        XCTAssertFalse(monitor.failed)
        XCTAssertEqual(finished, [])
        monitor.apply([("a", .success([])), ("b", .success([agent("2", "waiting")])), ("c", .success(nil))])
        XCTAssertEqual(finished, ["1"])
        let none = AgentMonitor()
        none.apply([("a", .success(nil))])
        XCTAssertTrue(none.failed, "nada instalado")
        none.apply([("a", .success([]))])
        XCTAssertFalse(none.failed)
    }

    func testClaudeInsideDesktop() throws {
        for version in ["2.1.99/ab", "2.1.358/cd", "2.1.400"] {
            let folder = home.appending(path: "Library/Application Support/Claude/claude-code/\(version)/claude.app/Contents/MacOS")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            if version != "2.1.400" { FileManager.default.createFile(atPath: folder.path + "/claude", contents: nil, attributes: [.posixPermissions: 0o755]) }
        }
        let found = try XCTUnwrap(AgentMonitor.claude(home: home, shared: [])).path
        XCTAssertTrue(found.contains("2.1.358/cd"), found)
    }

    func testOpenCodeSubagents() throws {
        let json = #"[{"id":"a","title":"T","location":{"directory":"/p"}},{"id":"b","parentID":"a"},{"id":"c","parentID":"b"},{"id":"d","title":"","location":{"directory":"/q"}}]"#
        let sessions = try JSONDecoder().decode([OpenCode.Session].self, from: Data(json.utf8))
        let agents = OpenCode.agents(active: ["b", "c", "d"], waiting: ["c"], sessions: Dictionary(uniqueKeysWithValues: sessions.map { ($0.id, $0) }), pid: 1)
        XCTAssertEqual(agents.map(\.title), ["T", "q"])
        XCTAssertEqual(agents.map(\.isWaiting), [true, false])
        for (url, local) in [("http://127.0.0.1:1", true), ("http://example.com", false), ("http://127.0.0.1.example.com", false)] {
            XCTAssertEqual(OpenCode.Service(url: URL(string: url)!, pid: 1, password: "").isLocal, local, url)
        }
    }

    func testCodexKeepsOtherHooks() throws {
        let codex = Codex(home: home)
        XCTAssertNil(try codex.fetch())
        try codex.link()
        XCTAssertTrue(codex.isLinked)
        try codex.unlink()
        XCTAssertFalse(FileManager.default.fileExists(atPath: codex.config.path), "só tinha os nossos")

        let before = #"{"description":"x","hooks":{"Stop":[{"hooks":[{"type":"command","command":"other"}]}]}}"#
        try Data(before.utf8).write(to: codex.config)
        try codex.link()
        try codex.link()
        let root = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: codex.config)) as? [String: Any])
        let stop = try XCTUnwrap((root["hooks"] as? [String: [[String: Any]]])?["Stop"])
        XCTAssertEqual(stop.count, 2, "ligar duas vezes não repete")
        XCTAssertEqual((stop[0]["hooks"] as? [[String: Any]])?[0]["command"] as? String, "other", "os outros ficam primeiro")
        try codex.unlink()
        let after = try JSONSerialization.jsonObject(with: Data(contentsOf: codex.config)) as? NSDictionary
        XCTAssertEqual(after, try JSONSerialization.jsonObject(with: Data(before.utf8)) as? NSDictionary)

        try Data("{ partido".utf8).write(to: codex.config)
        XCTAssertThrowsError(try codex.link())
        XCTAssertEqual(try String(contentsOf: codex.config, encoding: .utf8), "{ partido")
    }

    /// Corre os comandos do `hooks.json` como o Codex: pela shell, com o JSON na entrada.
    func testCodexHooks() throws {
        let codex = Codex(home: home, patience: 0)
        try codex.link()
        let root = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: codex.config)) as? [String: Any])
        let hooks = try XCTUnwrap(root["hooks"] as? [String: [[String: Any]]])
        func fire(_ event: String, group: Int = 0, id: String = "s-1", extra: String = "") throws -> [String] {
            let command = try XCTUnwrap((hooks[event]?[group]["hooks"] as? [[String: Any]])?[0]["command"] as? String)
            let process = Process(), input = Pipe(), output = Pipe()
            process.executableURL = URL(fileURLWithPath: "/bin/sh")
            process.arguments = ["-c", command]
            process.environment = ["HOME": home.path, "PATH": "/usr/bin:/bin"]
            (process.standardInput, process.standardOutput, process.standardError) = (input, output, output)
            try process.run()
            input.fileHandleForWriting.write(Data(#"{"session_id":"\#(id)","transcript_path":null,"hook_event_name":"\#(event)","cwd":"/a/projeto é","prompt":"SEGREDO \"session_id\":\"x\""\#(extra)}"#.utf8))
            try input.fileHandleForWriting.close()
            XCTAssertEqual(output.fileHandleForReading.readDataToEndOfFile(), Data(), "calado, senão o Codex queixa-se")
            process.waitUntilExit()
            XCTAssertEqual(process.terminationStatus, 0)
            return try XCTUnwrap(codex.fetch()).map { "\($0.title) \($0.status ?? "")" }
        }
        let sub = #","agent_id":"x""#
        XCTAssertEqual(try fire("UserPromptSubmit"), ["projeto é busy"])
        let saved = try String(contentsOf: codex.states.appending(path: "s-1"), encoding: .utf8)
        XCTAssertFalse(saved.contains("SEGREDO"))
        XCTAssertEqual(try fire("PermissionRequest"), ["projeto é waiting"])
        XCTAssertEqual(try Codex(home: home).fetch()?.map(\.isWorking), [true], "o Codex ainda pode decidir sozinho")
        XCTAssertEqual(try fire("PreModelRequest", extra: sub), ["projeto é busy"])
        XCTAssertEqual(try fire("PreToolUse"), ["projeto é waiting"])
        XCTAssertEqual(try fire("PostToolUse"), ["projeto é busy"])
        XCTAssertEqual(try fire("Stop"), [])
        XCTAssertEqual(try fire("PreModelRequest", extra: sub), [], "um subagente não acorda a sessão")
        XCTAssertEqual(try fire("PreModelRequest"), ["projeto é busy"])
        XCTAssertEqual(try fire("Interrupt"), [])
        XCTAssertEqual(try fire("UserPromptSubmit"), ["projeto é busy"])
        XCTAssertEqual(try fire("PreToolUse", group: 1), ["projeto é busy"], "a pergunta fica aberta, e ele continua")
        XCTAssertEqual(try fire("Stop"), ["projeto é waiting"])
        XCTAssertEqual(try fire("UserPromptSubmit"), ["projeto é busy"], "respondida")
        XCTAssertEqual(try fire("Stop"), [])
        XCTAssertEqual(try fire("UserPromptSubmit", id: "../fora"), [], "um id estranho não escreve nada")
        // Um Codex que foi abaixo não fica a trabalhar para sempre.
        try Data("busy\n99999999\n/x".utf8).write(to: codex.states.appending(path: "s-2"))
        XCTAssertEqual(try codex.fetch()?.count, 0)
    }
}
