import Foundation

/// O tamanho e o sítio do aparelho: grande ao centro, ou pequeno, do tamanho de um quarto do ecrã, para ver o trabalho ao lado.
enum Place: String, CaseIterable {
    case big, center, topLeft, topRight, bottomLeft, bottomRight

    static var current = Place(rawValue: UserDefaults.standard.string(forKey: "place") ?? "") ?? .big {
        didSet { UserDefaults.standard.set(current.rawValue, forKey: "place") }
    }

    static let small = allCases.filter { $0 != .big }

    var title: String {
        switch self {
        case .big: t("Grande")
        case .center: t("Ao centro")
        case .topLeft: t("Em cima, à esquerda")
        case .topRight: t("Em cima, à direita")
        case .bottomLeft: t("Em baixo, à esquerda")
        case .bottomRight: t("Em baixo, à direita")
        }
    }

    /// A parte do ecrã que o aparelho pode ocupar. O y cresce para baixo.
    func area(in size: CGSize) -> CGRect {
        let w = size.width / 2, h = size.height / 2
        return switch self {
        case .big: CGRect(origin: .zero, size: size)
        case .center: CGRect(x: w / 2, y: h / 2, width: w, height: h)
        case .topLeft: CGRect(x: 0, y: 0, width: w, height: h)
        case .topRight: CGRect(x: w, y: 0, width: w, height: h)
        case .bottomLeft: CGRect(x: 0, y: h, width: w, height: h)
        case .bottomRight: CGRect(x: w, y: h, width: w, height: h)
        }
    }
}
