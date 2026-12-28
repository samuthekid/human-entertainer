import SpriteKit

extension Minigame {
    /// O desenho do mosaico, à volta do centro. Cabe em 340 × 130.
    var art: SKNode {
        let art = SKNode()
        func put(_ node: SKSpriteNode, _ x: CGFloat, _ y: CGFloat) {
            node.position = CGPoint(x: x, y: y)
            art.addChild(node)
        }
        func put(_ texture: SKTexture, _ w: CGFloat, _ h: CGFloat, _ x: CGFloat, _ y: CGFloat) { put(Paint.node(texture, CGSize(width: w, height: h)), x, y) }
        func blocks(_ cells: [(Int, Int, Int)], _ side: CGFloat, x: CGFloat, y: CGFloat) {
            for c in cells { put(Paint.block(CGSize(width: side, height: side), c.2), side, side, x + CGFloat(c.0) * side, y + CGFloat(c.1) * side) }
        }
        switch self {
        case .bricks:
            for row in 0..<3 {
                for column in 0..<5 where (row, column) != (2, 3) {
                    put(Paint.block(CGSize(width: 48, height: 20), row), 48, 20, CGFloat(column - 2) * 52, 52 - CGFloat(row) * 24)
                }
            }
            put(Paint.ball(14), 14, 14, 40, -22)
            put(Paint.bar(CGSize(width: 90, height: 14)), 90, 14, 10, -56)
        case .space:
            put(Paint.sprite(Sprite.ship.frames[0], 8, 9, centered: true), -110, 0)
            for x in [-40, 0] as [CGFloat] { put(Paint.sprite(Sprite.shot.frames[0], 8, 9, centered: true), x, 0) }
            put(Paint.sprite(Sprite.drone.frames[0], 8, 4, centered: true), 80, 30)
            put(Paint.sprite(Sprite.moth.frames[0], 8, 1, centered: true), 120, -30)
        case .snake:
            blocks([(1, 1, 3), (0, 1, 3), (0, 0, 3), (0, -1, 3), (-1, -1, 3), (-2, -1, 3), (-3, -1, 3), (-3, 0, 3), (-3, 1, 3), (2, 1, 2)], 32, x: 0, y: 4)
            put(Paint.sprite(Snake.foodArt, 9, 4, centered: true), 124, 36)
        case .blocks:
            blocks([(0, 0, 0), (1, 0, 0), (2, 0, 0), (3, 0, 0), (4, 0, 3), (5, 0, 3), (5, 1, 3), (6, 1, 3), (0, 1, 1), (1, 1, 1), (0, 2, 1), (1, 2, 1), (3, 2, 2), (4, 2, 2), (5, 2, 2), (4, 3, 2)], 30, x: -90, y: -42)
        case .flap:
            put(Paint.sprite(Flap.birdArt[0], 8, 1, centered: true), -90, 0)
            put(Paint.pipe(CGSize(width: 72, height: 45), mouthUp: false), 72, 45, 90, 42)
            put(Paint.pipe(CGSize(width: 72, height: 45), mouthUp: true), 72, 45, 90, -42)
        case .mines:
            let cells: [[Paint.Cell]] = [[.closed, .open(1), .open(1), .open(2), .closed, .closed], [.closed, .open(1), .open(0), .open(1), .open(1), .closed], [.closed, .open(2), .open(1), .open(1), .flag, .closed]]
            for (j, row) in cells.enumerated() {
                for (i, cell) in row.enumerated() { put(Paint.cell(42, cell, row: j * 2), 42, 42, CGFloat(i) * 42 - 105, 42 - CGFloat(j) * 42) }
            }
        case .twos:
            for (i, value) in [2, 4, 8].enumerated() { put(Paint.tile(92, value), 92, 92, CGFloat(i - 1) * 104, 0) }
        case .paddles:
            put(Paint.bar(CGSize(width: 16, height: 70)), 16, 70, -120, 24)
            put(Paint.bar(CGSize(width: 16, height: 70)), 16, 70, 120, -20)
            for i in 0..<4 { put(Paint.ball(8), 8, 16, 0, CGFloat(i) * 32 - 48) }
            put(Paint.ball(18), 18, 18, 44, 14)
        case .rocks:
            put(Paint.rock(44, 1), -95, 14)
            put(Paint.rock(28, 2), 105, 26)
            put(Paint.rock(18, 4), 62, -42)
            put(Paint.sprite(Rocks.shipArt, 6, 9, centered: true), -8, -26)
        }
        return art
    }
}

extension Minigame {
    private static let mouse = [
        "..#####..", ".#..#..#.", "#...#...#", "#...#...#", "#########", "#.......#", "#.......#", ".#.....#.", "..#####..",
    ]
    private static let keyboard = [
        ".###############.", "#...............#", "#.#.#.#.#.#.#.#.#", "#...............#", "#.#.#.#.#.#.#.#.#", "#...............#", "#...#########...#", "#...............#", ".###############.",
    ]
    static let cup = ["#########", "#.#####.#", "#.#####.#", ".#######.", "...###...", "....#....", "...###...", "..#####.."]

    /// Com o que se joga: rato, teclado ou os dois.
    var controls: [[String]] {
        switch self {
        case .bricks, .space, .paddles, .rocks: [Self.mouse, Self.keyboard]
        case .snake, .blocks, .flap, .twos: [Self.keyboard]
        case .mines: [Self.mouse]
        }
    }
}

extension Snake { static let foodArt = [".#.", "#.#", ".#."] }

extension Flap {
    static let birdArt = [
        ["...####..", "..##.###.", ".###..###", "#########", "####..##.", ".#######.", "..####..."],
        ["...####..", "..##.###.", ".###..###", "#..######", "#..#####.", ".#######.", "..####..."],
    ]
}

extension Rocks {
    static let shipArt = ["##......", ".####...", ".#######", ".####...", "##......"]
    static let flameArt = ["..#", "###", "..#"]
    static let aimArt = ["##...##", "#.....#", ".......", "...#...", ".......", "#.....#", "##...##"]
}
