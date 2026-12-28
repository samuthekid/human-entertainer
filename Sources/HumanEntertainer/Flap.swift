import SpriteKit

/// Um pássaro que cai, e uma tecla para subir.
struct Flap: Codable {
    struct Pipe: Codable { var x: CGFloat; let gapY, gap: CGFloat; var passed = false }

    static let floor: CGFloat = 40, ceiling: CGFloat = 890, birdX: CGFloat = 320, radius: CGFloat = 26, pipeWidth: CGFloat = 110

    let width: CGFloat
    private(set) var y: CGFloat = 520
    private(set) var speed: CGFloat = 0
    private(set) var pipes: [Pipe] = []
    private(set) var score = 0
    private(set) var started = false
    private(set) var isOver = false
    private var random: Seeded

    init(width: CGFloat, seed: UInt64 = .random(in: 0...UInt64.max)) {
        self.width = width
        random = Seeded(state: seed)
    }

    mutating func flap() {
        guard !isOver else { return }
        started = true
        speed = 640
    }

    /// Devolve verdadeiro se o jogo acabou agora.
    mutating func step(_ dt: CGFloat) -> Bool {
        guard started, !isOver else { return false }
        speed -= 2000 * dt
        y = min(y + speed * dt, Self.ceiling - Self.radius)
        let pace = min(300 + 4 * CGFloat(score), 460)
        for i in pipes.indices {
            pipes[i].x -= pace * dt
            if !pipes[i].passed, pipes[i].x + Self.pipeWidth < Self.birdX - Self.radius {
                pipes[i].passed = true
                score += 1
            }
        }
        pipes.removeAll { $0.x < -Self.pipeWidth }
        // O tempo entre canos é sempre o mesmo, e a abertura nunca salta mais do que dá para voar.
        if (pipes.last?.x ?? 0) < width - 1.45 * pace {
            let gap = max(290 - 3 * CGFloat(score), 215), last = pipes.last?.gapY ?? 465
            let low = max(Self.floor + 60 + gap / 2, last - 260), high = min(Self.ceiling - 60 - gap / 2, last + 260)
            pipes.append(Pipe(x: width, gapY: .random(in: low...high, using: &random), gap: gap))
        }
        isOver = y < Self.floor + Self.radius || pipes.contains(where: hits)
        return isOver
    }

    static func rects(_ p: Pipe) -> [CGRect] {
        let low = p.gapY - p.gap / 2, high = p.gapY + p.gap / 2
        return [CGRect(x: p.x, y: floor, width: pipeWidth, height: low - floor), CGRect(x: p.x, y: high, width: pipeWidth, height: ceiling - high)]
    }

    private func hits(_ p: Pipe) -> Bool {
        Self.rects(p).contains {
            let dx = Self.birdX - min(max(Self.birdX, $0.minX), $0.maxX), dy = y - min(max(y, $0.minY), $0.maxY)
            return dx * dx + dy * dy < Self.radius * Self.radius
        }
    }
}

final class FlapScene: GameScene {
    private var game: Flap
    private let bird = Paint.sprite(Flap.birdArt[0], 8, 1, centered: true)
    private let wings = Flap.birdArt.map { Paint.pixels($0, 8, 1) }
    private let pipes = Stamps()
    /// Os canos são sempre compridos: o que sobra fica atrás da barra ou do chão.
    private static let pipeSize = CGSize(width: Flap.pipeWidth + 8, height: 860)
    private let pipeTextures = [Paint.pipe(FlapScene.pipeSize, mouthUp: true), Paint.pipe(FlapScene.pipeSize, mouthUp: false)]

    init(aspect: CGFloat, game: Flap? = nil) {
        self.game = game ?? Flap(width: GameScene.height * aspect)
        super.init(aspect: aspect, name: "Voa", backdrop: .sky)
        addChild(pipes)
        let strip = CGSize(width: size.width, height: Flap.floor), ground = Paint.node(Paint.ground(strip), strip)
        ground.position = CGPoint(x: size.width / 2, y: Flap.floor / 2)
        ground.zPosition = 2
        addChild(ground)
        bird.zPosition = 3
        addChild(bird)
        refresh()
    }

    required init?(coder: NSCoder) { fatalError() }

    override func remade() -> GameScene { FlapScene(aspect: size.width / size.height, game: game) }
    override func encoded() -> Data? { try? JSONEncoder().encode(game) }

    override var inAction: Bool { game.started && !game.isOver }
    override var result: Int { game.score }
    override var state: String { "[Voa, pontos \(game.score)]" }

    override func tick(_ dt: CGFloat) {
        let before = game.score
        if game.step(dt) || game.score != before { refresh() }
        if game.score != before { Sound.play(.good) }
        place()
    }

    /// Só a seta para cima, para voar, começar e recomeçar.
    override func arrow(_ d: CGVector) {
        guard d.dy > 0 else { return }
        if game.isOver {
            guard canRestart() else { return }
            game = Flap(width: game.width)
        }
        let first = !game.started
        game.flap()
        Sound.play(.tap)
        if first { refresh() }
    }

    override func refresh() {
        place()
        score.text = "\(game.score)"
        if game.isOver {
            showEnd(t("Fim. {} pontos", game.score), hint: t("Seta para cima para jogar outra vez"))
        } else {
            message.text = game.started ? nil : Minigame.flap.title
            hint.text = game.started ? nil : t("Seta para cima: voar · Esc: pausa")
        }
    }

    private func place() {
        bird.position = CGPoint(x: Flap.birdX, y: game.y)
        bird.zRotation = game.started ? min(max(game.speed / 1400, -0.9), 0.4) : 0
        bird.texture = wings[game.speed > 0 ? 1 : 0]
        bird.alpha = game.isOver ? 0.5 : 1
        pipes.draw(game.pipes.flatMap { pipe in
            Flap.rects(pipe).enumerated().map { i, hole in
                let y = i == 0 ? hole.maxY - Self.pipeSize.height : hole.minY
                return (rect: CGRect(origin: CGPoint(x: pipe.x - 4, y: y), size: Self.pipeSize), texture: pipeTextures[i], alpha: 1)
            }
        })
    }
}
