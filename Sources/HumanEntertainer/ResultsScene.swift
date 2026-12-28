import SpriteKit

/// Os 5 melhores resultados de cada jogo, e quanto se jogou.
final class ResultsScene: GameScene {
    init(aspect: CGFloat, back: @escaping () -> Void) {
        super.init(aspect: aspect, name: "Resultados", backdrop: .desk)
        let all = Minigame.allCases.map(\.history)
        let games = all.map(\.games).reduce(0, +), time = all.map(\.seconds).reduce(0, +), busy = all.map(\.secondsWithAgents).reduce(0, +)
        add(t("Resultados"), 40, .center, CGPoint(x: size.width / 2, y: 855), Style.current.ink(.desk))
        add(t("{} · {} a jogar · {} com agentes a trabalhar", Self.count(games), Self.duration(time), Self.duration(busy)), 20, .center,
            CGPoint(x: size.width / 2, y: 806), Style.current.ink(.desk))

        let day = Self.day
        let panel = CGSize(width: 400, height: 208), ink = Style.current.panelInk()
        for (i, (game, history)) in zip(Minigame.allCases, all).enumerated() {
            let center = CGPoint(x: size.width / 2 + CGFloat(i % 3 - 1) * 418, y: 672 - CGFloat(i / 3) * 224)
            let back = Paint.node(Paint.panel(panel), panel)
            back.position = center
            addChild(back)
            let left = center.x - 178, right = center.x + 178
            let name = add(game.title, 21, .left, CGPoint(x: left, y: center.y + 72), ink)
            let played = add(history.games == 0 ? "" : "\(Self.count(history.games)) · \(Self.duration(history.seconds))", 16, .right, CGPoint(x: right, y: center.y + 72), ink)
            // Com muitas horas de jogo, encolhe para não tapar o nome.
            let room = right - name.frame.maxX - 14
            if played.frame.width > room { played.fontSize *= room / played.frame.width }
            if history.top.isEmpty { add(t("Ainda sem resultados"), 16, .center, CGPoint(x: center.x, y: center.y - 12), ink) }
            for (n, score) in history.top.enumerated() {
                let y = center.y + 38 - CGFloat(n) * 27
                add("\(n + 1).  \(game.text(score.result))", 16, .left, CGPoint(x: left, y: y), ink)
                add(score.date.map(day.string) ?? t("sem data"), 16, .right, CGPoint(x: right, y: y), ink)
            }
        }
        let button = MenuButton(size: CGSize(width: 270, height: 64), title: t("Voltar"), action: back)
        button.position = CGPoint(x: size.width / 2, y: 62)
        addChild(button)
        buttons = [button]
    }

    required init?(coder: NSCoder) { fatalError() }

    override var state: String { "[resultados]" }

    @discardableResult
    private func add(_ text: String, _ size: CGFloat, _ align: SKLabelHorizontalAlignmentMode, _ at: CGPoint, _ color: NSColor) -> SKLabelNode {
        let label = Self.label(size, align)
        label.text = text
        label.verticalAlignmentMode = .center
        label.position = at
        label.fontColor = color
        label.zPosition = 1
        addChild(label)
        return label
    }

    private static var day: DateFormatter {
        let format = DateFormatter()
        format.locale = Locale(identifier: Language.current.rawValue)
        format.setLocalizedDateFormatFromTemplate("ddMMyyyy")
        return format
    }

    private static func count(_ games: Int) -> String { games == 1 ? t("1 jogo") : t("{} jogos", games) }

    static func duration(_ seconds: Double) -> String {
        let minutes = Int(seconds / 60)
        return minutes < 60 ? "\(minutes) min" : "\(minutes / 60) h \(minutes % 60) min"
    }
}
