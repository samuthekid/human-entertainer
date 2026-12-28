import AppKit
import Carbon.HIToolbox

/// O atalho de teclado que abre e esconde o jogo, em qualquer app.
struct Shortcut: Codable, Equatable {
    let code: UInt16
    /// O que a tecla escreve sozinha, no teclado de quem a gravou.
    let key: String
    private let flags: UInt

    static let all: NSEvent.ModifierFlags = [.control, .option, .shift, .command]
    static let first = Shortcut(code: UInt16(kVK_ANSI_G), key: "g", modifiers: [.option, .command])

    static var current = (UserDefaults.standard.data(forKey: "shortcut")).flatMap { try? JSONDecoder().decode(Shortcut.self, from: $0) } ?? first {
        didSet { UserDefaults.standard.set(try? JSONEncoder().encode(current), forKey: "shortcut") }
    }

    var modifiers: NSEvent.ModifierFlags { NSEvent.ModifierFlags(rawValue: flags) }

    init(code: UInt16, key: String, modifiers: NSEvent.ModifierFlags) {
        (self.code, self.key, flags) = (code, key.lowercased(), modifiers.intersection(Self.all).rawValue)
    }

    /// Pede ⌘ ou ⌃, e mais uma. Só com uma, tapava atalhos de todas as apps, como o ⌘C.
    var isSafe: Bool {
        let count = [NSEvent.ModifierFlags.control, .option, .shift, .command].filter(modifiers.contains).count
        return count >= 2 && !modifiers.isDisjoint(with: [.control, .command])
    }

    private static let symbols: [Int: String] = [
        kVK_Space: "␣", kVK_Return: "↩", kVK_ANSI_KeypadEnter: "⌤", kVK_Tab: "⇥", kVK_Delete: "⌫", kVK_ForwardDelete: "⌦", kVK_Escape: "⎋",
        kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓",
        kVK_Home: "↖", kVK_End: "↘", kVK_PageUp: "⇞", kVK_PageDown: "⇟",
    ]

    var title: String {
        var text = ""
        for (flag, symbol) in [(NSEvent.ModifierFlags.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘")] where modifiers.contains(flag) { text += symbol }
        if let symbol = Self.symbols[Int(code)] { return text + symbol }
        if let value = key.unicodeScalars.first?.value, (0xF704...0xF726).contains(value) { return text + "F\(value - 0xF703)" }
        return text + key.uppercased()
    }

    // MARK: Escutar

    static var onPress: (() -> Void)?
    private static var registered: EventHotKeyRef?
    private static let handler: Void = {
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetEventDispatcherTarget(), { _, _, _ in
            DispatchQueue.main.async { Shortcut.onPress?() }
            return noErr
        }, 1, &type, nil, nil)
    }()

    /// Fica à escuta deste atalho, e larga o anterior. Esta forma do macOS não pede a permissão de Acessibilidade.
    @discardableResult func listen() -> Bool {
        _ = Self.handler
        Self.stop()
        var carbon = 0
        for (flag, value) in [(NSEvent.ModifierFlags.control, controlKey), (.option, optionKey), (.shift, shiftKey), (.command, cmdKey)] where modifiers.contains(flag) { carbon |= value }
        let result = RegisterEventHotKey(UInt32(code), UInt32(carbon), EventHotKeyID(signature: 0, id: 1), GetEventDispatcherTarget(), 0, &Self.registered)
        log("atalho: \(title), resultado \(result)")
        return result == noErr
    }

    static func stop() {
        if let registered { UnregisterEventHotKey(registered) }
        registered = nil
    }
}

/// A janela para gravar um atalho novo. Enquanto está aberta, o atalho atual não funciona.
final class ShortcutRecorder: NSPanel, NSWindowDelegate {
    private(set) var recorded: Shortcut?
    private let combo = NSTextField(labelWithString: "…"), note = NSTextField(wrappingLabelWithString: "")
    private let save = NSButton(title: t("Guardar"), target: nil, action: nil)
    private var monitor: Any?
    private let done: () -> Void

    init(done: @escaping () -> Void) {
        self.done = done
        // Como a do jogo, recebe o teclado sem tirar a outra app da frente.
        super.init(contentRect: NSRect(x: 0, y: 0, width: 380, height: 210), styleMask: [.titled, .closable, .nonactivatingPanel], backing: .buffered, defer: false)
        title = t("Gravar novo atalho")
        level = .floating
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        delegate = self
        let ask = NSTextField(labelWithString: t("Carrega nas teclas do atalho novo"))
        ask.font = .systemFont(ofSize: 14, weight: .medium)
        combo.font = .systemFont(ofSize: 38, weight: .semibold)
        note.font = .systemFont(ofSize: 12)
        note.textColor = .secondaryLabelColor
        note.alignment = .center
        note.preferredMaxLayoutWidth = 340
        let cancel = NSButton(title: t("Cancelar"), target: self, action: #selector(NSWindow.close))
        cancel.keyEquivalent = "\u{1b}"
        save.target = self
        save.action = #selector(saveChosen)
        save.keyEquivalent = "\r"
        save.isEnabled = false
        let stack = NSStackView(views: [ask, combo, note, NSStackView(views: [cancel, save])])
        stack.orientation = .vertical
        stack.spacing = 12
        stack.edgeInsets = NSEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)
        contentView = stack
        stack.widthAnchor.constraint(equalToConstant: 380).isActive = true
        explain()
    }

    override var canBecomeKey: Bool { true }

    private func explain() { note.stringValue = t("Usa ⌘ ou ⌃, com mais uma destas: ⌃ ⌥ ⇧ ⌘.\nSe nada acontecer, outra app já usa esse atalho.") }

    func open() {
        Shortcut.stop()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, isKeyWindow, !event.modifierFlags.isDisjoint(with: Shortcut.all) else { return event }
            if !event.isARepeat {
                record(Shortcut(code: event.keyCode, key: event.characters(byApplyingModifiers: []) ?? "", modifiers: event.modifierFlags))
            }
            return nil
        }
        setContentSize(contentView!.fittingSize)
        center()
        makeKeyAndOrderFront(nil)
        log("atalho: janela de gravar aberta, com teclado \(isKeyWindow)")
    }

    func record(_ new: Shortcut) {
        combo.stringValue = new.title
        recorded = new.isSafe && !new.key.isEmpty ? new : nil
        save.isEnabled = recorded != nil
        if new.isSafe, new.key.isEmpty { refuse() } else { explain() }
        note.textColor = recorded == nil ? .systemRed : .secondaryLabelColor
    }

    private func refuse() { note.stringValue = t("Este atalho não dá. Escolhe outro.") }

    @objc private func saveChosen() {
        guard let recorded else { return }
        guard recorded.listen() else {
            refuse()
            note.textColor = .systemRed
            save.isEnabled = false
            return
        }
        Shortcut.current = recorded
        close()
    }

    // Clicar noutro sítio também cancela, para o atalho atual não ficar parado.
    func windowDidResignKey(_ notification: Notification) { close() }

    func windowWillClose(_ notification: Notification) {
        guard let monitor else { return }
        NSEvent.removeMonitor(monitor)
        self.monitor = nil
        done()
    }
}
