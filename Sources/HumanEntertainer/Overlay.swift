import SpriteKit

/// A janela em ecrã inteiro, por cima de tudo. Esc é tratado aqui, antes do jogo.
final class Overlay: NSPanel {
    var onEscape: (() -> Void)?
    private let shade = NSView()
    private let content = OverlayView()
    var game: SKView { content.game }
    private(set) var isOpen = false
    /// O ecrã onde o jogo está, e o sítio que lhe demos. O macOS pode mexer na janela sozinho, por isso guarda-se à parte.
    private(set) var display: Display?
    var showsCursor = true { didSet { content.showsCursor = showsCursor } }

    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = .screenSaver
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        ignoresMouseEvents = false

        content.wantsLayer = true
        contentView = NSView()
        shade.wantsLayer = true
        shade.layer?.backgroundColor = Device.shade.cgColor
        shade.alphaValue = 0
        shade.autoresizingMask = [.width, .height]
        contentView?.addSubview(shade)
        contentView?.addSubview(content)
    }

    override var canBecomeKey: Bool { true }
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, event.keyCode == 53 { onEscape?() } else { super.sendEvent(event) }
    }

    func slideDown(on screen: NSScreen) {
        isOpen = true
        log("janela: a descer")
        display = Display(screen)
        setFrame(screen.frame, display: false)
        if !isVisible { content.frame = hiddenFrame }
        game.isPaused = false
        makeKeyAndOrderFront(nil)
        makeFirstResponder(game)
        slide(to: NSRect(origin: .zero, size: frame.size)) { [self] in log("janela: em baixo, visível \(isVisible), com teclado \(isKeyWindow)") }
    }

    /// Muda logo de ecrã ou de tamanho, com o jogo aberto.
    func move(to new: Display) {
        display = new
        setFrame(new.frame, display: false)
        slide(to: NSRect(origin: .zero, size: frame.size), animated: false) {}
        makeKeyAndOrderFront(nil)
        makeFirstResponder(game)
    }

    /// O aparelho do estilo escolhido, no tamanho e no sítio escolhidos.
    func restyle() {
        shade.layer?.backgroundColor = Device.shade.cgColor
        content.arrange()
    }

    func slideUp() {
        isOpen = false
        log("janela: a subir")
        slide(to: hiddenFrame) { [self] in
            guard !isOpen else { return log("janela: subida interrompida, o jogo voltou") }
            game.isPaused = true
            orderOut(nil)
            log("janela: escondida")
        }
    }

    // Desliza o conteúdo e não a janela: assim nunca aparece no ecrã de cima. O escuro atrás fica no sítio, e aparece e desaparece aos poucos.
    private var hiddenFrame: NSRect { NSRect(x: 0, y: frame.height, width: frame.width, height: frame.height) }

    private func slide(to target: NSRect, animated: Bool = true, done: @escaping () -> Void) {
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = !animated || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : 0.35
            context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            content.animator().frame = target
            shade.animator().alphaValue = isOpen ? 1 : 0
        }, completionHandler: done)
    }
}

/// Um ecrã ligado ao Mac.
struct Display: Equatable {
    let id: UInt32
    let frame: NSRect

    init(id: UInt32, frame: NSRect) { (self.id, self.frame) = (id, frame) }

    init(_ screen: NSScreen) {
        id = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
        frame = screen.frame
    }

    /// Onde o jogo deve ficar: no mesmo ecrã, se ainda existir. Senão, no do rato, ou no primeiro, que é o principal.
    func now(in displays: [Display], mouse: NSPoint) -> Display? {
        displays.first { $0.id == id } ?? displays.first { $0.frame.contains(mouse) } ?? displays.first
    }
}

/// O jogo no meio e o aparelho à volta. Esconde o cursor durante o jogo, mas não nos menus.
private final class OverlayView: NSView {
    let game = SKView()
    private let device = Device()

    override init(frame: NSRect) {
        super.init(frame: frame)
        game.allowsTransparency = true
        addSubview(game)
        addSubview(device)
    }

    required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { true }

    override func setFrameSize(_ size: NSSize) {
        let changed = size != frame.size
        super.setFrameSize(size)
        if changed { arrange() }
    }

    func arrange() {
        device.frame = bounds
        game.frame = Device.gameFrame(in: bounds.size, .current)
        device.needsDisplay = true
    }

    /// Um clique fora do ecrã do aparelho também é para o jogo: o rato move a raquete em qualquer sítio.
    override func hitTest(_ point: NSPoint) -> NSView? { super.hitTest(point) == nil ? nil : game }

    private static let noCursor = NSCursor(image: NSImage(size: NSSize(width: 16, height: 16), flipped: false) { _ in true }, hotSpot: .zero)
    var showsCursor = true {
        didSet {
            guard showsCursor != oldValue else { return }
            window?.invalidateCursorRects(for: self)
            (showsCursor ? NSCursor.arrow : Self.noCursor).set()
        }
    }
    override func resetCursorRects() { addCursorRect(bounds, cursor: showsCursor ? .arrow : Self.noCursor) }
}
