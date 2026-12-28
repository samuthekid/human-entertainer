import CoreText
import SpriteKit
import XCTest
@testable import HumanEntertainer

final class LanguageTests: XCTestCase {
    override class func setUp() {
        for font in ["Jersey10-Regular", "Silkscreen-Regular"] { CTFontManagerRegisterFontsForURL(root.appendingPathComponent("Fonts/\(font).ttf") as CFURL, .process, nil) }
    }

    private static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// Cada `t("...")` do código tem as cinco traduções, com o mesmo número de valores, e não sobra nenhuma.
    func testEveryTextIsTranslated() throws {
        let folder = Self.root.appendingPathComponent("Sources/HumanEntertainer")
        var used = Set<String>()
        let call = try NSRegularExpression(pattern: #"\bt\("((?:[^"\\]|\\.)*)""#)
        for file in try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) {
            let code = try String(contentsOf: file, encoding: .utf8)
            for match in call.matches(in: code, range: NSRange(code.startIndex..., in: code)) {
                used.insert(String(code[Range(match.range(at: 1), in: code)!]).replacingOccurrences(of: "\\n", with: "\n"))
            }
        }
        used.remove("...")
        XCTAssertGreaterThan(used.count, 60)
        XCTAssertEqual(used.subtracting(Language.texts.keys), [], "sem tradução")
        XCTAssertEqual(Set(Language.texts.keys).subtracting(used), [], "já não se usam")
        for (text, translations) in Language.texts {
            XCTAssertEqual(translations.count, Language.allCases.count - 1, text)
            for other in translations {
                XCTAssertFalse(other.isEmpty)
                XCTAssertEqual(other.components(separatedBy: "{}").count, text.components(separatedBy: "{}").count, other)
                XCTAssertEqual(other.filter { $0 == "\n" }.count, text.filter { $0 == "\n" }.count, other)
            }
        }
    }

    func testShortcutTitlesAndRules() throws {
        XCTAssertEqual(Shortcut.first.title, "⌥⌘G")
        XCTAssertEqual(Shortcut(code: 49, key: " ", modifiers: [.command, .shift, .capsLock]).title, "⇧⌘␣")
        XCTAssertEqual(Shortcut(code: 96, key: "\u{F708}", modifiers: [.control, .command, .function]).title, "⌃⌘F5")
        XCTAssertEqual(try JSONDecoder().decode(Shortcut.self, from: JSONEncoder().encode(Shortcut.first)), .first)
        let recorder = ShortcutRecorder {}
        for (modifiers, accepted) in [([.command], false), ([.option, .shift], false), ([.control, .shift], true), ([.control, .option, .command], true)] as [(NSEvent.ModifierFlags, Bool)] {
            recorder.record(Shortcut(code: 8, key: "c", modifiers: modifiers))
            XCTAssertEqual(recorder.recorded != nil, accepted, "\(modifiers)")
        }
        // Uma tecla de acento não escreve nada sozinha.
        recorder.record(Shortcut(code: 33, key: "", modifiers: [.control, .command]))
        XCTAssertNil(recorder.recorded)
    }

    func testValuesGoInPlace() {
        let old = Language.current
        defer { Language.current = old }
        Language.current = .de
        XCTAssertEqual(t("{} minas, {} s", 30, 12), "30 Minen, 12 s")
        XCTAssertEqual(t("{} acabou", "a {} b"), "a {} b ist fertig")
        Language.current = .pt
        XCTAssertEqual(t("Nível {}", 2), "Nível 2")
    }

    /// As letras dos estilos têm todos os acentos, para nenhuma aparecer noutro tipo de letra.
    func testFontsHaveEveryLetter() throws {
        let letters = Set((Array(Language.texts.keys) + Language.texts.values.flatMap { $0 } + Language.allCases.map(\.title)).joined()).filter { $0.isLetter || "¡!'.:".contains($0) }
        for style in Style.allCases {
            let font = try XCTUnwrap(NSFont(name: style.fontName, size: 20), style.fontName)
            for letter in letters {
                var units = Array(String(letter).utf16), glyphs = [CGGlyph](repeating: 0, count: units.count)
                XCTAssertTrue(CTFontGetGlyphsForCharacters(font, &units, &glyphs, units.count), "\(style.fontName) não tem \(letter)")
            }
        }
    }

    /// Em todas as línguas e estilos, as ajudas cabem no ecrã e os botões de cima não tapam o título.
    func testTextsFit() throws {
        let keys = Minigame.allCases.map { "record.\($0.rawValue)" }, records = keys.map { UserDefaults.standard.object(forKey: $0) }
        defer { for (key, value) in zip(keys, records) { UserDefaults.standard.set(value, forKey: key) } }
        keys.forEach { UserDefaults.standard.set(10, forKey: $0) }
        let oldStyle = Style.current, old = Language.current
        defer { (Style.current, Language.current) = (oldStyle, old) }
        for style in Style.allCases {
            for language in Language.allCases {
                (Style.current, Language.current) = (style, language)
                for game in Minigame.allCases {
                    let scene = game.scene(aspect: 1.54)
                    scene.show(working: 12)
                    scene.update(1)
                    XCTAssertLessThanOrEqual(scene.hint.frame.width, scene.size.width - 100, "\(style) \(language) \(game)")
                    let record = scene.children.compactMap { $0 as? SKLabelNode }.first { $0.text?.hasPrefix(t("Recorde {}", "")) == true }
                    try XCTAssertGreaterThanOrEqual(XCTUnwrap(record).frame.minX, 200, "o marcador tapa o recorde: \(style) \(game)")
                    // O primeiro aviso cabe na barra, sem tapar nada.
                    for (name, status) in [("Um nome muito comprido para um agente que não cabe", "waiting"), ("Curto", "idle")] {
                        scene.notify(Agent(pid: 1, sessionId: nil, name: name, cwd: "/", status: status))
                    }
                    let pills = scene.children.filter { $0.name == "aviso" }.map(\.frame)
                    XCTAssertEqual(pills.count, 2)
                    XCTAssertEqual(pills[0].midY, GameScene.barY + 20, accuracy: 0.1)
                    XCTAssertLessThan(pills[1].maxY - 20, 890, "por baixo da barra")
                    for label in scene.children.compactMap({ $0 as? SKLabelNode }) where label.position.y > 900 && label.text?.isEmpty == false {
                        XCTAssertFalse(label.frame.minX < pills[0].maxX && pills[0].minX < label.frame.maxX, "\(style) \(language) \(game): \(label.text!)")
                    }
                }
                let home = HomeScene(aspect: 1.54, change: { _ in }, results: {}, sound: {}, choose: { _ in })
                let words = home.buttons.flatMap(\.children).flatMap(\.children).compactMap { $0 as? SKLabelNode }
                XCTAssertGreaterThan(words.map(\.fontSize).min()!, 11, "letras demasiado pequenas: \(style) \(language)")
                let title = home.children.compactMap { $0 as? SKLabelNode }.first { $0.text == t("Escolhe um jogo") }!
                for button in home.buttons.suffix(2) { XCTAssertGreaterThan(abs(button.position.x - title.position.x), title.frame.width / 2 + 95, "\(style) \(language)") }
            }
        }
    }
}
