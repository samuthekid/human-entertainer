import CoreGraphics

/// Regras de partir tijolos, sem gráficos. A origem fica em baixo, à esquerda.
struct Bricks: Codable {
    enum Event: Equatable { case brick(id: Int, at: CGRect), paddle, lost, level, over }

    struct Brick: Codable { let id, row: Int; let rect: CGRect }

    static let ceiling: CGFloat = 890
    static let radius: CGFloat = 11
    static let paddleSize = CGSize(width: 190, height: 18)
    static let paddleY: CGFloat = 90
    static let rows = 6, columns = 12

    let width: CGFloat
    private(set) var paddleX: CGFloat
    private(set) var ball = CGPoint.zero
    private(set) var velocity = CGVector.zero
    private(set) var held = true
    private(set) var isOver = false
    private(set) var lives = 3
    private(set) var score = 0
    private(set) var level = 1
    private(set) var bricks: [Brick] = []
    private var speed: CGFloat = 0
    private var nextID = 0

    init(width: CGFloat) {
        self.width = width
        paddleX = width / 2
        startLevel()
    }

    var paddle: CGRect {
        CGRect(x: paddleX - Self.paddleSize.width / 2, y: Self.paddleY,
               width: Self.paddleSize.width, height: Self.paddleSize.height)
    }

    mutating func movePaddle(to x: CGFloat) {
        let half = Self.paddleSize.width / 2
        paddleX = min(max(x, half), width - half)
        if held { holdBall() }
    }

    mutating func launch() {
        guard held, !isOver else { return }
        held = false
        velocity = CGVector(dx: speed * 0.35, dy: speed * 0.937)
    }

    mutating func step(_ dt: CGFloat) -> [Event] {
        var events: [Event] = []
        // Passos curtos, para a bola nunca saltar por cima de um tijolo.
        let steps = max(1, Int((speed * dt / 6).rounded(.up)))
        for _ in 0..<steps where !held && !isOver { advance(dt / CGFloat(steps), &events) }
        return events
    }

    private mutating func advance(_ dt: CGFloat, _ events: inout [Event]) {
        let r = Self.radius
        ball.x += velocity.dx * dt
        ball.y += velocity.dy * dt

        if ball.x < r { ball.x = r; velocity.dx = abs(velocity.dx) }
        if ball.x > width - r { ball.x = width - r; velocity.dx = -abs(velocity.dx) }
        if ball.y > Self.ceiling - r { ball.y = Self.ceiling - r; velocity.dy = -abs(velocity.dy) }

        if velocity.dy < 0, Self.touches(ball, paddle) {
            // O sítio onde a bola bate na raquete decide o ângulo (até 60°).
            let offset = min(max((ball.x - paddleX) / (Self.paddleSize.width / 2), -1), 1)
            speed = min(speed + 12, 1150)
            velocity = CGVector(dx: speed * sin(offset * .pi / 3), dy: speed * cos(offset * .pi / 3))
            events.append(.paddle)
        }

        if let i = bricks.firstIndex(where: { Self.touches(ball, $0.rect) }) {
            let brick = bricks.remove(at: i)
            let near = Self.nearest(ball, brick.rect)
            let dx = ball.x - near.x, dy = ball.y - near.y
            if abs(dx) > abs(dy) {
                velocity.dx = dx > 0 ? abs(velocity.dx) : -abs(velocity.dx)
            } else if dy != 0 {
                velocity.dy = dy > 0 ? abs(velocity.dy) : -abs(velocity.dy)
            } else {
                velocity.dy.negate()
            }
            score += 10 * (Self.rows - brick.row)
            events.append(.brick(id: brick.id, at: brick.rect))
            if bricks.isEmpty {
                level += 1
                startLevel()
                events.append(.level)
            }
        }

        if ball.y < -r {
            lives -= 1
            isOver = lives == 0
            events.append(isOver ? .over : .lost)
            holdBall()
        }
    }

    private mutating func holdBall() {
        held = true
        ball = CGPoint(x: paddleX, y: Self.paddleY + Self.paddleSize.height + Self.radius)
    }

    private mutating func startLevel() {
        speed = min(620 + 60 * CGFloat(level - 1), 1000)
        holdBall()
        let margin: CGFloat = 60, gap: CGFloat = 8, h: CGFloat = 34
        let w = (width - 2 * margin + gap) / CGFloat(Self.columns) - gap
        for row in 0..<Self.rows {
            for column in 0..<Self.columns {
                bricks.append(Brick(id: nextID, row: row, rect: CGRect(
                    x: margin + CGFloat(column) * (w + gap),
                    y: Self.ceiling - 80 - h - CGFloat(row) * (h + gap), width: w, height: h)))
                nextID += 1
            }
        }
    }

    private static func nearest(_ p: CGPoint, _ r: CGRect) -> CGPoint {
        CGPoint(x: min(max(p.x, r.minX), r.maxX), y: min(max(p.y, r.minY), r.maxY))
    }

    private static func touches(_ p: CGPoint, _ r: CGRect) -> Bool {
        let n = nearest(p, r)
        return (p.x - n.x) * (p.x - n.x) + (p.y - n.y) * (p.y - n.y) < radius * radius
    }
}
