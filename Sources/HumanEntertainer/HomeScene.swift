import SpriteKit

/// É com estes valores que os recordes e o jogo a meio estão guardados. Não os mudes.
enum Minigame: String, CaseIterable {
    case bricks = "Bricks", space = "Bug Hunt", snake = "Snake"
    case blocks = "Blocos", flap = "Voa", mines = "Minas"
    case twos = "2048", paddles = "Paddles", rocks = "Rocks"

    /// O nome que se vê, igual em todas as línguas.
    var title: String {
        switch self {
        case .bricks: "Breaking Changes"
        case .space: "Bug Hunt"
        case .snake: "Infinite Loop"
        case .blocks: "Full Stack"
        case .flap: "Cloud Nine"
        case .mines: "Edge Case"
        case .twos: "2048"
        case .paddles: "Ping Me"
        case .rocks: "Rocky Deploy"
        }
    }

    func scene(aspect: CGFloat) -> GameScene {
        switch self {
        case .bricks: BricksScene(aspect: aspect)
        case .space: SpaceScene(aspect: aspect)
        case .snake: SnakeScene(aspect: aspect)
        case .blocks: BlocksScene(aspect: aspect)
        case .flap: FlapScene(aspect: aspect)
        case .mines: MinesScene(aspect: aspect)
        case .twos: TwosScene(aspect: aspect)
        case .paddles: PaddlesScene(aspect: aspect)
        case .rocks: RocksScene(aspect: aspect)
        }
    }
}

/// O primeiro ecrã: um mosaico para cada minijogo e, em baixo, os estilos.
final class HomeScene: GameScene {
    init(aspect: CGFloat, change: @escaping (Style) -> Void, results: @escaping () -> Void, sound: @escaping () -> Void, choose: @escaping (Minigame) -> Void) {
        super.init(aspect: aspect, name: "Início", backdrop: .desk)
        let title = Self.label(40, .center)
        title.text = t("Escolhe um jogo")
        title.verticalAlignmentMode = .center
        title.position = CGPoint(x: size.width / 2, y: 857)
        title.fontColor = Style.current.ink(.desk)
        addChild(title)

        let tile = CGSize(width: 400, height: 215), gap: CGFloat = 18, perRow = 3
        let games = Minigame.allCases
        for (i, game) in games.enumerated() {
            let row = i / perRow, inRow = min(perRow, games.count - row * perRow)
            let button = MenuButton(size: tile, title: game.title, note: game.recordText, icons: game.controls, titleY: -80, art: { game.art }) { choose(game) }
            button.position = CGPoint(
                x: size.width / 2 + (CGFloat(i % perRow) - CGFloat(inRow - 1) / 2) * (tile.width + gap),
                y: 715 - CGFloat(row) * (tile.height + gap))
            addChild(button)
            buttons.append(button)
        }
        let count = CGFloat(Style.allCases.count), width = min(270, (size.width - 60 - (count - 1) * gap) / count)
        for (i, style) in Style.allCases.enumerated() {
            let button = MenuButton(size: CGSize(width: width, height: 64), title: style.short, titleY: 5, textSize: 18, marked: style == .current) { change(style) }
            button.position = CGPoint(x: size.width / 2 + (CGFloat(i) - (count - 1) / 2) * (width + gap), y: 78)
            addChild(button)
            buttons.append(button)
        }
        // Alinhados com os mosaicos, dos dois lados do título.
        let edge = 1.5 * tile.width + gap, small: CGFloat = 190
        for (x, title, action) in [(small / 2 - edge, t("Resultados"), results), (edge - small / 2, Sound.title, sound)] as [(CGFloat, String, () -> Void)] {
            let button = MenuButton(size: CGSize(width: small, height: 46), title: title, textSize: 18, action: action)
            button.position = CGPoint(x: size.width / 2 + x, y: 857)
            addChild(button)
            buttons.append(button)
        }
    }

    required init?(coder: NSCoder) { fatalError() }

    override var state: String { "[ecrã inicial]" }
}

/// Um botão para o rato, ou para as setas e o espaço.
final class MenuButton: SKNode {
    let action: () -> Void
    private let size: CGSize
    private let normal = SKNode(), chosen = SKNode()

    init(size: CGSize, title: String, note: String? = nil, icons: [[String]] = [], titleY: CGFloat = 0, textSize: CGFloat = 23, marked: Bool = false, art: (() -> SKNode)? = nil, action: @escaping () -> Void) {
        self.action = action
        self.size = size
        super.init()
        for (node, selected) in [(normal, false), (chosen, true)] {
            node.addChild(Paint.node(Paint.panel(size, selected: selected), size))
            let label = GameScene.label(textSize, .center)
            label.text = title
            label.verticalAlignmentMode = .center
            label.position.y = titleY
            label.fontColor = Style.current.panelInk(selected: selected)
            label.zPosition = 0.2
            if label.frame.width > size.width - 30 { label.fontSize *= (size.width - 30) / label.frame.width }
            node.addChild(label)
            if !icons.isEmpty {
                // O nome à esquerda. No canto direito, com o que se joga, e antes disso o recorde, com uma taça.
                label.horizontalAlignmentMode = .left
                label.position.x = -size.width / 2 + 22
                var right = size.width / 2 - 22
                func put(_ rows: [String], _ pixel: CGFloat) {
                    let icon = Paint.icon(rows, pixel, label.fontColor!)
                    icon.position = CGPoint(x: right - icon.size.width / 2, y: titleY)
                    icon.zPosition = 0.2
                    node.addChild(icon)
                    right -= icon.size.width + 10
                }
                for icon in icons.reversed() { put(icon, 2) }
                if let note {
                    let text = GameScene.label(16, .right)
                    text.text = note
                    text.verticalAlignmentMode = .center
                    text.position = CGPoint(x: right - 2, y: titleY)
                    text.fontColor = label.fontColor
                    text.zPosition = 0.2
                    // O nome e o recorde cabem sempre os dois: se não houver espaço, encolhem juntos.
                    let fit = (right - label.frame.minX - 34) / (label.frame.width + text.frame.width)
                    if fit < 1 { for each in [label, text] { each.fontSize *= fit } }
                    node.addChild(text)
                    right -= text.frame.width + 7
                    put(Minigame.cup, 2)
                }
            }
            if marked {
                // Uma barra por baixo do nome: é o que está em uso.
                let line = SKSpriteNode(color: Style.current.panelInk(selected: selected), size: CGSize(width: size.width * 0.5, height: 6))
                line.position.y = -size.height / 2 + 15
                line.zPosition = 0.2
                node.addChild(line)
            }
            if let art {
                if selected, Style.current == .seventies {
                    // Os desenhos precisam de um fundo escuro.
                    let hole = SKSpriteNode(color: Style.current.background(.dark), size: CGSize(width: size.width - 20, height: 145))
                    hole.position.y = size.height / 2 - 82
                    hole.zPosition = 0.1
                    node.addChild(hole)
                }
                Paint.inverted = selected
                let drawing = art()
                Paint.inverted = false
                drawing.position.y = 24
                drawing.zPosition = 0.2
                node.addChild(drawing)
            }
            addChild(node)
        }
        isSelected = false
    }

    required init?(coder: NSCoder) { fatalError() }

    var isSelected = false {
        didSet {
            normal.isHidden = isSelected
            chosen.isHidden = !isSelected
        }
    }

    func hits(_ point: CGPoint) -> Bool {
        CGRect(x: position.x - size.width / 2, y: position.y - size.height / 2, width: size.width, height: size.height).contains(point)
    }
}
