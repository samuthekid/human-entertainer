import ServiceManagement
import SpriteKit

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSWindowDelegate {
    private let monitor = AgentMonitor()
    private let overlay = Overlay()
    private var home: HomeScene?
    private var game: GameScene?
    private var results: ResultsScene?
    private var scene: GameScene? { game ?? results ?? home }
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let status = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let play = NSMenuItem(title: "", action: #selector(playChosen), keyEquivalent: "")
    private let styles = Style.allCases.map { NSMenuItem(title: $0.title, action: #selector(styleChosen), keyEquivalent: "") }
    private let languages = Language.allCases.map { NSMenuItem(title: $0.title, action: #selector(languageChosen), keyEquivalent: "") }
    private let places = Place.allCases.map { NSMenuItem(title: $0.title, action: #selector(placeChosen), keyEquivalent: "") }
    private let small = NSMenuItem()
    private let pauses = AutoPause.allCases.map { NSMenuItem(title: $0.title, action: #selector(autoPauseChosen), keyEquivalent: "") }
    private let shortcutNow = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let shortcutNew = NSMenuItem(title: "", action: #selector(recordShortcut), keyEquivalent: "")
    private var recorder: ShortcutRecorder?
    private let look = NSMenuItem(), room = NSMenuItem(), rest = NSMenuItem(), speech = NSMenuItem(), shortcut = NSMenuItem()
    private let sound = NSMenuItem(title: "", action: #selector(soundChosen), keyEquivalent: "")
    private let login = NSMenuItem(title: "", action: #selector(loginChosen), keyEquivalent: "")
    private let codexLink = NSMenuItem(title: "", action: #selector(codexChosen), keyEquivalent: "")
    private let quit = NSMenuItem(title: "", action: #selector(NSApplication.terminate), keyEquivalent: "")
    private var autoPause: DispatchWorkItem?
    /// Verdadeiro quando o jogo se escondeu por falta de agentes, e não porque o utilizador fez pausa.
    private var returnsWithAgents = false
    /// Quem estava a trabalhar da última vez, e quem fez o jogo pausar.
    private var workingBefore: Set<String> = [], stopped: Set<String> = []
    private var keyLosses: [Date] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        log("app: abriu, pid \(getpid())")
        Minigame.keepOldRecords()
        let missing = Style.allCases.map(\.fontName).filter { NSFont(name: $0, size: 12) == nil }
        log("app: estilo \(Style.current.rawValue), letras em falta: \(missing)")
        item.button?.image = NSImage(systemSymbolName: "gamecontroller.fill", accessibilityDescription: "Human Entertainer")
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self
        status.isEnabled = false
        play.target = self
        sound.target = self
        login.target = self
        codexLink.target = self
        look.submenu = NSMenu()
        look.submenu?.items = styles
        for (item, style) in zip(styles, Style.allCases) {
            item.target = self
            item.state = style == .current ? .on : .off
        }
        room.submenu = NSMenu()
        room.submenu?.autoenablesItems = false
        room.submenu?.items = [places[0], .separator(), small] + places.dropFirst()
        small.isEnabled = false
        places.dropFirst().forEach { $0.indentationLevel = 1 }
        rest.submenu = NSMenu()
        rest.submenu?.items = pauses
        (places + pauses).forEach { $0.target = self }
        speech.submenu = NSMenu()
        speech.submenu?.items = languages
        languages.forEach { $0.target = self }
        shortcut.submenu = NSMenu()
        shortcut.submenu?.autoenablesItems = false
        shortcut.submenu?.items = [shortcutNow, shortcutNew]
        shortcutNow.isEnabled = false
        shortcutNew.target = self
        nameMenu()
        menu.items = [status, play, .separator(), look, room, rest, speech, shortcut, sound, login, codexLink, .separator(), quit]
        item.menu = menu

        overlay.delegate = self
        overlay.onEscape = { [weak self] in self?.escape() }
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(self, selector: #selector(screenOff), name: NSWorkspace.screensDidSleepNotification, object: nil)
        workspace.addObserver(self, selector: #selector(frontAppChanged), name: NSWorkspace.didActivateApplicationNotification, object: nil)
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(screenOff), name: Notification.Name("com.apple.screenIsLocked"), object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        monitor.onUpdate = { [weak self] in self?.agentsChanged(finished: $0) }
        monitor.start(every: 5)
        startWatchdog()
        Shortcut.onPress = { [weak self] in self?.shortcutPressed() }
        Shortcut.current.listen()
        // Vem ligado, mas só se liga sozinho uma vez: depois manda a escolha do utilizador.
        if !UserDefaults.standard.bool(forKey: "loginSet") {
            UserDefaults.standard.set(true, forKey: "loginSet")
            openAtLogin(true)
        } else {
            log("abrir com o Mac: estado \(SMAppService.mainApp.status.rawValue)")
        }
    }

    // MARK: Atalho

    @objc private func recordShortcut() {
        log("menu: gravar novo atalho")
        if overlay.isOpen { pause("gravar novo atalho") }
        recorder?.close()
        recorder = ShortcutRecorder { [weak self] in
            Shortcut.current.listen()
            self?.nameMenu()
        }
        // Só depois de o menu fechar, para a janela ficar com o teclado.
        DispatchQueue.main.async { [weak self] in self?.recorder?.open() }
    }

    /// Abre o jogo e continua-o. Com o jogo aberto, esconde-o.
    private func shortcutPressed() {
        log("atalho: carregado. \(state)")
        if overlay.isOpen { pause("atalho") } else { open(resuming: true) }
    }

    // MARK: Abrir com o Mac

    /// O macOS é que guarda a escolha, por isso pergunta-se sempre a ele.
    private func openAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            log("abrir com o Mac: falhou, \(error)")
        }
        log("abrir com o Mac: pedido \(on), estado \(SMAppService.mainApp.status.rawValue)")
    }

    @objc private func loginChosen() {
        openAtLogin(SMAppService.mainApp.status != .enabled)
        // Quem o desligou nas Definições do Sistema só lá o pode voltar a ligar.
        if SMAppService.mainApp.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
    }

    // MARK: Codex

    /// Muda a configuração de outra app, por isso explica e pergunta primeiro.
    @objc private func codexChosen() {
        if overlay.isOpen { pause("ligar ao Codex") }
        let codex = Codex(), linked = codex.isLinked
        let alert = NSAlert()
        if !linked {
            alert.messageText = t("Ligar ao Codex")
            alert.informativeText = t("A app junta alguns hooks ao ficheiro ~/.codex/hooks.json, para saber quando o Codex trabalha ou espera por ti. Não guarda as conversas.\n\nDepois, abre o Codex e aprova os hooks: escreve /hooks no terminal, ou vai a Settings > Hooks na app.")
            alert.addButton(withTitle: t("Ligar"))
            alert.addButton(withTitle: t("Cancelar"))
            NSApp.activate()
            guard alert.runModal() == .alertFirstButtonReturn else { return }
        }
        do {
            if linked { try codex.unlink() } else { try codex.link() }
            log("codex: \(linked ? "desligado" : "ligado")")
        } catch {
            log("codex: falhou, \(type(of: error))")
            let alert = NSAlert()
            alert.messageText = t("Não consegui mudar o ficheiro ~/.codex/hooks.json")
            NSApp.activate()
            alert.runModal()
        }
    }

    /// Os textos do menu, na língua de agora.
    private func nameMenu() {
        play.title = t("Jogar")
        look.title = t("Estilo")
        room.title = t("Tamanho")
        small.title = t("Pequeno")
        rest.title = t("Pausa automática")
        speech.title = t("Língua")
        shortcut.title = t("Atalho")
        shortcutNow.title = t("Atalho atual: {}", Shortcut.current.title)
        shortcutNew.title = t("Gravar novo atalho") + "…"
        play.keyEquivalent = Shortcut.current.key
        play.keyEquivalentModifierMask = Shortcut.current.modifiers
        sound.title = t("Som")
        login.title = t("Abrir com o Mac")
        codexLink.title = t("Ligar ao Codex")
        quit.title = t("Sair")
        for (item, style) in zip(styles, Style.allCases) { item.title = style.title }
        for (item, place) in zip(places, Place.allCases) { (item.title, item.state) = (place.title, place == .current ? .on : .off) }
        for (item, mode) in zip(pauses, AutoPause.allCases) { (item.title, item.state) = (mode.title, mode == .current ? .on : .off) }
        for (item, language) in zip(languages, Language.allCases) { item.state = language == .current ? .on : .off }
        nameStatus()
    }

    private func nameStatus() {
        let count = monitor.working.count
        status.title = monitor.failed ? t("Não consigo ver os agentes") : count == 0 ? t("Nenhum agente a trabalhar") : AgentMonitor.text(working: count)
    }

    func applicationWillTerminate(_ notification: Notification) {
        log("app: vai fechar")
        scene?.saveTime()
        // Sem isto, quem não chegou a abrir o jogo perdia o que estava guardado.
        if home != nil { SavedGame.save(game) }
    }

    func menuWillOpen(_ menu: NSMenu) {
        log("menu: aberto. \(state)")
        sound.state = Sound.isOn ? .on : .off
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        codexLink.isHidden = !Codex().isInstalled
        codexLink.state = Codex().isLinked ? .on : .off
        monitor.poll()
    }

    func windowDidBecomeKey(_ notification: Notification) { log("teclado: o jogo tem o teclado") }

    // Outra app pode passar para a frente sozinha. O jogo não pausa por isso: recupera o teclado, para o Esc funcionar.
    // Pausa só se o rato já está noutro ecrã, ou se a outra app insiste (por exemplo, um pedido de palavra-passe).
    func windowDidResignKey(_ notification: Notification) {
        guard overlay.isOpen else { return log("teclado: devolvido, o jogo está escondido") }
        // Ao desligar um ecrã, o teclado perde-se antes de chegar o aviso da mudança.
        if display(now: overlay.display) != overlay.display { return screensChanged() }
        keyLosses = keyLosses.filter { $0.timeIntervalSinceNow > -5 } + [Date()]
        log("teclado: perdido, vez \(keyLosses.count) em 5 s. \(state)")
        if !overlay.frame.contains(NSEvent.mouseLocation) { return pause("teclado perdido, com o rato noutro ecrã") }
        if keyLosses.count > 3 { return pause("outra app insiste em ficar com o teclado") }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [self] in
            guard overlay.isOpen, !overlay.isKeyWindow else { return }
            overlay.makeKeyAndOrderFront(nil)
            log("teclado: tentei recuperar, resultado \(overlay.isKeyWindow)")
        }
    }

    @objc private func frontAppChanged(_ notification: Notification) {
        guard overlay.isOpen else { return }
        let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
        log("mac: a app da frente mudou para \(app?.bundleIdentifier ?? "?")")
    }

    private var state: String {
        let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "?"
        return "[jogo \(overlay.isOpen ? "aberto" : "escondido"), a trabalhar \(monitor.working.count) de \(monitor.agents.count), "
            + "volta sozinho \(returnsWithAgents), app da frente \(front)]"
    }

    private func agentsChanged(finished: [Agent]) {
        let count = monitor.working.count
        let working = Set(monitor.working.map(\.id)), before = workingBefore
        defer { workingBefore = working }
        let comesBack = AutoPause.returns(before: before, now: working, stopped: stopped)
        nameStatus()
        item.button?.appearsDisabled = count == 0

        if returnsWithAgents, comesBack {
            log("agentes: um recomeçou, o jogo volta")
            return open(resuming: false)
        }
        guard overlay.isOpen, let scene else { return }
        // Guarda a cada segundo, para nem um corte de energia perder o jogo.
        SavedGame.save(game)
        scene.show(working: count)
        scene.agentRows = monitor.rows
        finished.forEach(scene.notify)
        if autoPause != nil {
            if comesBack {
                log("pausa automática: cancelada, um agente recomeçou")
                cancelAutoPause()
                scene.thaw()
            } else {
                stopped.formUnion(before.subtracting(working))
            }
        } else if AutoPause.current.pauses(before: before, now: working) {
            stopped = before.subtracting(working)
            log("pausa automática: pararam \(stopped.count), a trabalhar \(count), esconde em 2,5 s. \(state)")
            // Pára já, mas dá tempo para ler a notificação antes de esconder o jogo.
            scene.freeze(monitor.failed ? t("Não consigo ver os agentes") : count > 0 ? t("Um agente parou") : t("Nenhum agente a trabalhar"))
            let work = DispatchWorkItem { [weak self] in
                self?.pause("agentes parados")
                self?.returnsWithAgents = true
            }
            autoPause = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5, execute: work)
        }
    }

    private func cancelAutoPause() {
        autoPause?.cancel()
        autoPause = nil
    }

    @objc private func playChosen() {
        log("menu: Jogar")
        open(resuming: true)
    }

    /// Com `resuming`, o jogo continua já, mesmo que se tenha escondido no menu de pausa.
    private func open(resuming: Bool) {
        let mouse = NSEvent.mouseLocation
        guard !overlay.isOpen,
              let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main else {
            return log("abrir: recusado. \(state)")
        }
        if home == nil {
            home = makeHome()
            game = SavedGame.take()
        }
        guard let scene else { return }
        log("abrir: ecrã \(screen.frame.size), \(scene.state). \(state)")
        returnsWithAgents = false
        keyLosses = []
        overlay.slideDown(on: screen)
        if resuming { scene.resume() } else { scene.thaw() }
        show(scene)
        monitor.start(every: 1)
    }

    // MARK: Ecrãs do Mac

    private func display(now old: Display?) -> Display? { old?.now(in: NSScreen.screens.map(Display.init), mouse: NSEvent.mouseLocation) }

    /// Ligou-se, desligou-se ou mudou um ecrã. O jogo segue para um que exista, com o tamanho certo.
    @objc private func screensChanged() {
        log("mac: os ecrãs mudaram, há \(NSScreen.screens.count). \(state)")
        guard overlay.isOpen, let old = overlay.display else { return }
        guard let new = display(now: old) else { return pause("nenhum ecrã ligado") }
        // Também volta ao sítio se o macOS tiver mexido na janela.
        guard new != old || overlay.frame != new.frame else { return }
        log("janela: do ecrã \(old.id) \(old.frame) para o \(new.id) \(new.frame)")
        overlay.move(to: new)
        // Se o jogo ficou no mesmo sítio, continua. Se mudou de ecrã ou de tamanho, espera por ti no menu de pausa.
        guard new.id != old.id || new.frame.size != old.frame.size else { return }
        guard let scene else { return }
        guard autoPause == nil else { return }
        if let game {
            if !game.isMenuOpen { openPauseMenu(game) }
            updateCursor()
        } else {
            scene.resume()
        }
    }

    // MARK: Ecrãs do jogo

    private func show(_ scene: GameScene) {
        if overlay.game.scene !== scene { overlay.game.presentScene(scene) }
        scene.show(working: monitor.working.count)
        scene.agentRows = monitor.rows
        updateCursor()
    }

    private func updateCursor() { overlay.showsCursor = scene.map { !$0.buttons.isEmpty || $0.needsCursor } ?? true }

    private func start(_ minigame: Minigame) {
        log("início: escolheu \(minigame.rawValue)")
        let scene = minigame.scene(aspect: GameScene.aspect)
        game = scene
        show(scene)
        scene.resume()
    }

    @objc private func styleChosen(_ sender: NSMenuItem) {
        guard let i = styles.firstIndex(of: sender) else { return }
        change(to: Style.allCases[i])
    }

    @objc private func placeChosen(_ sender: NSMenuItem) {
        guard let i = places.firstIndex(of: sender) else { return }
        Place.current = Place.allCases[i]
        log("tamanho: \(Place.current.rawValue)")
        nameMenu()
        overlay.restyle()
    }

    @objc private func autoPauseChosen(_ sender: NSMenuItem) {
        guard let i = pauses.firstIndex(of: sender) else { return }
        AutoPause.current = AutoPause.allCases[i]
        log("pausa automática: \(AutoPause.current.rawValue)")
        nameMenu()
    }

    @objc private func languageChosen(_ sender: NSMenuItem) {
        guard let i = languages.firstIndex(of: sender) else { return }
        change(to: Language.allCases[i])
    }

    private func change(to language: Language) {
        guard language != .current else { return }
        log("língua: \(language.rawValue)")
        Language.current = language
        nameMenu()
        redraw()
    }

    private func change(to style: Style) {
        guard style != .current else { return }
        log("estilo: \(style.rawValue). \(scene?.state ?? "")")
        Style.current = style
        for (item, other) in zip(styles, Style.allCases) { item.state = other == style ? .on : .off }
        redraw()
    }

    /// Desenha tudo de novo, no estilo e na língua escolhidos. O jogo a meio continua igual.
    private func redraw() {
        overlay.restyle()
        guard remadeHome() != nil else { return }
        if let game {
            let new = game.remade()
            new.inherit(from: game)
            new.refresh()
            if game.isMenuOpen { openPauseMenu(new) }
            self.game = new
        }
        if results != nil { results = makeResults() }
        // Escondido, o jogo aparece já mudado quando voltar.
        guard overlay.isOpen, let scene else { return }
        show(scene)
        if autoPause == nil { scene.thaw() }
    }

    /// O ecrã inicial de novo, com o estilo e os recordes de agora.
    private func remadeHome() -> HomeScene? {
        guard let old = home else { return nil }
        let new = makeHome()
        new.select(old.selected)
        home = new
        return new
    }

    private func makeHome() -> HomeScene {
        HomeScene(aspect: GameScene.aspect, change: { [weak self] in self?.change(to: $0) }, results: { [weak self] in self?.openResults() },
                  sound: { [weak self] in self?.soundChosen() }) { [weak self] in self?.start($0) }
    }

    private func makeResults() -> ResultsScene {
        ResultsScene(aspect: GameScene.aspect) { [weak self] in self?.goHome() }
    }

    private func openResults() {
        log("início: resultados")
        results = makeResults()
        guard let results else { return }
        show(results)
        results.resume()
    }

    @objc private func soundChosen() {
        Sound.isOn.toggle()
        log("som: \(Sound.isOn)")
        // O botão do ecrã inicial tem de mudar de nome. O do menu de pausa muda quando o menu abrir.
        guard let home = remadeHome(), overlay.isOpen, scene === home else { return }
        show(home)
        if autoPause == nil { home.thaw() }
    }

    private func leaveGame() {
        log("menu de pausa: sair do jogo. \(game?.state ?? "")")
        game?.finish()
        game = nil
        SavedGame.save(nil)
        goHome()
    }

    private func goHome() {
        results = nil
        guard let home = remadeHome() else { return }
        show(home)
        home.resume()
    }

    /// Nos resultados, volta ao ecrã inicial. No jogo, abre o menu de pausa. No menu de pausa e no ecrã inicial, esconde tudo.
    private func escape() {
        if results != nil, autoPause == nil { return goHome() }
        guard let game, !game.isMenuOpen, autoPause == nil else { return pause("tecla Esc") }
        log("esc: menu de pausa")
        openPauseMenu(game)
        updateCursor()
    }

    private func openPauseMenu(_ game: GameScene) {
        game.openMenu(resume: { [weak self] in
            log("menu de pausa: continuar")
            self?.game?.resume()
            self?.updateCursor()
        }, leave: { [weak self] in self?.leaveGame() })
    }

    // Com o ecrã apagado ou bloqueado, o jogo não volta sozinho: a bola perdia-se sem ninguém ver.
    @objc private func screenOff(_ notification: Notification) {
        log("mac: \(notification.name.rawValue)")
        pause("ecrã apagado ou bloqueado")
        returnsWithAgents = false
    }

    private func pause(_ reason: String) {
        guard overlay.isOpen else { return log("pausa: ignorada, já escondido (\(reason))") }
        log("pausa: \(reason). \(state)")
        cancelAutoPause()
        scene?.freeze()
        SavedGame.save(game)
        overlay.slideUp()
        monitor.start(every: 5)
    }

    /// Se o jogo bloquear enquanto tapa o ecrã, o Esc não funciona. Este vigia fecha a app ao fim de 3 segundos.
    private func startWatchdog() {
        Thread.detachNewThread { [overlay] in
            while true {
                let alive = DispatchSemaphore(value: 0)
                var visible = true
                DispatchQueue.main.async {
                    visible = overlay.isVisible
                    alive.signal()
                }
                if alive.wait(timeout: .now() + 3) == .timedOut {
                    log("vigia: o jogo bloqueou mais de 3 s, a app fecha já")
                    _exit(1)
                }
                Thread.sleep(forTimeInterval: visible ? 1 : 3)
            }
        }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
