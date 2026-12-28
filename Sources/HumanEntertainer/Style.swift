import SpriteKit

/// Os estilos que se escolhem no menu. Todos os jogos se desenham com as peças de `Paint`, que mudam com o estilo.
enum Style: String, CaseIterable {
    case phone, night, handheld, seventies, office

    static var current = Style(rawValue: UserDefaults.standard.string(forKey: "style") ?? "") ?? .phone {
        didSet {
            UserDefaults.standard.set(current.rawValue, forKey: "style")
            Paint.forget()
        }
    }

    var title: String {
        switch self {
        case .phone: t("Ecrã de telemóvel")
        case .night: t("Ecrã de telemóvel escuro")
        case .handheld: t("Consola portátil")
        case .seventies: t("Consola dos anos 70")
        case .office: t("Escritório de 1995")
        }
    }

    /// O nome curto, para os botões do ecrã inicial.
    var short: String {
        switch self {
        case .phone: t("Telemóvel")
        case .night: t("Telemóvel escuro")
        case .handheld: t("Portátil")
        case .seventies: t("Anos 70")
        case .office: "1995"
        }
    }

    /// Os ecrãs de telemóvel, com uma cor de pontos e uma de fundo. As peças deles estão em `LCD`.
    var isLCD: Bool { self == .phone || self == .night }
    static let phoneInk = NSColor(0x43523D), phonePaper = NSColor(0xC7F0D8), nightInk = NSColor(0x4BE070), nightPaper = NSColor(0x000000)

    /// O ecrã do aparelho deixa ver o Mac por trás, para acompanhar o trabalho a jogar. 1 tapa tudo.
    /// O telemóvel tapa mais, porque as peças dele são escuras e perdiam-se em cima de uma janela escura.
    var opacity: CGFloat { self == .phone ? 0.6 : 0.5 }

    /// O que está atrás do jogo. Só o Escritório muda de um para outro.
    enum Backdrop { case dark, sky, desk }

    func background(_ backdrop: Backdrop) -> NSColor {
        switch self {
        case .phone: Self.phonePaper
        case .night: Self.nightPaper
        case .handheld: NSColor(0xF2B04A)
        case .seventies: NSColor(0x191014)
        case .office: backdrop == .dark ? .black : NSColor(backdrop == .sky ? 0x7FC8E8 : 0x008080)
        }
    }

    /// A cor das letras e das linhas soltas, em cima do fundo.
    func ink(_ backdrop: Backdrop) -> NSColor {
        switch self {
        case .phone: Self.phoneInk
        case .night: Self.nightInk
        case .handheld: NSColor(0x33190F)
        case .seventies: NSColor(0xF0DFB8)
        case .office: backdrop == .sky ? .black : .white
        }
    }

    /// A cor das letras dentro de um painel ou botão.
    func panelInk(selected: Bool = false) -> NSColor {
        switch self {
        case .phone: selected ? Self.phonePaper : Self.phoneInk
        case .night: selected ? Self.nightPaper : Self.nightInk
        case .handheld: NSColor(0x33190F)
        case .seventies: NSColor(selected ? 0x191014 : 0xF0DFB8)
        case .office: .black
        }
    }

    var barInk: NSColor {
        switch self {
        case .phone: Self.phoneInk
        case .night: Self.nightInk
        case .handheld: NSColor(0xFFE3A6)
        case .seventies: NSColor(0xF0DFB8)
        case .office: .black
        }
    }

    var fontName: String {
        switch self {
        case .phone, .night: "Jersey10-Regular"
        case .handheld: "Silkscreen-Regular"
        case .seventies: "Futura-Bold"
        case .office: "Tahoma-Bold"
        }
    }

    /// As letras têm larguras diferentes. Isto acerta-as.
    var fontScale: CGFloat {
        switch self {
        case .phone, .night: 1.5
        case .handheld: 0.95
        case .seventies: 1.05
        case .office: 0.98
        }
    }

    /// O tamanho certo das letras. As dos telemóveis têm pixéis: cada um fica com um número certo de meios pontos.
    func fontSize(_ size: CGFloat) -> CGFloat {
        guard isLCD else { return size * fontScale }
        let pixel: CGFloat = 75 / 1400
        return max(1, (size * fontScale * pixel * 2).rounded()) / 2 / pixel
    }

    /// As cores das peças.
    var colors: [NSColor] {
        switch self {
        case .phone, .night: [ink(.dark)]
        case .handheld: [0xFFE3A6, 0xB9672B, 0xF2B04A, 0xFFE3A6].map { NSColor($0) }
        case .seventies: [0xC8483C, 0xD9803A, 0xD8B448, 0x6EA04C, 0x3F9A8C, 0x4A78B8, 0x8A5AA8].map { NSColor($0) }
        case .office: [0x00B7C3, 0xFFD800, 0xA040C0, 0x20A020, 0xE02020, 0xFF8C00, 0x2040E0].map { NSColor($0) }
        }
    }
}

extension NSColor {
    convenience init(_ hex: Int, _ alpha: CGFloat = 1) {
        self.init(srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: alpha)
    }
}

/// Pinta uma textura. Aqui o y cresce para baixo, a partir do canto de cima, à esquerda.
struct Brush {
    let context: CGContext
    let size: CGSize

    func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: NSColor) {
        context.setFillColor(color.cgColor)
        context.fill(CGRect(x: x, y: size.height - y - h, width: w, height: h))
    }

    func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: NSColor, _ t: CGFloat) {
        rect(x, y, w, t, color)
        rect(x, y + h - t, w, t, color)
        rect(x, y, t, h, color)
        rect(x + w - t, y, t, h, color)
    }

    /// O relevo dos botões do escritório: claro em cima e à esquerda, escuro em baixo e à direita. Ao contrário, parece carregado.
    func bevel(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: NSColor = NSColor(0xC0C0C0), _ t: CGFloat = 4, sunken: Bool = false) {
        let light = NSColor(0xFFFFFF, 0.95), dark = NSColor(0x464646, 0.9)
        rect(x, y, w, h, color)
        rect(x, y, w, t, sunken ? dark : light)
        rect(x, y, t, h, sunken ? dark : light)
        rect(x, y + h - t, w, t, sunken ? light : dark)
        rect(x + w - t, y, t, h, sunken ? light : dark)
    }

    func stripes(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) {
        for (i, color) in Style.seventies.colors.enumerated() { rect(x, y + CGFloat(i) * h / 7, w, h / 7 + 0.3, color) }
    }

    /// Pixéis de uma cor, onde há um "#".
    func pixels(_ rows: [String], _ x: CGFloat, _ y: CGFloat, _ p: CGFloat, _ color: (Int, Int) -> NSColor?) {
        // Um pouco maior, para não haver riscos entre pixéis. Nos telemóveis cada ponto já é exato.
        let side = Style.current.isLCD ? p : p + 0.2
        for (j, row) in rows.enumerated() {
            for (i, c) in row.enumerated() where c == "#" {
                if let color = color(i, j) { rect(x + CGFloat(i) * p, y + CGFloat(j) * p, side, side, color) }
            }
        }
    }

    /// Letras centradas em altura pelas maiúsculas.
    func text(_ string: String, _ x: CGFloat, _ y: CGFloat, _ height: CGFloat, _ color: NSColor, centered: Bool = true) {
        let style = Style.current
        let font = NSFont(name: style.fontName, size: style.fontSize(height)) ?? .boldSystemFont(ofSize: height)
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: string, attributes: [.font: font, .foregroundColor: color]))
        let width = CTLineGetTypographicBounds(line, nil, nil, nil)
        context.textPosition = CGPoint(x: centered ? x - width / 2 : x, y: size.height - y - font.capHeight / 2)
        CTLineDraw(line, context)
    }
}

/// As peças com que se desenham todos os jogos, no estilo escolhido.
enum Paint {
    private static var textures: [String: SKTexture] = [:]
    /// Em negativo: a tinta e o papel trocam. Só os telemóveis usam, no mosaico escolhido.
    static var inverted = false

    static func forget() { textures = [:] }

    private static var style: Style { .current }
    static var ink: NSColor { inverted ? style.background(.dark) : style.ink(.dark) }
    static var paper: NSColor { inverted ? style.ink(.dark) : style.background(.dark) }
    // Os quatro verdes, do mais claro para o mais escuro.
    private static let light = NSColor(0xFFE3A6), middle = NSColor(0xF2B04A), shade = NSColor(0xB9672B), dark = NSColor(0x33190F)
    private static let cream = NSColor(0xF0DFB8), night = NSColor(0x191014), plum = NSColor(0x32212A)
    private static let gray = NSColor(0xC0C0C0)

    /// Uma textura guardada. Sem `key`, faz uma nova de cada vez.
    static func texture(_ key: String?, _ size: CGSize, scale: CGFloat = 3, _ paint: (Brush) -> Void) -> SKTexture {
        let key = key.map { "\($0) \(size.width)x\(size.height) \(inverted)" }
        if let key, let known = textures[key] { return known }
        let context = CGContext(data: nil, width: max(1, Int((size.width * scale).rounded(.up))), height: max(1, Int((size.height * scale).rounded(.up))),
                                bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.scaleBy(x: scale, y: scale)
        paint(Brush(context: context, size: size))
        let texture = SKTexture(cgImage: context.makeImage()!)
        if scale < 1 || style.isLCD { texture.filteringMode = .nearest }
        if let key { textures[key] = texture }
        return texture
    }

    static func node(_ texture: SKTexture, _ size: CGSize) -> SKSpriteNode { SKSpriteNode(texture: texture, size: size) }

    // MARK: Blocos

    /// Um bloco: tijolos, peças que caem, cobra.
    static func block(_ size: CGSize, _ kind: Int) -> SKTexture {
        if style.isLCD { return LCD.block(size, kind) }
        return texture("block\(kind)", size) { b in
            let w = size.width, h = size.height, u = h / 4
            switch style {
            case .phone, .night: break
            case .handheld:
                let pair = [(light, middle), (shade, light), (middle, shade), (light, shade)][kind % 4], o = u / 2
                b.rect(0, 0, w, h, dark)
                b.rect(o, o, w - 2 * o, h - 2 * o, pair.0)
                b.rect(o, h - o - u, w - 2 * o, u, pair.1)
                b.rect(w - o - u, o, u, h - 2 * o, pair.1)
                b.rect(u, u, u, u, light)
            case .seventies:
                b.rect(0, 0, w - 1.5, h - 1.5, style.colors[kind % 7])
                b.rect(0, 0, w - 1.5, h / 4, NSColor(0xFFF0C8, 0.28))
            case .office: b.bevel(0, 0, w, h, style.colors[kind % 7], h * 0.13)
            }
        }
    }

    /// Raquetes.
    static func bar(_ size: CGSize) -> SKTexture {
        if style.isLCD { return LCD.solid() }
        return texture("bar", size) { b in
            let w = size.width, h = size.height
            switch style {
            case .phone, .night: break
            case .handheld:
                b.rect(0, 0, w, h, dark)
                b.rect(4, 4, w - 8, h - 8, light)
            case .seventies: b.rect(0, 0, w, h, cream)
            case .office: b.bevel(0, 0, w, h, NSColor(0x2040E0), 3)
            }
        }
    }

    /// Bolas e tiros soltos: quadrados, como nos jogos antigos.
    static func ball(_ side: CGFloat) -> SKTexture {
        if style.isLCD { return LCD.ball(side) }
        return texture("ball", CGSize(width: side, height: side)) { b in
            switch style {
            case .phone, .night: break
            case .handheld:
                b.rect(0, 0, side, side, dark)
                b.rect(side * 0.2, side * 0.2, side * 0.6, side * 0.6, light)
            case .seventies: b.rect(0, 0, side, side, NSColor(0xFFF3D0))
            case .office: b.rect(0, 0, side, side, NSColor(0xFF4040))
            }
        }
    }

    // MARK: Desenhos em pixéis

    /// O contorno escuro da Consola portátil sai para fora do desenho.
    private static func pad(_ p: CGFloat) -> CGFloat { style == .handheld ? min(p, 8) : style == .office ? p / 2 : 0 }

    /// O `kind` escolhe as cores: 9 é a nave do jogador, 8 tem todas as cores (chefes), e `plain` é só a cor das letras.
    static let plain = -1
    static func pixels(_ rows: [String], _ p: CGFloat, _ kind: Int) -> SKTexture {
        if style.isLCD { return LCD.pixels(rows) }
        let o = pad(p), count = rows.count
        let size = CGSize(width: CGFloat(rows[0].count) * p + 2 * o, height: CGFloat(count) * p + 2 * o)
        return texture("pixels\(kind)\(p)" + rows.joined(separator: "/"), size) { b in
            if kind == plain { return b.pixels(rows, o, o, p) { _, _ in style.ink(.dark) } }
            switch style {
            case .phone, .night: break
            case .handheld:
                for (dx, dy) in [(-o, 0), (o, 0), (0, -o), (0, o)] { b.pixels(rows, o + dx, o + dy, p) { _, _ in dark } }
                // Os buracos ficam escuros, para se ver bem em cima de tudo.
                for (j, row) in rows.enumerated() {
                    let filled = row.enumerated().filter { $0.element == "#" }.map(\.offset)
                    guard let a = filled.first, let z = filled.last else { continue }
                    b.rect(o + CGFloat(a) * p, o + CGFloat(j) * p, CGFloat(z - a + 1) * p, p, dark)
                }
                b.pixels(rows, o, o, p) { _, j in kind == 8 || kind == 9 ? (j * 20 < count * 11 ? light : middle) : j * 20 < count * 11 ? light : shade }
            case .seventies:
                let c = style.colors
                let ramp = kind == 9 ? [NSColor(0xFFF3D0), cream, c[2], c[1]] : kind == 8 ? c : (0..<3).map { c[(kind + $0) % 7] }
                b.pixels(rows, 0, 0, p) { _, j in ramp[j * ramp.count / count] }
            case .office:
                b.pixels(rows, o * 2, o * 2, p) { _, _ in NSColor(0x000000, 0.6) }
                let color = kind == 9 ? NSColor(0xE0E0E0) : style.colors[kind == 8 ? 4 : kind % 7]
                b.pixels(rows, o, o, p) { _, j in j * 3 < count ? .white : color }
            }
        }
    }

    /// Um desenho em pixéis. A posição é o canto de baixo, à esquerda, ou o centro.
    static func sprite(_ rows: [String], _ p: CGFloat, _ kind: Int, centered: Bool = false) -> SKSpriteNode {
        let o = pad(p), w = CGFloat(rows[0].count) * p + 2 * o, h = CGFloat(rows.count) * p + 2 * o
        let node = node(pixels(rows, p, kind), CGSize(width: w, height: h))
        if !centered { node.anchorPoint = CGPoint(x: o / w, y: o / h) }
        return node
    }

    /// Uma rocha em pixéis, diferente para cada `seed`.
    static func rock(_ radius: CGFloat, _ seed: Int) -> SKSpriteNode {
        var random = Seeded(state: UInt64(seed + 1))
        let corners = (0..<11).map { i -> CGPoint in
            let a = CGFloat(i) / 11 * 2 * .pi, r = radius * CGFloat.random(in: 0.75...1.1, using: &random)
            return CGPoint(x: cos(a) * r, y: sin(a) * r)
        }
        let path = CGMutablePath()
        path.addLines(between: corners)
        path.closeSubpath()
        let p: CGFloat = radius > 60 ? 8 : radius > 30 ? 6 : 5, half = (radius * 1.1 / p).rounded(.up), n = Int(half) * 2, side = CGFloat(n) * p
        func inside(_ i: Int, _ j: Int) -> Bool { path.contains(CGPoint(x: (CGFloat(i) - half + 0.5) * p, y: (CGFloat(j) - half + 0.5) * p)) }
        let area = CGSize(width: side, height: side)
        if style.isLCD { return node(LCD.rock(n, seed, inside: inside), area) }
        return node(texture("rock\(seed)", CGSize(width: side, height: side)) { b in
            for j in 0..<n {
                for i in 0..<n where inside(i, j) {
                    let edge = !inside(i - 1, j) || !inside(i + 1, j) || !inside(i, j - 1) || !inside(i, j + 1), lit = i + j < n
                    let color: NSColor? = switch style {
                    case .phone, .night: nil
                    case .handheld: edge ? dark : lit ? light : shade
                    case .seventies: style.colors[(j / 2 + seed) % 7]
                    case .office: edge ? (lit ? .white : NSColor(0x505050)) : NSColor(0xA0A0A0)
                    }
                    if let color { b.rect(CGFloat(i) * p, CGFloat(j) * p, p + 0.2, p + 0.2, color) }
                }
            }
        }, CGSize(width: side, height: side))
    }

    static let flag = ["#..", "###", "###", "#..", "#.."]
    static let mine = ["#.#.#", ".###.", "#####", ".###.", "#.#.#"]
    /// Um símbolo pequeno, da cor das letras ao lado.
    static func icon(_ rows: [String], _ p: CGFloat, _ color: NSColor) -> SKSpriteNode {
        let size = CGSize(width: CGFloat(rows[0].count) * p, height: CGFloat(rows.count) * p)
        return node(texture(nil, size) { $0.pixels(rows, 0, 0, p) { _, _ in color } }, size)
    }

    static let heart = [".#.#.", "#####", "#####", ".###.", "..#.."]

    // MARK: Minas e 2048

    enum Cell: Equatable { case closed, flag, mine, open(Int) }

    static func cell(_ side: CGFloat, _ cell: Cell, row: Int) -> SKTexture {
        if style.isLCD { return LCD.cell(cell) }
        return texture("cell\(cell)\(style == .seventies ? row % 7 : 0)", CGSize(width: side, height: side)) { b in
            let s = side, u = s / 10, p = s * 0.11
            func mark(_ rows: [String], _ color: NSColor) {
                b.pixels(rows, s / 2 - CGFloat(rows[0].count) * p / 2, s / 2 - CGFloat(rows.count) * p / 2, p) { _, _ in color }
            }
            func number(_ n: Int, _ color: NSColor) { if n > 0 { b.text("\(n)", s / 2, s / 2, s * 0.52, color) } }
            switch style {
            case .phone, .night: break
            case .handheld:
                if case .open(let n) = cell {
                    b.rect(0, 0, s, s, shade)
                    b.rect(u / 2, u / 2, s - u / 2, s - u / 2, light)
                    number(n, dark)
                } else {
                    b.rect(0, 0, s, s, dark)
                    b.rect(u / 2, u / 2, s - u, s - u, cell == .mine ? shade : middle)
                    b.rect(u / 2, u / 2, s - u, u, light)
                    b.rect(u / 2, u / 2, u, s - u, light)
                    b.rect(u / 2, s - 1.5 * u, s - u, u, shade)
                    b.rect(s - 1.5 * u, u / 2, u, s - u, shade)
                    if cell == .flag { mark(flag, dark) }
                    if cell == .mine { mark(mine, light) }
                }
            case .seventies:
                if case .open(let n) = cell {
                    b.rect(0, 0, s - 3, s - 3, NSColor(0x2A1C23))
                    number(n, cream)
                } else {
                    b.rect(0, 0, s - 3, s - 3, cell == .mine ? cream : style.colors[row % 7])
                    if cell == .flag { mark(flag, NSColor(0xFFF3D0)) }
                    if cell == .mine { mark(mine, NSColor(0xC8483C)) }
                }
            case .office:
                if case .open(let n) = cell {
                    b.rect(0, 0, s, s, NSColor(0x808080))
                    b.rect(1.5, 1.5, s - 1.5, s - 1.5, gray)
                    number(n, [0x0000FF, 0x008000, 0xFF0000, 0x000080, 0x800000, 0x008080, 0x000000, 0x808080].map { NSColor($0) }[max(n, 1) - 1])
                } else if cell == .mine {
                    b.rect(0, 0, s, s, NSColor(0xFF0000))
                    mark(mine, .black)
                } else {
                    b.bevel(0, 0, s, s, gray, s * 0.1)
                    if cell == .flag { mark(flag, NSColor(0xE00000)) }
                }
            }
        }
    }

    /// Uma peça do 2048. O valor 0 é um lugar vazio.
    static func tile(_ side: CGFloat, _ value: Int) -> SKTexture {
        if style.isLCD { return LCD.tile(value) }
        return texture("tile\(value)", CGSize(width: side, height: side)) { b in
            let s = side, u = s / 19, step = value == 0 ? 0 : value.trailingZeroBitCount
            let text = "\(value)", height = s * [0.42, 0.42, 0.42, 0.33, 0.26, 0.21, 0.18][min(text.count, 6)]
            switch style {
            case .phone, .night: break
            case .handheld:
                b.rect(0, 0, s, s, dark)
                b.rect(u, u, s - 2 * u, s - 2 * u, [shade, light, light, middle, middle, shade, dark][min(step, 6)])
                guard value > 0 else { return }
                b.rect(u, s - 3 * u, s - 2 * u, 2 * u, step > 4 ? (step > 5 ? shade : dark) : shade)
                b.text(text, s / 2, s / 2 - u, height, step > 4 ? light : dark)
            case .seventies:
                guard value > 0 else { return b.rect(0, 0, s, s, night) }
                let c = style.colors
                b.rect(0, 0, s, s, [cream, c[2], c[1], c[0], c[6], c[5], c[4], c[3]][(step - 1) % 8])
                for i in 0..<3 { b.rect(0, s - (2 + CGFloat(i) * 1.6) * u, s, 0.7 * u, NSColor(0x191014, 0.28)) }
                b.text(text, s / 2, s / 2 - 1.5 * u, height, night)
            case .office:
                guard value > 0 else { return b.bevel(0, 0, s, s, NSColor(0xA8A8A8), u / 2, sunken: true) }
                b.bevel(0, 0, s, s, [0xC0C0C0, 0xE8DCA0, 0xFFD800, 0xFF8C00, 0xE04040, 0x00A0A8, 0xA040C0, 0x20A020].map { NSColor($0) }[(step - 1) % 8], u)
                b.text(text, s / 2, s / 2, height, .black)
            }
        }
    }

    // MARK: Voa

    /// Um cano com a boca em baixo. Virado ao contrário serve para o de baixo.
    static func pipe(_ size: CGSize, mouthUp: Bool) -> SKTexture {
        if style.isLCD { return LCD.pipe(size, mouthUp: mouthUp) }
        return texture("pipe\(mouthUp)", size) { b in
            let w = size.width, h = size.height, u = w / 18, cap = 5 * u, y = mouthUp ? 0 : h - cap
            func part(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ closed: Bool) {
                switch style {
                case .phone, .night: break
                case .handheld:
                    b.rect(x, y, w, h, dark)
                    let top = closed ? u : 0
                    b.rect(x + u, y + top, w - 2 * u, h - 2 * top, shade)
                    b.rect(x + 2 * u, y + top, 3 * u, h - 2 * top, light)
                    b.rect(x + 5 * u, y + top, 2 * u, h - 2 * top, middle)
                case .seventies:
                    var row = 0
                    while CGFloat(row) * 3 * u < h {
                        let top = CGFloat(row) * 3 * u
                        // As cores contam a partir da boca, para os dois canos serem iguais.
                        b.rect(x, y + (mouthUp ? top : h - top - 3 * u), w, 3 * u + 0.3, style.colors[3 + row % 4])
                        row += 1
                    }
                case .office: b.bevel(x, y, w, h, NSColor(0x20A020), u * 0.9)
                }
            }
            if style == .seventies { return part(0, 0, w, h, false) }
            part(2 * u, mouthUp ? cap : 0, w - 4 * u, h - cap, false)
            part(0, y, w, cap, true)
        }
    }

    static func ground(_ size: CGSize) -> SKTexture {
        if style.isLCD { return LCD.ground(size) }
        return texture("ground", size, scale: 2) { b in
            let w = size.width, h = size.height
            switch style {
            case .phone, .night: break
            case .handheld:
                b.rect(0, 0, w, h, dark)
                for j in 0..<Int(h / 20) {
                    for i in -1..<Int(w / 48) + 1 {
                        let x = CGFloat(i) * 48 + CGFloat(j % 2) * 24, y = CGFloat(j) * 20 + 3
                        b.rect(x, y, 44, 16, shade)
                        b.rect(x, y, 44, 4, light)
                    }
                }
            case .seventies: b.stripes(0, 0, w, h)
            case .office: b.bevel(-10, 0, w + 20, h, NSColor(0xC08040), 5)
            }
        }
    }

    // MARK: Painéis e fundo

    /// Botões, mosaicos e avisos.
    static func panel(_ size: CGSize, selected: Bool = false, saved: Bool = true) -> SKTexture {
        if style.isLCD { return LCD.panel(size, selected: selected, saved: saved) }
        return texture(saved ? "panel\(selected)" : nil, size) { b in
            let w = size.width, h = size.height, u: CGFloat = 6
            switch style {
            case .phone, .night: break
            case .handheld:
                b.rect(u, 0, w - 2 * u, h, dark)
                b.rect(0, u, w, h - 2 * u, dark)
                b.rect(u, u, w - 2 * u, h - 2 * u, selected ? light : middle)
                if selected { b.box(1.7 * u, 1.7 * u, w - 3.4 * u, h - 3.4 * u, shade, u / 2) }
            case .seventies:
                b.rect(0, 0, w, h, selected ? cream : plum)
                if selected { b.stripes(0, h - 12, w, 12) }
            case .office:
                b.bevel(0, 0, w, h, NSColor(selected ? 0xDCDCDC : 0xC0C0C0), 4, sunken: selected)
                if selected {
                    b.context.setLineDash(phase: 0, lengths: [3, 3])
                    b.context.setLineWidth(2)
                    b.context.stroke(CGRect(x: 10, y: 10, width: w - 20, height: h - 20))
                }
            }
        }
    }

    /// A caixa à volta de um tabuleiro. No Escritório é uma janela, com o nome em cima.
    /// `hole` abre a janela no sítio do tabuleiro, para se ver o fundo, com este tanto de preto.
    static func board(_ field: CGRect, title: String, sides: CGFloat = 0, hole: CGFloat? = nil) -> SKNode {
        let edge: CGFloat = 10, bar: CGFloat = style == .office ? 30 : 0
        // As margens dos lados só contam para a janela do Escritório.
        let wide = style == .office ? sides : 0
        let outer = CGRect(x: field.minX - edge - wide, y: field.minY - edge, width: field.width + 2 * (edge + wide), height: field.height + 2 * edge + bar)
        let node = node(style.isLCD ? LCD.board(outer.size) : texture("board\(title)", outer.size, scale: 2) { b in
            let w = outer.width, h = outer.height
            switch style {
            case .phone, .night: break
            case .handheld:
                b.rect(6, 0, w - 12, h, style.ink(.dark))
                b.rect(0, 6, w, h - 12, style.ink(.dark))
                b.context.clear(CGRect(x: 6, y: 6, width: w - 12, height: h - 12))
            case .seventies:
                b.rect(0, 0, w, h, plum.withAlphaComponent(0.6))
                // Sem uma borda, a parede perde-se no fundo transparente.
                b.box(0, 0, w, h, NSColor(0x7A5566), 6)
            case .office:
                b.bevel(0, 0, w, h)
                b.rect(5, 5, w - 10, bar - 1, NSColor(0x000080))
                b.text(title, 14, 5 + bar / 2, 18, .white, centered: false)
                for i in 0..<3 {
                    let x = w - 32 - CGFloat(i) * 27
                    b.bevel(x, 8, 24, bar - 7, gray, 2)
                    if i == 0 { b.text("×", x + 12, 7 + bar / 2 - 2, 18, .black) }
                }
                if let hole {
                    b.context.clear(CGRect(x: edge + wide, y: edge, width: field.width, height: field.height))
                    b.rect(edge + wide, bar + edge, field.width, field.height, NSColor(0x000000, hole))
                }
            }
        }, outer.size)
        node.position = CGPoint(x: outer.midX, y: outer.midY)
        node.zPosition = -2
        return node
    }

    /// O fundo e a barra de cima.
    static func addBackdrop(to scene: SKScene, _ backdrop: Style.Backdrop, bar hasBar: Bool) {
        let size = scene.size, middle = CGPoint(x: size.width / 2, y: size.height / 2)
        scene.backgroundColor = .clear
        let back = SKSpriteNode(color: style.background(backdrop).withAlphaComponent(style.opacity), size: size)
        back.position = middle
        back.zPosition = -11
        scene.addChild(back)
        if style == .handheld {
            // Uma textura com um ponto por cada quadradinho.
            let dots = node(texture("dots", size, scale: 1 / 8) { b in
                for j in 0..<Int(size.height / 64) + 1 {
                    for i in 0..<Int(size.width / 64) + 1 { b.rect(CGFloat(i) * 64 + CGFloat(j % 2) * 32, CGFloat(j) * 64, 8, 8, NSColor(0xE09E3A)) }
                }
            }, size)
            dots.alpha = style.opacity
            dots.position = middle
            dots.zPosition = -10
            scene.addChild(dots)
        }
        if hasBar {
            let height = size.height - 890
            let bar = node(style.isLCD ? LCD.top(CGSize(width: size.width, height: height)) : texture("top", CGSize(width: size.width, height: height), scale: 2) { b in
                switch style {
                case .phone, .night: break
                case .handheld:
                    b.rect(0, 0, size.width, height, dark)
                    b.rect(0, height - 6, size.width, 6, light)
                case .seventies:
                    b.rect(0, 0, size.width, height, night)
                    b.stripes(0, height - 14, size.width, 14)
                case .office:
                    b.bevel(0, 0, size.width, height)
                    b.bevel(size.width - 520, 34, 490, 58, gray, 4, sunken: true)
                    b.bevel(30, 34, 160, 58, .black, 4, sunken: true)
                }
            }, CGSize(width: size.width, height: height))
            bar.position = CGPoint(x: middle.x, y: 890 + height / 2)
            bar.zPosition = 4
            scene.addChild(bar)
        }
    }
}

/// Texturas desenhadas de novo em cada imagem, com os mesmos nós.
final class Stamps: SKNode {
    private var nodes: [SKSpriteNode] = []

    func draw(_ items: [(rect: CGRect, texture: SKTexture, alpha: CGFloat)]) {
        while nodes.count < items.count {
            let node = SKSpriteNode()
            node.anchorPoint = .zero
            addChild(node)
            nodes.append(node)
        }
        for (i, node) in nodes.enumerated() {
            node.isHidden = i >= items.count
            guard i < items.count else { continue }
            node.texture = items[i].texture
            node.position = items[i].rect.origin
            node.size = items[i].rect.size
            node.alpha = items[i].alpha
        }
    }
}
