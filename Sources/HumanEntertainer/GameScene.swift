import SpriteKit

/// O que todos os ecrãs têm em comum: pausa, botões, contagem, notificações dos agentes, rato e teclas.
/// Todos se jogam só com uma mão: mover o rato e um botão.
class GameScene: SKScene {
    static let height: CGFloat = 1000
    /// Todos os ecrãs do jogo têm esta forma, a do ecrã dos aparelhos.
    static let aspect: CGFloat = 1.5
    /// O meio da barra de cima. Tudo o que lá está fica nesta linha.
    static let barY: CGFloat = 937

    let score = GameScene.label(30, .left)
    let extra = GameScene.label(21, .left)
    let message = GameScene.label(38, .center)
    let hint = GameScene.label(20, .center)
    private let record = GameScene.label(21, .left)
    private let agents = GameScene.label(21, .right)
    private var toasts: [SKNode?] = [nil, nil, nil, nil]
    private var hearts: [SKNode] = []
    /// A caixa atrás das mensagens.
    private var box = SKNode()
    private var boxed: [String?] = []

    /// Os botões no ecrã. Enquanto houver algum, o rato e as teclas são para eles e não para o jogo.
    var buttons: [MenuButton] = [] { didSet { select(0) } }
    private(set) var selected = 0
    /// O jogo precisa do cursor do Mac.
    var needsCursor: Bool { false }
    private var pauseMenu: SKNode?
    var isMenuOpen: Bool { pauseMenu != nil }

    private var acceptsInput = false
    private var running = false
    private var last: TimeInterval = 0
    private var mouse = NSPoint.zero
    private var keys: Set<UInt16> = []
    /// O sítio do rato, só quando se mexeu desde o último desenho.
    private(set) var pointer: CGPoint?

    init(aspect: CGFloat, name: String, backdrop: Style.Backdrop = .dark, bar: Bool = true) {
        super.init(size: CGSize(width: Self.height * aspect, height: Self.height))
        self.name = name
        scaleMode = .aspectFit
        Paint.addBackdrop(to: self, backdrop, bar: bar)
        (score.position.x, extra.position.x, agents.position.x) = (50, 210, size.width - 200)
        message.position = CGPoint(x: size.width / 2, y: 392)
        hint.position = CGPoint(x: size.width / 2, y: 342)
        for label in [score, extra, record, agents, message, hint] {
            label.zPosition = 5
            label.verticalAlignmentMode = .center
            addChild(label)
        }
        for label in [score, extra, record, agents] {
            label.fontColor = Style.current.barInk
            Self.align(label, Self.barY)
        }
        if Style.current == .office { score.fontColor = NSColor(0xFF2020) }
        for label in [message, hint] { label.fontColor = Style.current.panelInk() }
        box.zPosition = 4.5
        addChild(box)
        recordBefore = minigame?.record ?? 0
    }

    required init?(coder: NSCoder) { fatalError() }

    // MARK: Cada minijogo define isto

    /// Verdadeiro se voltar ao jogo sem aviso é perigoso. Aí há uma contagem.
    var inAction: Bool { false }
    var state: String { "" }
    /// O resultado até agora, para o recorde. Quanto maior, melhor.
    var result: Int { 0 }
    /// Um ecrã novo com o mesmo jogo, para mudar de estilo a meio.
    func remade() -> GameScene { self }
    /// O jogo em dados, para o guardar. Nada nos ecrãs que não são jogos.
    func encoded() -> Data? { nil }
    /// Verdadeiro se o jogo acabou bem.
    var isWon: Bool { false }
    func tick(_ dt: CGFloat) {}
    func refresh() {}
    /// Clique ou espaço.
    func action() {}
    func click(at point: CGPoint) { action() }
    func secondaryClick(at point: CGPoint) {}
    /// Uma seta acabada de carregar.
    func arrow(_ direction: CGVector) {}

    func show(lives count: Int) {
        hearts.forEach { $0.removeFromParent() }
        hearts = (0..<3).map { i in
            let heart = Paint.sprite(Paint.heart, 6, Style.current == .office ? 4 : 0, centered: true)
            heart.position = CGPoint(x: size.width - 60 - CGFloat(2 - i) * 42, y: Self.barY)
            heart.zPosition = 5
            heart.alpha = i < count ? 1 : 0.2
            addChild(heart)
            return heart
        }
    }

    /// Põe uma caixa à medida atrás da mensagem e da ajuda.
    private func fitBox() {
        guard boxed != [message.text, hint.text] else { return }
        boxed = [message.text, hint.text]
        // As ajudas mais compridas encolhem até caberem no ecrã.
        hint.fontSize = Style.current.fontSize(20)
        hint.fontSize *= min(1, (size.width - 110) / max(hint.frame.width, 1))
        extra.position.x = max(210, score.frame.maxX + 40)
        box.removeAllChildren()
        let texts = [message, hint].filter { $0.text?.isEmpty == false }.map(\.frame)
        guard let first = texts.first else { return }
        let area = texts.dropFirst().reduce(first) { $0.union($1) }.insetBy(dx: -34, dy: texts.count > 1 ? -26 : -14)
        let panel = Paint.node(Paint.panel(area.size, saved: false), area.size)
        panel.position = CGPoint(x: area.midX, y: area.midY)
        box.addChild(panel)
    }

    // MARK: Recorde

    private var minigame: Minigame? { name.flatMap(Minigame.init) }
    /// O recorde quando este jogo começou.
    private(set) var recordBefore = 0
    private var savedResult = 0
    /// Já se avisou que este jogo bateu o recorde.
    private var announced = false

    /// Para um jogo que já vinha de trás: não volta a avisar de um recorde já batido.
    func continueRecord(from before: Int) {
        recordBefore = before
        announced = result > before
    }

    /// Fica com o que o ecrã antigo sabia, ao mudar de estilo.
    func inherit(from old: GameScene) {
        old.saveTime()
        continueRecord(from: old.recordBefore)
        counted = old.counted
    }

    /// Guarda logo, para o recorde contar mesmo se saíres a meio.
    private func saveRecord() {
        if result != savedResult {
            savedResult = result
            minigame?.save(result)
        }
        // Sem recorde anterior, o primeiro ponto já era recorde: aí não avisa.
        if !announced, !hasEnded, recordBefore > 0, result > recordBefore {
            announced = true
            log("jogo: novo recorde. \(state)")
            toast(selected: true) { _ in t("Novo recorde!") }
            Sound.play(.record)
        }
        let text = minigame?.recordText.map { t("Recorde {}", $0) }
        if record.text != text { record.text = text }
        // Sem mais nada na barra, fica no lugar do `extra`: antes disso está o marcador do Escritório.
        record.position.x = extra.text?.isEmpty == false ? extra.frame.maxX + 40 : max(210, score.frame.maxX + 40)
    }

    /// Mostra o fim do jogo. Durante um momento não deixa recomeçar, para ninguém o fazer sem querer.
    func showEnd(_ text: String, hint: String = t("Clica ou carrega no espaço para jogar outra vez")) {
        if !hasEnded {
            hasEnded = true
            endedAt = ProcessInfo.processInfo.systemUptime
            log("jogo: fim. \(state)")
        }
        saveRecord()
        let isRecord = result > recordBefore
        message.text = isRecord && !text.isEmpty ? "\(text) · \(t("Novo recorde!"))" : text
        self.hint.text = isRecord && text.isEmpty ? "\(t("Novo recorde!")) \(hint)" : hint
    }

    // MARK: Contas do jogo

    private var played = 0.0, playedWithAgents = 0.0
    private var hasAgents = false
    /// Este jogo já entrou nas contas.
    private var counted = false

    /// Conta o jogo uma vez, quando acaba ou quando se sai a meio com pontos.
    func finish() {
        guard !counted, hasEnded || result > 0, let minigame else { return }
        counted = true
        saveTime()
        minigame.history.games += 1
        minigame.history.add(result, date: Date())
    }

    func saveTime() {
        guard played > 0, let minigame else { return }
        var history = minigame.history
        history.seconds += played
        history.secondsWithAgents += playedWithAgents
        minigame.history = history
        (played, playedWithAgents) = (0, 0)
    }

    private(set) var hasEnded = false
    private var endedAt: TimeInterval = 0

    /// Verdadeiro uma vez, quando já se pode recomeçar.
    func canRestart() -> Bool {
        guard hasEnded, ProcessInfo.processInfo.systemUptime - endedAt > 0.7 else { return false }
        (hasEnded, counted, announced) = (false, false, false)
        recordBefore = minigame?.record ?? 0
        log("jogo: novo. \(name ?? "")")
        return true
    }

    // MARK: Pausa

    /// Pára o jogo. A cena continua a desenhar, para se verem as notificações.
    func freeze(_ text: String? = nil) {
        if running { log("jogo: parado. \(state)") }
        saveTime()
        running = false
        acceptsInput = false
        keys = []
        removeAction(forKey: "countdown")
        message.text = text
        hint.text = nil
    }

    /// Continua o jogo. A meio da ação, conta 3, 2, 1 primeiro.
    func resume() {
        freeze()
        closeMenu()
        acceptsInput = true
        mouse = NSEvent.mouseLocation
        let go = { [unowned self] in
            message.text = nil
            running = true
            last = 0
            log("jogo: a correr. \(state)")
            refresh()
        }
        guard inAction else { return go() }
        log("jogo: contagem 3, 2, 1")
        let count = ["3", "2", "1"].flatMap { n in
            [SKAction.run { [unowned self] in message.text = n; Sound.play(.tap) }, .wait(forDuration: 0.6)]
        }
        run(.sequence(count + [.run(go)]), withKey: "countdown")
    }

    /// Volta ao que estava: ao menu de pausa, se estava aberto, ou ao jogo.
    func thaw() {
        guard isMenuOpen else { return resume() }
        message.text = nil
        acceptsInput = true
    }

    func openMenu(resume: @escaping () -> Void, leave: @escaping () -> Void) {
        freeze()
        closeMenu()
        let shade = SKSpriteNode(color: Style.current.background(.dark).withAlphaComponent(0.6), size: size)
        shade.position = CGPoint(x: size.width / 2, y: size.height / 2)
        shade.zPosition = 6
        // Dois painéis lado a lado: o menu e os agentes.
        let x = size.width / 2 - 239
        let panel = CGSize(width: 460, height: 470), back = Paint.node(Paint.panel(panel), panel)
        back.position = CGPoint(x: x, y: 505)
        back.zPosition = 6.5
        let title = Self.label(40, .center)
        title.text = t("Pausa")
        title.position = CGPoint(x: x, y: 670)
        let hint = Self.label(17, .center)
        hint.text = t("Esc esconde o jogo")
        hint.position = CGPoint(x: x, y: 300)
        for label in [title, hint] { label.fontColor = Style.current.panelInk() }
        let first = MenuButton(size: CGSize(width: 360, height: 76), title: t("Continuar"), action: resume)
        first.position = CGPoint(x: x, y: 580)
        let second = MenuButton(size: CGSize(width: 360, height: 76), title: Sound.title) { [weak self] in
            Sound.isOn.toggle()
            self?.openMenu(resume: resume, leave: leave)
            self?.select(1)
        }
        second.position = CGPoint(x: x, y: 485)
        let third = MenuButton(size: CGSize(width: 360, height: 76), title: t("Sair do jogo"), action: leave)
        third.position = CGPoint(x: x, y: 390)
        let holder = SKNode()
        holder.addChild(shade)
        holder.addChild(back)
        for node in [title, hint, first, second, third] {
            node.zPosition = 7
            holder.addChild(node)
        }
        agentList.position = CGPoint(x: size.width / 2 + 239, y: 505)
        agentList.zPosition = 6.5
        holder.addChild(agentList)
        addChild(holder)
        pauseMenu = holder
        drawAgents()
        buttons = [first, second, third]
        acceptsInput = true
    }

    private func closeMenu() {
        guard let pauseMenu else { return }
        agentList.removeFromParent()
        pauseMenu.removeFromParent()
        self.pauseMenu = nil
        buttons = []
    }

    /// Os agentes no menu de pausa. Muda a cada segundo, com o menu aberto.
    var agentRows: [AgentMonitor.Row] = [] { didSet { if isMenuOpen, agentRows != oldValue { drawAgents() } } }
    private let agentList = SKNode()
    private static let maxRows = 7

    private func drawAgents() {
        agentList.removeAllChildren()
        let panel = CGSize(width: 460, height: 470)
        agentList.addChild(Paint.node(Paint.panel(panel), panel))
        @discardableResult
        func add(_ text: String, _ size: CGFloat, _ align: SKLabelHorizontalAlignmentMode, _ x: CGFloat, _ y: CGFloat, selected: Bool = false) -> SKLabelNode {
            let label = Self.label(size, align)
            label.text = text
            label.fontColor = Style.current.panelInk(selected: selected)
            label.position.x = x
            label.zPosition = 0.5
            Self.align(label, y)
            agentList.addChild(label)
            return label
        }
        let title = add(t("Agentes"), 40, .center, 0, 0)
        // À altura de "Pausa".
        title.position.y = 670 - agentList.position.y
        if agentRows.isEmpty { add(t("Nenhum agente a trabalhar"), 17, .center, 0, 0) }
        // Se não couberem todos, a última linha diz quantos faltam.
        let shown = agentRows.count > Self.maxRows ? Self.maxRows - 1 : agentRows.count
        for (i, row) in agentRows.prefix(shown).enumerated() {
            let y = 118 - CGFloat(i) * 48
            if row.isWaiting {
                let bar = CGSize(width: 420, height: 44), back = Paint.node(Paint.panel(bar, selected: true), bar)
                back.position.y = y
                back.zPosition = 0.2
                agentList.addChild(back)
            }
            let right = add(row.isWaiting ? t("espera por ti · {}", row.time) : row.time, 16, .right, 190, y, selected: row.isWaiting)
            var short = row.name
            let name = add(short, 17, .left, -190, y, selected: row.isWaiting)
            while name.frame.maxX > right.frame.minX - 14, short.count > 3 {
                short.removeLast()
                name.text = short.trimmingCharacters(in: .whitespaces) + "…"
            }
        }
        if agentRows.count > shown { add(t("e mais {}", agentRows.count - shown), 16, .center, 0, 118 - CGFloat(shown) * 48) }
    }

    func select(_ index: Int) {
        selected = index
        for (i, button) in buttons.enumerated() { button.isSelected = i == index }
    }

    /// Escolhe o botão mais perto, na direção da seta. As linhas podem ter botões de larguras diferentes.
    private func step(_ key: UInt16) {
        let from = buttons[selected].position, sideways = key < 125, sign: CGFloat = key == 124 || key == 126 ? 1 : -1
        let near = buttons.indices.compactMap { i -> (Int, CGFloat)? in
            let dx = buttons[i].position.x - from.x, dy = buttons[i].position.y - from.y
            if sideways { return abs(dy) < 1 && dx * sign > 1 ? (i, abs(dx)) : nil }
            return dy * sign > 1 ? (i, abs(dy) * 100 + abs(dx)) : nil
        }
        if let next = near.min(by: { $0.1 < $1.1 }) { select(next.0) }
    }

    // MARK: Agentes

    func show(working count: Int) {
        hasAgents = count > 0
        agents.text = AgentMonitor.text(working: count)
    }

    func notify(_ agent: Agent) {
        // Quem espera por ti aparece como escolhido, e toca.
        if agent.isWaiting { Sound.play(.agent) }
        toast(agent.title, selected: agent.isWaiting) { agent.isWaiting ? t("{} espera por ti", $0) : t("{} acabou", $0) }
    }

    /// O primeiro aviso fica na linha da barra, entre o recorde e os agentes. Os outros vão para baixo da barra.
    /// Um nome que não cabe fica mais curto.
    private func toast(_ name: String = "", selected: Bool, _ text: (String) -> String) {
        // Se já houver quatro, a nova fica por cima da última.
        let slot = toasts.firstIndex { $0 == nil } ?? toasts.count - 1
        let used = [score, extra, record].filter { $0.text?.isEmpty == false }.map(\.frame.maxX).max() ?? 0
        let end = Style.current == .office ? size.width - 520 : agents.text == nil ? size.width - 200 : agents.frame.minX
        let free = slot == 0 ? (from: used + 16, to: end - 16) : (from: 60, to: size.width - 60)

        let label = Self.label(19, .center)
        var short = String(name.prefix(44))
        label.text = text(short == name ? name : short + "…")
        while label.frame.width + 50 > free.to - free.from, short.count > 4 {
            short.removeLast()
            label.text = text(short.trimmingCharacters(in: .whitespaces) + "…")
        }
        Self.align(label, 0)
        label.fontColor = Style.current.panelInk(selected: selected)
        label.zPosition = 1
        let area = CGSize(width: label.frame.width + 50, height: 50)
        let pill = Paint.node(Paint.panel(area, selected: selected, saved: false), area)
        pill.name = "aviso"
        pill.zPosition = 10
        pill.addChild(label)
        // Com a barra muito cheia, encolhe o que faltar.
        pill.setScale(min(1, max(0.5, (free.to - free.from) / area.width)))

        toasts[slot]?.removeFromParent()
        toasts[slot] = pill
        // Ao centro, ou o mais perto disso que couber.
        let x = max(min(size.width / 2, free.to - pill.size.width / 2), free.from + pill.size.width / 2)
        pill.position = CGPoint(x: x, y: (slot == 0 ? Self.barY : 858 - CGFloat(slot - 1) * 56) + 20)
        pill.alpha = 0
        addChild(pill)
        pill.run(.sequence([
            .group([.fadeIn(withDuration: 0.2), .moveBy(x: 0, y: -20, duration: 0.2)]),
            .wait(forDuration: 4),
            .fadeOut(withDuration: 0.4),
            .run { [weak self, weak pill] in
                if let self, let pill, toasts[slot] === pill { toasts[slot] = nil }
            },
            .removeFromParent(),
        ]))
    }

    // MARK: Desenho, rato e teclas

    override func update(_ now: TimeInterval) {
        if running, last != 0, now - last > 0.5 { log("jogo: \(Int((now - last) * 1000)) ms sem desenhar") }
        let real = last == 0 ? 0 : min(now - last, 1), dt = min(real, 1 / 30)
        last = now
        let location = NSEvent.mouseLocation
        pointer = location == mouse ? nil : point(at: location)
        mouse = location
        if let pointer, let i = buttons.firstIndex(where: { $0.hits(pointer) }) { select(i) }
        if running, buttons.isEmpty {
            // Com uma mensagem no meio, o jogo está à espera. Esse tempo não conta.
            if !hasEnded, message.text?.isEmpty != false {
                played += real
                if hasAgents { playedWithAgents += real }
            }
            tick(dt)
        }
        fitBox()
        saveRecord()
        if hasEnded, !counted {
            finish()
            Sound.play(result > recordBefore ? .record : isWon ? .won : .over)
        }
    }

    private func press(_ button: MenuButton) {
        button.action()
        Sound.play(.tap)
    }

    /// Um sítio do ecrã, nas medidas do jogo.
    func point(at location: NSPoint) -> CGPoint? {
        guard let view, let window = view.window else { return nil }
        return convertPoint(fromView: view.convert(window.convertPoint(fromScreen: location), from: nil))
    }

    var isPressing: Bool { NSEvent.pressedMouseButtons & 1 == 1 }

    /// Direção das setas: -1, 0 ou 1 em cada eixo.
    var arrows: CGVector {
        func axis(_ plus: UInt16, _ minus: UInt16) -> CGFloat { (keys.contains(plus) ? 1 : 0) - (keys.contains(minus) ? 1 : 0) }
        return CGVector(dx: axis(124, 123), dy: axis(126, 125))
    }

    override func mouseDown(with event: NSEvent) {
        guard acceptsInput else { return }
        let at = event.location(in: self)
        if !buttons.isEmpty { return buttons.first { $0.hits(at) }.map(press) ?? () }
        guard running else { return }
        if event.modifierFlags.contains(.control) { secondaryClick(at: at) } else { click(at: at) }
    }

    override func rightMouseDown(with event: NSEvent) {
        if acceptsInput, running, buttons.isEmpty { secondaryClick(at: event.location(in: self)) }
    }

    override func keyDown(with event: NSEvent) {
        if running, buttons.isEmpty, !event.isARepeat {
            switch event.keyCode {
            case 123: arrow(CGVector(dx: -1, dy: 0))
            case 124: arrow(CGVector(dx: 1, dy: 0))
            case 125: arrow(CGVector(dx: 0, dy: -1))
            case 126: arrow(CGVector(dx: 0, dy: 1))
            default: break
            }
        }
        if acceptsInput, !event.isARepeat {
            switch event.keyCode {
            case 49, 36, 76:
                if !buttons.isEmpty { return press(buttons[selected]) }
                if running { action() }
            case 123, 124, 125, 126:
                if !buttons.isEmpty { step(event.keyCode) }
            default: break
            }
        }
        keys.insert(event.keyCode)
    }

    override func keyUp(with event: NSEvent) { keys.remove(event.keyCode) }

    /// Centra pelas maiúsculas. Centrar pelo texto todo punha cada um à sua altura, por causa dos acentos e do "g".
    private static func align(_ label: SKLabelNode, _ y: CGFloat) {
        label.verticalAlignmentMode = .baseline
        label.position.y = y - (NSFont(name: label.fontName ?? "", size: label.fontSize)?.capHeight ?? label.fontSize * 0.7) / 2
    }

    static func label(_ size: CGFloat, _ align: SKLabelHorizontalAlignmentMode) -> SKLabelNode {
        let label = SKLabelNode()
        label.fontName = Style.current.fontName
        label.fontSize = Style.current.fontSize(size)
        label.horizontalAlignmentMode = align
        return label
    }
}
