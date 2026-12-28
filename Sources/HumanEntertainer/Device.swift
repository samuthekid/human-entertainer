import AppKit

/// O aparelho à volta do jogo, diferente em cada estilo. O ecrã dele tem sempre a mesma forma, seja qual for o ecrã do Mac.
/// As medidas são as do jogo: o ecrã vai de (0, 0) a (1500, 1000), com o y a crescer para baixo.
final class Device: NSView {
    static let screen = NSRect(x: 0, y: 0, width: GameScene.height * GameScene.aspect, height: GameScene.height)
    /// O que escurece o ecrã do Mac atrás do aparelho. Pouco, para se ver o que lá se passa.
    static var shade: NSColor { NSColor(0x0A0A10, Place.current == .big ? 0.15 : 0) }
    /// Quanto do ecrã do Mac o aparelho grande pode ocupar, em largura e em altura.
    private static let share: CGFloat = 0.82

    /// O aparelho todo, à volta do ecrã.
    private static func body(_ style: Style) -> NSRect {
        switch style {
        case .phone, .night: NSRect(x: -140, y: -150, width: 1780, height: 1290)
        case .handheld: NSRect(x: -270, y: -95, width: 2040, height: 1190)
        case .seventies: NSRect(x: -115, y: -95, width: 2010, height: 1231)
        case .office: NSRect(x: -130, y: -100, width: 1760, height: 1336)
        }
    }

    /// Onde fica o jogo num ecrã do Mac, com o aparelho inteiro e as outras janelas à vista. O y cresce para baixo.
    static func gameFrame(in size: CGSize, _ style: Style, _ place: Place = .current) -> NSRect {
        let body = body(style), area = place.area(in: size), share = place == .big ? share : 0.94
        let scale = max(0.1, share * min(area.width / body.width, area.height / body.height))
        // Medidas certas, para o jogo ficar mesmo 3:2 e sem pontos desfocados.
        let unit = (screen.width * scale / 3).rounded(.down)
        return NSRect(x: (area.midX - body.midX * scale).rounded(), y: (area.midY - body.midY * scale).rounded(), width: unit * 3, height: unit * 2)
    }

    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    private var scale: CGFloat = 1

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        let frame = Self.gameFrame(in: bounds.size, .current)
        scale = frame.width / Self.screen.width
        context.translateBy(x: frame.minX, y: frame.minY)
        context.scaleBy(x: scale, y: scale)
        switch Style.current {
        case .phone: phone(dark: false)
        case .night: phone(dark: true)
        case .handheld: handheld()
        case .seventies: television()
        case .office: monitor()
        }
        // O buraco por onde se vê o jogo, e o vidro por cima.
        let glass = NSBezierPath(roundedRect: Self.screen.insetBy(dx: 1, dy: 1), xRadius: 26, yRadius: 26)
        context.setBlendMode(.clear)
        glass.fill()
        context.setBlendMode(.normal)
        glass.addClip()
        if Style.current == .seventies || Style.current == .office {
            NSGradient(colorsAndLocations: (NSColor(0, 0), 0), (NSColor(0, 0), 0.72), (NSColor(0, 0.38), 1))?.draw(in: Self.screen, relativeCenterPosition: .zero)
        }
        NSGradient(colorsAndLocations: (NSColor(0xFFFFFF, 0.13), 0), (NSColor(0xFFFFFF, 0.03), 0.97), (NSColor(0xFFFFFF, 0), 1))?
            .draw(from: .zero, to: NSPoint(x: 330, y: 495), options: .drawsBeforeStartingLocation)
    }

    // MARK: Aparelhos

    /// Só a zona do ecrã de um telemóvel antigo, vista de perto.
    private func phone(dark: Bool) {
        let shell = dark ? [0x4A4D50, 0x27292B, 0x131415] : [0x4A6188, 0x2E4266, 0x1B2944]
        func outline(_ grow: CGFloat) -> NSBezierPath {
            let p = NSBezierPath(), l = -88 - grow, r = 1588 + grow, t = -92 - grow, b = 1088 + grow
            p.move(to: NSPoint(x: 20, y: t))
            p.curve(to: NSPoint(x: 1480, y: t), controlPoint: NSPoint(x: 750, y: t - 36))
            p.curve(to: NSPoint(x: r + 12, y: 60), controlPoint: NSPoint(x: r + 4, y: t + 10))
            p.curve(to: NSPoint(x: r, y: 950), controlPoint: NSPoint(x: r + 28, y: 520))
            p.curve(to: NSPoint(x: 1450, y: b), controlPoint: NSPoint(x: r - 12, y: b - 10))
            p.curve(to: NSPoint(x: 50, y: b), controlPoint: NSPoint(x: 750, y: b + 36))
            p.curve(to: NSPoint(x: l, y: 950), controlPoint: NSPoint(x: l + 12, y: b - 10))
            p.curve(to: NSPoint(x: l - 12, y: 60), controlPoint: NSPoint(x: l - 28, y: 520))
            p.curve(to: NSPoint(x: 20, y: t), controlPoint: NSPoint(x: l - 4, y: t + 10))
            p.close()
            return p
        }
        fill(outline(32), shell, [0, 0.12, 1], shadow: 34)
        fill(outline(0), dark ? [0x5D6265, 0x2A2D2F] : [0xE9EDF0, 0xB4BCC4, 0x878F98])
        stroke(outline(0), NSColor(0xFFFFFF, 0.3), 5)
        box(-34, -34, 1568, 1068, 54, [dark ? 0x000000 : 0x26301F])
    }

    private func handheld() {
        box(-270, -95, 2040, 1190, 190, [0x3FAFA6, 0x23877F, 0x166059], [0, 0.1, 1], shadow: 34)
        stroke(rounded(-262, -87, 2024, 1174, 182), NSColor(0xFFFFFF, 0.35), 5)
        box(-52, -48, 1604, 1096, 56, [0x0E3B39])
        box(-24, -20, 1548, 1040, 40, [0x1E0F0A])
        // Um disco para o polegar, com um ponto em cada direção.
        circle(-161, 300, 82, [0x0E3B39])
        circle(-161, 300, 70, [0xFFF3DC, 0xF3DDB4, 0xD9B982], shadow: 6)
        circle(-161, 300, 24, [0xD9B982])
        for (x, y) in [(0, -48), (0, 48), (-48, 0), (48, 0)] as [(CGFloat, CGFloat)] { circle(-161 + x, 300 + y, 7, [0x23877F]) }
        // Três botões em coluna.
        for (y, color) in [(200, 0xFF7A59), (310, 0xFFC857), (420, 0xFFF3DC)] as [(CGFloat, Int)] {
            circle(1661, y, 48, [0x0E3B39])
            circle(1661, y, 38, [color], shadow: 5)
        }
        for y in [640, 700] as [CGFloat] { box(-195, y, 68, 26, 13, [0x0E3B39]) }
        for row in 0..<6 { for column in 0..<4 { circle(1616 + CGFloat(column) * 30, 690 + CGFloat(row) * 30, 8, [0x0E3B39]) } }
        circle(-161, 860, 9, [0xFFC857])
    }

    private func television() {
        for x in [60, 1570] as [CGFloat] { box(x, 1080, 150, 56, 8, [0x2A170B], shadow: 20) }
        box(-115, -95, 2010, 1190, 46, [0x8F5A30, 0x744321, 0x4C2A13], shadow: 34)
        grain(rounded(-115, -95, 2010, 1190, 46))
        stroke(rounded(-109, -89, 1998, 1178, 42), NSColor(0xC98D55, 0.45), 5)
        box(-62, -52, 1624, 1104, 74, [0x14100E])
        stroke(rounded(-62, -52, 1624, 1104, 74), NSColor(0xB9AB8D), 7)
        box(-22, -20, 1544, 1040, 48, [0x050404])
        box(1604, -52, 246, 1104, 26, [0x1D1815])
        stroke(rounded(1604, -52, 246, 1104, 26), NSColor(0xB9AB8D), 5)
        for (y, angle) in [(120, -35), (370, 50)] as [(CGFloat, CGFloat)] {
            for i in 0..<12 { turned(rounded(1724, y - 104, 6, 16, 0), CGFloat(i) * 30, 1727, y, [0xD8CBA8]) }
            circle(1727, y, 76, [0x0C0A09])
            circle(1727, y, 68, [0xF4F0E4, 0xB9B2A2, 0x6D675B], shadow: 5)
            turned(rounded(1716, y - 64, 22, 128, 9), angle, 1727, y, [0x4A453C])
        }
        for (i, color) in [0xC8483C, 0xD8B448, 0x3F9A8C].enumerated() { circle(1660 + CGFloat(i) * 67, 530, 21, [color], shadow: 5) }
        for i in 0..<11 { box(1636, 610 + CGFloat(i) * 34, 182, 14, 7, [0x060505]) }
        circle(1727, 1014, 9, [0xFF5A3C])
    }

    private func monitor() {
        box(420, 1150, 660, 70, 16, [0xA59A7D], shadow: 20)
        box(260, 1196, 980, 40, 18, [0xC8BD9F], shadow: 20)
        box(-130, -100, 1760, 1270, 40, [0xECE4CC, 0xD9CFB3, 0xBCB092], [0, 0.08, 1], shadow: 34)
        stroke(rounded(-124, -94, 1748, 1258, 36), NSColor(0xFFFFFF, 0.55), 5)
        box(-58, -46, 1616, 1092, 30, [0x8F866C])
        box(-50, -36, 1600, 1078, 28, [0xC9BFA3])
        box(-22, -18, 1544, 1036, 34, [0x0B0B0B])
        for i in 0..<9 { box(-60 + CGFloat(i) * 34, 1088, 16, 42, 5, [0x9A8F74]) }
        for i in 0..<4 {
            circle(1010 + CGFloat(i) * 66, 1108, 21, [0x8F866C])
            circle(1010 + CGFloat(i) * 66, 1108, 17, [0xCFC5A9])
        }
        circle(1338, 1108, 10, [0x3DFF57])
        box(1400, 1080, 130, 56, 8, [0xD9CFB3])
        stroke(rounded(1400, 1080, 130, 56, 8), NSColor(0x8F866C), 5)
        box(1452, 1096, 26, 24, 4, [0x8F866C])
    }

    // MARK: Peças

    private func rounded(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ radius: CGFloat) -> NSBezierPath {
        NSBezierPath(roundedRect: NSRect(x: x, y: y, width: w, height: h), xRadius: radius, yRadius: radius)
    }

    private func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ radius: CGFloat, _ colors: [Int], _ stops: [CGFloat]? = nil, shadow: CGFloat = 0) {
        fill(rounded(x, y, w, h, radius), colors, stops, shadow: shadow)
    }

    /// Com várias cores, a luz vem de cima, à esquerda.
    private func circle(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, _ colors: [Int], shadow: CGFloat = 0) {
        let path = NSBezierPath(ovalIn: NSRect(x: x - radius, y: y - radius, width: 2 * radius, height: 2 * radius))
        fill(path, [colors.last!], shadow: shadow)
        if colors.count > 1 { NSGradient(colors: colors.map { NSColor($0) })?.draw(in: path, relativeCenterPosition: NSPoint(x: -0.3, y: -0.4)) }
    }

    /// Uma cor, ou várias de cima para baixo.
    private func fill(_ path: NSBezierPath, _ colors: [Int], _ stops: [CGFloat]? = nil, shadow: CGFloat = 0) {
        NSGraphicsContext.saveGraphicsState()
        if shadow > 0 {
            // As sombras não seguem a escala do desenho.
            let soft = NSShadow()
            soft.shadowColor = NSColor(0, 0.55)
            soft.shadowBlurRadius = 2 * shadow * scale
            soft.shadowOffset = NSSize(width: 0, height: -0.8 * shadow * scale)
            soft.set()
        }
        NSColor(colors[0]).setFill()
        path.fill()
        NSGraphicsContext.restoreGraphicsState()
        guard colors.count > 1 else { return }
        let even = colors.indices.map { CGFloat($0) / CGFloat(colors.count - 1) }
        NSGradient(colors: colors.map { NSColor($0) }, atLocations: stops ?? even, colorSpace: .sRGB)?.draw(in: path, angle: 90)
    }

    private func stroke(_ path: NSBezierPath, _ color: NSColor, _ width: CGFloat) {
        color.setStroke()
        path.lineWidth = width
        path.stroke()
    }

    /// Uma peça rodada à volta de um ponto.
    private func turned(_ path: NSBezierPath, _ degrees: CGFloat, _ x: CGFloat, _ y: CGFloat, _ colors: [Int]) {
        var turn = AffineTransform(translationByX: x, byY: y)
        turn.rotate(byDegrees: degrees)
        turn.translate(x: -x, y: -y)
        path.transform(using: turn)
        fill(path, colors)
    }

    private func text(_ string: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat, _ color: Int) {
        let line = NSAttributedString(string: string, attributes: [.font: NSFont.systemFont(ofSize: size, weight: .bold), .foregroundColor: NSColor(color), .kern: 2])
        let box = line.size()
        line.draw(at: NSPoint(x: x - box.width / 2, y: y - box.height / 2))
    }

    /// Os veios da madeira.
    private func grain(_ area: NSBezierPath) {
        NSGraphicsContext.saveGraphicsState()
        area.addClip()
        var random = Seeded(state: 8)
        for _ in 0..<420 {
            let y = CGFloat.random(in: -95...1095, using: &random), x = CGFloat.random(in: -500...1800, using: &random)
            let length = CGFloat.random(in: 250...1100, using: &random), bend = CGFloat.random(in: -7...7, using: &random)
            let line = NSBezierPath()
            line.move(to: NSPoint(x: x, y: y))
            line.curve(to: NSPoint(x: x + length, y: y + bend / 2), controlPoint1: NSPoint(x: x + length / 3, y: y + bend), controlPoint2: NSPoint(x: x + length * 2 / 3, y: y - bend))
            line.lineCapStyle = .round
            stroke(line, NSColor(Bool.random(using: &random) ? 0x23100A : 0x3A1D0C, .random(in: 0.08...0.3, using: &random)), .random(in: 1...5, using: &random))
        }
        NSGraphicsContext.restoreGraphicsState()
    }
}
