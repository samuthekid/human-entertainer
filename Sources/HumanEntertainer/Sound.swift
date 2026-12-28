import AVFoundation

/// Sons curtos, feitos por contas e não por ficheiros. As notas são as mesmas em todos os estilos; o timbre muda.
enum Sound {
    /// Por ordem de importância: quando acontecem vários ao mesmo tempo, só se ouve o último desta lista.
    enum Effect: Int, CaseIterable { case tap, hit, good, laser, hurt, level, won, over, record, agent }

    static var isOn = UserDefaults.standard.object(forKey: "sound") as? Bool ?? true {
        didSet { UserDefaults.standard.set(isOn, forKey: "sound") }
    }

    /// O nome do botão que liga e desliga.
    static var title: String { isOn ? t("Som: ligado") : t("Som: desligado") }

    private static let queue = DispatchQueue(label: "sound", qos: .userInteractive)
    /// Só se mexe nisto dentro da `queue`.
    private static var players: [String: AVAudioPlayer] = [:]

    static func play(_ effects: Effect...) { play(effects) }

    static func play(_ effects: [Effect]) {
        guard isOn, let effect = effects.max(by: { $0.rawValue < $1.rawValue }) else { return }
        let style = Style.current
        // Fora do main thread, para o som nunca atrasar o jogo.
        queue.async {
            let key = "\(style) \(effect)"
            if players[key] == nil {
                do { players[key] = try AVAudioPlayer(data: wav(samples(effect, style))) } catch { return log("som: falhou, \(error)") }
            }
            players[key]?.currentTime = 0
            players[key]?.play()
        }
    }

    // MARK: Fazer o som

    private static let rate = 44_100.0

    /// Cada nota: a frequência no início e no fim, e quantos segundos dura. Com frequência 0 é silêncio.
    private static func notes(_ effect: Effect) -> [(from: Double, to: Double, time: Double)] {
        switch effect {
        case .tap: [(660, 660, 0.03)]
        case .hit: [(420, 180, 0.07)]
        case .good: [(784, 784, 0.05), (1175, 1175, 0.08)]
        case .laser: [(1600, 250, 0.2)]
        case .hurt: [(330, 90, 0.3)]
        case .level: [(523, 523, 0.07), (659, 659, 0.07), (784, 784, 0.07), (1047, 1047, 0.14)]
        case .won: [(659, 659, 0.09), (784, 784, 0.09), (1319, 1319, 0.2)]
        case .over: [(392, 392, 0.13), (330, 330, 0.13), (262, 262, 0.28)]
        // Uma campainha, duas vezes: desce, para não se confundir com os sons do jogo, que sobem.
        case .agent: [(1319, 1319, 0.1), (988, 988, 0.12), (0, 0, 0.06), (1319, 1319, 0.1), (988, 988, 0.2)]
        case .record: [(784, 784, 0.07), (988, 988, 0.07), (1175, 1175, 0.07), (1568, 1568, 0.09), (1175, 1175, 0.07), (1568, 1568, 0.2)]
        }
    }

    static func samples(_ effect: Effect, _ style: Style) -> [Double] {
        var out: [Double] = [], phase = 0.0, noise = Seeded(state: 1), held = 0.0
        let noisy = (effect == .hit || effect == .hurt) && (style == .handheld || style == .seventies)
        for note in notes(effect) {
            // O escritório tem um som de sino, que fica a tocar um pouco mais.
            let time = note.time * (style == .office ? 1.5 : 1), count = Int(time * rate)
            if note.from == 0 {
                out += [Double](repeating: 0, count: count)
                continue
            }
            for i in 0..<count {
                let at = Double(i) / Double(count), before = phase
                var pitch = note.from + (note.to - note.from) * at
                // A consola dos anos 70 é mais grave, e desce aos degraus.
                if style == .seventies { pitch = (pitch / 2 / 40).rounded() * 40 }
                phase += pitch / rate
                if noisy, (phase * 8).rounded(.down) != (before * 8).rounded(.down) { held = .random(in: -1...1, using: &noise) }
                let turn = phase - phase.rounded(.down)
                let wave: Double = switch style {
                case _ where noisy: held
                case .phone, .night: turn < 0.5 ? 0.6 : -0.6
                case .handheld: turn < 0.25 ? 0.7 : -0.7
                case .seventies: turn < 0.5 ? 0.7 : (turn < 0.75 ? -0.7 : 0.1)
                case .office: sin(2 * .pi * phase + 1.5 * (1 - at) * sin(4 * .pi * phase))
                }
                // Sobe e desce depressa nas pontas, para não estalar.
                let edge = min(1, Double(min(i, count - i)) / (0.003 * rate))
                out.append(wave * edge * (style == .office ? exp(-3 * at) : 1 - 0.5 * at) * 0.16)
            }
        }
        return out
    }

    /// Um ficheiro WAV em memória: mono, 16 bits.
    static func wav(_ samples: [Double]) -> Data {
        func bytes<T: FixedWidthInteger>(_ value: T) -> Data { withUnsafeBytes(of: value.littleEndian) { Data($0) } }
        let size = UInt32(samples.count * 2)
        var data = Data("RIFF".utf8) + bytes(36 + size) + Data("WAVEfmt ".utf8) + bytes(UInt32(16)) + bytes(UInt16(1)) + bytes(UInt16(1))
        data += bytes(UInt32(rate)) + bytes(UInt32(rate) * 2) + bytes(UInt16(2)) + bytes(UInt16(16)) + Data("data".utf8) + bytes(size)
        for sample in samples { data += bytes(Int16(max(-1, min(1, sample)) * 32_767)) }
        return data
    }
}
