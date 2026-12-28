import SpriteKit

/// As peças dos dois ecrãs de telemóvel. Cada uma é um desenho pequeno, ponto a ponto, aumentado sem suavizar.
enum LCD {
    private static var ink: NSColor { Paint.ink }
    private static var paper: NSColor { Paint.paper }

    /// Um desenho com `w` × `h` pontos. Cada ponto é um pixel da textura.
    private static func dots(_ key: String?, _ w: Int, _ h: Int, _ paint: (Brush) -> Void) -> SKTexture {
        Paint.texture(key, CGSize(width: max(1, w), height: max(1, h)), scale: 1, paint)
    }

    private static func count(_ length: CGFloat, _ dot: CGFloat) -> Int { max(1, Int((length / dot).rounded())) }

    /// Só a linha de fora, com os cantos cortados.
    private static func outline(_ b: Brush, _ color: NSColor) {
        let w = b.size.width, h = b.size.height
        b.rect(1, 0, w - 2, 1, color)
        b.rect(1, h - 1, w - 2, 1, color)
        b.rect(0, 1, 1, h - 2, color)
        b.rect(w - 1, 1, 1, h - 2, color)
    }

    private static func fill(_ b: Brush, _ color: NSColor) {
        let w = b.size.width, h = b.size.height
        b.rect(1, 0, w - 2, h, color)
        b.rect(0, 1, w, h - 2, color)
    }

    /// Meio-tom: um ponto sim, um ponto não.
    private static func dither(_ b: Brush, _ x: Int, _ y: Int, _ w: Int, _ h: Int, _ color: NSColor) {
        for j in y..<max(y, y + h) { for i in x..<max(x, x + w) where (i + j) % 2 == 0 { b.rect(CGFloat(i), CGFloat(j), 1, 1, color) } }
    }

    // MARK: Peças

    private static let squares = [
        [".##.", "####", "####", ".##."], ["####", "#..#", "#..#", "####"], ["####", "#.##", "####", "####"], ["####", "####", "####", "####"],
        ["#.#.", ".#.#", "#.#.", ".#.#"], ["####", "##.#", "#.##", "####"], ["#..#", ".##.", ".##.", "#..#"],
    ]

    static func block(_ size: CGSize, _ kind: Int) -> SKTexture {
        // Quadrados: 4 × 4 pontos e um de intervalo.
        if size.width == size.height { return dots("block\(kind)", 5, 5) { $0.pixels(squares[kind % 7], 0, 0, 1) { _, _ in ink } } }
        let h = 4, w = count(size.width, size.height / 4)
        return dots("brick\(kind % 3)", w, h) { b in
            b.rect(0, 0, CGFloat(w), CGFloat(h), ink)
            guard kind % 3 > 0 else { return }
            b.rect(1, 1, CGFloat(w - 2), CGFloat(h - 2), paper)
            if kind % 3 == 1 { dither(b, 1, 1, w - 2, h - 2, ink) }
        }
    }

    static func solid() -> SKTexture { dots("solid", 1, 1) { $0.rect(0, 0, 1, 1, ink) } }

    static func ball(_ side: CGFloat) -> SKTexture { side < 12 ? solid() : dots("ball", 4, 4) { fill($0, ink) } }

    static func pixels(_ rows: [String]) -> SKTexture {
        dots("pixels" + rows.joined(separator: "/"), rows[0].count, rows.count) { $0.pixels(rows, 0, 0, 1) { _, _ in ink } }
    }

    /// Uma rocha com sombra em baixo, à direita, e crateras.
    static func rock(_ n: Int, _ seed: Int, inside: (Int, Int) -> Bool) -> SKTexture {
        var random = Seeded(state: UInt64(seed + 50))
        let craters = (0..<n / 5).map { _ in (Int.random(in: 2..<max(3, n - 4), using: &random), Int.random(in: 2..<max(3, n - 4), using: &random)) }
        return dots("rock\(seed)", n, n) { b in
            for j in 0..<n {
                for i in 0..<n where inside(i, j) {
                    let edge = !inside(i - 1, j) || !inside(i + 1, j) || !inside(i, j - 1) || !inside(i, j + 1)
                    let shade = (i + j) * 4 > n * 5 && (i + j) % 2 == 0
                    let crater = craters.contains { (0...1).contains(i - $0.0) && (0...1).contains(j - $0.1) }
                    b.rect(CGFloat(i), CGFloat(j), 1, 1, edge || shade || crater ? ink : paper)
                }
            }
        }
    }

    // MARK: Números

    private static let small = [
        ["###", "#.#", "#.#", "#.#", "###"], [".#.", "##.", ".#.", ".#.", "###"], ["###", "..#", "###", "#..", "###"], ["###", "..#", ".##", "..#", "###"],
        ["#.#", "#.#", "###", "..#", "..#"], ["###", "#..", "###", "..#", "###"], ["###", "#..", "###", "#.#", "###"], ["###", "..#", ".#.", ".#.", ".#."],
        ["###", "#.#", "###", "#.#", "###"], ["###", "#.#", "###", "..#", "###"],
    ]
    private static let big = [
        [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."], ["..#..", ".##..", "..#..", "..#..", "..#..", "..#..", ".###."],
        [".###.", "#...#", "....#", "...#.", "..#..", ".#...", "#####"], [".###.", "#...#", "....#", "..##.", "....#", "#...#", ".###."],
        ["...#.", "..##.", ".#.#.", "#..#.", "#####", "...#.", "...#."], ["#####", "#....", "####.", "....#", "....#", "#...#", ".###."],
        [".###.", "#....", "#....", "####.", "#...#", "#...#", ".###."], ["#####", "....#", "...#.", "..#..", "..#..", "..#..", "..#.."],
        [".###.", "#...#", "#...#", ".###.", "#...#", "#...#", ".###."], [".###.", "#...#", "#...#", ".####", "....#", "....#", ".###."],
    ]

    /// Um número ao centro. `sx` e `sy` aumentam os pontos.
    private static func number(_ b: Brush, _ value: Int, _ font: [[String]], _ sx: Int, _ sy: Int, _ color: NSColor) {
        let digits = String(value).compactMap(\.wholeNumberValue), wide = font[0][0].count * sx, tall = font[0].count * sy
        var x = (Int(b.size.width) - digits.count * (wide + sx) + sx) / 2
        let y = (Int(b.size.height) - tall) / 2
        for digit in digits {
            for (j, row) in font[digit].enumerated() {
                for (i, c) in row.enumerated() where c == "#" { b.rect(CGFloat(x + i * sx), CGFloat(y + j * sy), CGFloat(sx), CGFloat(sy), color) }
            }
            x += wide + sx
        }
    }

    // MARK: Minas e 2048

    static func cell(_ cell: Paint.Cell) -> SKTexture {
        dots("cell\(cell)", 8, 8) { b in
            switch cell {
            case .open(0): b.rect(3, 3, 1, 1, ink)
            case .open(let n): b.pixels(small[n], 2, 1, 1) { _, _ in ink }
            case .mine: b.pixels(Paint.mine, 1, 1, 1) { _, _ in ink }
            case .closed, .flag:
                b.rect(0, 0, 7, 7, ink)
                if cell == .flag { b.pixels(Paint.flag, 2, 1, 1) { _, _ in paper } }
            }
        }
    }

    static func tile(_ value: Int) -> SKTexture {
        dots("tile\(value)", 23, 23) { b in
            guard value > 0 else {
                for (x, y) in [(1, 1), (20, 1), (1, 20), (20, 20)] { b.rect(CGFloat(x), CGFloat(y), 2, 2, ink) }
                return
            }
            // Três molduras, primeiro em claro e depois em escuro.
            let step = value.trailingZeroBitCount - 1, filled = step / 3 % 2 == 1, front = filled ? paper : ink
            fill(b, filled ? ink : paper)
            outline(b, ink)
            if step % 3 == 1 { b.box(2, 2, 19, 19, front, 1) }
            if step % 3 == 2 {
                dither(b, 1, 1, 21, 2, front)
                dither(b, 1, 20, 21, 2, front)
                dither(b, 1, 3, 2, 17, front)
                dither(b, 20, 3, 2, 17, front)
            }
            switch String(value).count {
            case 1, 2: number(b, value, small, 2, 2, front)
            case 3: number(b, value, big, 1, 1, front)
            default: number(b, value, small, 1, 2, front)
            }
        }
    }

    // MARK: Voa

    static func pipe(_ size: CGSize, mouthUp: Bool) -> SKTexture {
        let w = 15, h = count(size.height, size.width / 15), cap = 4
        return dots("pipe\(mouthUp)", w, h) { b in
            func part(_ x: Int, _ y: Int, _ w: Int, _ h: Int) {
                b.rect(CGFloat(x), CGFloat(y), CGFloat(w), CGFloat(h), paper)
                b.rect(CGFloat(x + 2), CGFloat(y), 1, CGFloat(h), ink)
                dither(b, x + w - 4, y, 3, h, ink)
                b.box(CGFloat(x), CGFloat(y), CGFloat(w), CGFloat(h), ink, 1)
            }
            part(1, mouthUp ? cap - 1 : 0, w - 2, h - cap + 1)
            part(0, mouthUp ? 0 : h - cap, w, cap)
        }
    }

    static func ground(_ size: CGSize) -> SKTexture {
        let w = count(size.width, 8), h = count(size.height, 8)
        return dots("ground", w, h) { b in
            b.rect(0, 0, CGFloat(w), CGFloat(h), paper)
            b.rect(0, 0, CGFloat(w), 1, ink)
            for i in 0..<w {
                if i % 6 < 3 { b.rect(CGFloat(i), 2, 1, 1, ink) }
                if i % 12 == 7 { b.rect(CGFloat(i), 4, 2, 1, ink) }
            }
        }
    }

    // MARK: Painéis e fundo

    static func panel(_ size: CGSize, selected: Bool, saved: Bool) -> SKTexture {
        dots(saved ? "panel\(selected)" : nil, count(size.width, 6), count(size.height, 6)) { b in
            fill(b, selected ? ink : paper)
            outline(b, ink)
        }
    }

    static func board(_ size: CGSize) -> SKTexture { dots("board", count(size.width, 8), count(size.height, 8)) { outline($0, ink) } }

    static func top(_ size: CGSize) -> SKTexture {
        let w = count(size.width, 8), h = count(size.height, 8)
        return dots("top", w, h) { b in
            b.rect(0, 0, CGFloat(w), CGFloat(h), paper)
            b.rect(0, CGFloat(h - 1), CGFloat(w), 1, ink)
        }
    }
}
