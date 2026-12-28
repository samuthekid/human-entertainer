import CoreGraphics

/// Regras das naves, sem gráficos.
///
/// As contas são feitas numa grelha de pixéis grandes, um passo de cada vez:
/// as naves vêm em fila, andam em linha reta ou em diagonais certas, e os tiros vão a direito.
/// Entre dois passos, o ecrã desenha o caminho todo (`progress`), para o movimento ser suave.
/// A origem fica em baixo, à esquerda. As posições são o canto de baixo, à esquerda, de cada desenho.
struct BugHunt: Codable {
    enum Event: Equatable { case boom(Thing), hit(x: Int, y: Int), laser, pickup, hurt, boss, level, over }

    struct Thing: Equatable, Codable {
        let id: Int
        let sprite: Sprite
        var x, y: Int
        /// Onde estava no passo anterior.
        var fromX, fromY: Int
        var hp = 1
        /// Para onde anda em altura: 1, 0 ou -1.
        var vy = 0
        /// A altura onde nasceu.
        var home = 0
        var age = 0
        var timer = 0

        var width: Int { sprite.width }
        var height: Int { sprite.height }

        /// Sobe e desce, um pixel de cada vez, entre duas alturas, sem sair do ecrã.
        mutating func bounce(_ low: Int, _ high: Int) {
            if y >= min(high, BugHunt.rows - height) { vy = -1 } else if y <= max(low, 0) { vy = 1 }
            y += vy
        }

        func touches(_ o: Thing, inset: Int = 0) -> Bool {
            x + inset < o.x + o.width && o.x < x + width - inset && y + inset < o.y + o.height && o.y < y + height - inset
        }
    }

    static let rows = 53
    static let bosses: [Sprite] = [.whale, .crab, .drill, .hive, .wall, .skull]

    let columns: Int
    private(set) var started = false
    private(set) var isOver = false
    private(set) var ship: Thing
    private(set) var enemies: [Thing] = []
    private(set) var shots: [Thing] = []
    private(set) var bullets: [Thing] = []
    private(set) var pickups: [Thing] = []
    private(set) var lives = 3
    private(set) var lasers = 3
    private(set) var score = 0
    private(set) var level: Int
    /// Passos em que a nave ainda não pode ser atingida.
    private(set) var shield = 0
    private(set) var ticks = 0
    /// Quantos meios pixéis já andou a paisagem. Pára quando chega o chefe.
    private(set) var scroll = 0
    /// Quanto falta para o próximo passo: 0 acabou de dar um, 1 vai dar outro.
    var progress: CGFloat { min(clock * rate, 1) }

    private var wavesLeft = 0
    private struct Arrival: Codable { var delay: Int; let sprite: Sprite; let y, vy: Int }
    private var queue: [Arrival] = []
    private var clock: CGFloat = 0
    private var nextID = 0
    private var random: Seeded

    init(columns: Int, level: Int = 1, seed: UInt64 = .random(in: 0...UInt64.max)) {
        self.columns = columns
        self.level = level
        random = Seeded(state: seed)
        ship = Thing(id: 0, sprite: .ship, x: 4, y: 23, fromX: 4, fromY: 23)
        startLevel()
    }

    var things: [Thing] { enemies + shots + bullets + pickups }
    var bossIsHere: Bool { enemies.contains { Self.bosses.contains($0.sprite) } }
    /// Depois dos seis chefes, os níveis recomeçam mais rápidos e mais duros.
    private var lap: Int { (level - 1) / Self.bosses.count }
    private var rate: CGFloat { 20 + 3 * CGFloat(lap) }

    mutating func start() { started = true }

    /// `x` e `y` são o centro da nave.
    mutating func moveShip(x: Int, y: Int) {
        ship.x = min(max(x - ship.width / 2, 0), columns * 2 / 3)
        ship.y = min(max(y - ship.height / 2, 0), Self.rows - ship.height)
    }

    /// Limpa as linhas à frente da nave.
    mutating func fireLaser() -> [Event] {
        guard started, !isOver, lasers > 0 else { return [] }
        lasers -= 1
        var events = [Event.laser]
        let low = ship.y + 1, high = ship.y + 6, from = ship.x
        func inBeam(_ t: Thing) -> Bool { t.x + t.width > from && t.x < columns && t.y < high && t.y + t.height > low }
        bullets.removeAll(where: inBeam)
        for id in enemies.filter(inBeam).map(\.id) { damage(id, 8, &events) }
        return events
    }

    mutating func step(_ dt: CGFloat) -> [Event] {
        var events: [Event] = []
        guard started else { return events }
        clock += dt
        while clock >= 1 / rate, !isOver {
            clock -= 1 / rate
            tick(&events)
        }
        return events
    }

    private mutating func tick(_ events: inout [Event]) {
        ticks += 1
        shield = max(0, shield - 1)
        if !bossIsHere { scroll += 1 }
        for list in [\Self.enemies, \.shots, \.bullets, \.pickups] {
            for i in self[keyPath: list].indices {
                self[keyPath: list][i].fromX = self[keyPath: list][i].x
                self[keyPath: list][i].fromY = self[keyPath: list][i].y
            }
        }
        if ticks % 5 == 0 { shots.append(make(.shot, x: ship.x + ship.width, y: ship.y + 3)) }

        for i in shots.indices { shots[i].x += 3 }
        for i in pickups.indices { pickups[i].x -= 1 }
        for i in bullets.indices {
            bullets[i].age += 1
            bullets[i].x -= 2
            if bullets[i].age % 2 == 0 { bullets[i].y += bullets[i].vy }
        }
        spawn(&events)
        for i in enemies.indices { move(i) }

        for shot in shots {
            guard let enemy = enemies.first(where: { $0.touches(shot) }) else { continue }
            shots.removeAll { $0.id == shot.id }
            score += 5
            events.append(.hit(x: shot.x + shot.width, y: shot.y))
            damage(enemy.id, 1, &events)
        }
        if let p = pickups.firstIndex(where: { $0.touches(ship) }) {
            pickups.remove(at: p)
            lasers = min(lasers + 1, 5)
            events.append(.pickup)
        }
        if shield == 0, (enemies + bullets).contains(where: { ship.touches($0, inset: 1) }) {
            lives -= 1
            shield = 40
            bullets = []
            isOver = lives == 0
            events += [.boom(ship), isOver ? .over : .hurt]
        }
        shots.removeAll { $0.x >= columns }
        (enemies, bullets, pickups) = (enemies.filter(isInside), bullets.filter(isInside), pickups.filter(isInside))
    }

    private func isInside(_ t: Thing) -> Bool { t.x + t.width > 0 && t.y + t.height > 0 && t.y < Self.rows }

    // MARK: Níveis

    private var pool: [Sprite] {
        switch (level - 1) % Self.bosses.count {
        case 0: [.drone, .moth, .drone]
        case 1: [.moth, .eye, .hopper, .drone]
        case 2: [.dart, .gunner, .eye, .rock]
        case 3: [.hopper, .wasp, .gunner, .sentinel]
        case 4: [.bomber, .dart, .wasp, .rock, .eye]
        default: [.bomber, .gunner, .dart, .wasp, .hopper, .sentinel, .moth]
        }
    }

    private mutating func startLevel() {
        wavesLeft = 6 + min(level, 6)
        queue = []
    }

    private mutating func spawn(_ events: inout [Event]) {
        if !queue.isEmpty {
            queue[0].delay -= 1
            while let next = queue.first, next.delay <= 0 {
                queue.removeFirst()
                add(next.sprite, y: next.y, vy: next.vy)
            }
        } else if wavesLeft > 0 {
            wavesLeft -= 1
            queueWave(pool.randomElement(using: &random)!)
        } else if wavesLeft == 0, enemies.isEmpty {
            wavesLeft = -1
            let boss = Self.bosses[(level - 1) % Self.bosses.count]
            add(boss, y: (Self.rows - boss.height) / 2, vy: 1)
            events.append(.boss)
        }
    }

    /// Uma fila de naves iguais, com o mesmo espaço entre elas.
    private mutating func queueWave(_ sprite: Sprite) {
        let count = switch sprite {
        case .sentinel: 1
        case .rock, .gunner, .bomber: Int.random(in: 2...3, using: &random)
        default: Int.random(in: 4...6, using: &random)
        }
        let gap = sprite.width + 5, top = Self.rows - sprite.height
        let y = Int.random(in: 0...top, using: &random), up = Bool.random(using: &random)
        let shape = Int.random(in: 0..<3, using: &random)
        for i in 0..<count {
            let first = i == 0 ? 14 : gap
            switch shape {
            case 0: // Em fila.
                queue.append(Arrival(delay: first, sprite: sprite, y: y, vy: up ? 1 : -1))
            case 1: // Em escada.
                let step = (up ? 1 : -1) * i * (sprite.height + 1)
                queue.append(Arrival(delay: first, sprite: sprite, y: min(max(y + step, 0), top), vy: up ? 1 : -1))
            default: // Duas filas em espelho.
                queue.append(Arrival(delay: first, sprite: sprite, y: y, vy: 1))
                if abs(top - 2 * y) > sprite.height { queue.append(Arrival(delay: 0, sprite: sprite, y: top - y, vy: -1)) }
            }
        }
    }

    private mutating func add(_ sprite: Sprite, y: Int, vy: Int) {
        var t = make(sprite, x: columns, y: y)
        t.hp = sprite.hp * (Self.bosses.contains(sprite) ? 2 + lap : 1 + lap) / (Self.bosses.contains(sprite) ? 2 : 1)
        t.vy = vy
        t.home = y
        enemies.append(t)
    }

    // MARK: Movimento

    private mutating func move(_ i: Int) {
        var e = enemies[i]
        e.age += 1
        let top = Self.rows - e.height
        switch e.sprite {
        case .moth, .bomber:
            e.x -= 1
            e.bounce(e.home - 8, e.home + 8)
        case .wasp:
            e.x -= 1
            e.bounce(0, top)
        case .eye: // Entra a direito, atravessa na diagonal, e segue a direito.
            e.x -= 1
            let goal = top - e.home
            if e.x < columns * 3 / 4, e.y != goal { e.y += (goal - e.y).signum() }
        case .hopper: // Aos quadrados: anda, sobe, anda, desce.
            if e.age % 16 < 8 { e.x -= 2 } else { e.y = min(max(e.y + (e.age / 16 % 2 == 0 ? e.vy : -e.vy), 0), top) }
        case .dart: // Entra, pára, e arranca.
            if e.x > columns - 20 { e.x -= 1 } else if e.timer < 18 { e.timer += 1 } else { e.x -= 3 }
        case .sentinel: // Fica à direita, a subir e a descer, e depois vai-se embora.
            if e.x > columns - 24 || e.timer > 200 { e.x -= 1 } else { e.timer += 1; e.bounce(0, top) }
        case .whale, .crab, .drill, .hive, .wall, .skull:
            moveBoss(&e)
        default:
            e.x -= 1
        }
        enemies[i] = e

        if let pace = e.sprite.shotPace, e.age % pace == 0, e.x < columns - 2 { shoot(from: e, y: e.height / 2) }
    }

    private mutating func moveBoss(_ e: inout Thing) {
        let top = Self.rows - e.height, stop = columns - e.width - 3
        if e.timer == 0, e.x > stop { return e.x -= 1 }
        e.timer += 1
        switch e.sprite {
        case .whale: // Sobe e desce, com tiros a direito.
            e.bounce(0, top)
            if e.timer % 15 == 0 { shoot(from: e, y: e.height / 2) }
        case .crab: // Dispara das duas pinças. O meio é seguro.
            e.bounce(0, top)
            if e.timer % 18 == 0 { shoot(from: e, y: 1); shoot(from: e, y: e.height - 2) }
        case .drill: // Sobe e desce, pára, e arranca em frente. Depois recua.
            let phase = e.timer % 130
            if phase < 70 {
                if e.x < stop { e.x += 1 } else { e.bounce(0, top) }
                if phase % 20 == 0 { shoot(from: e, y: e.height / 2) }
            } else if phase >= 84 {
                e.x = phase < 108 ? max(e.x - 3, 0) : min(e.x + 3, stop)
            }
        case .hive: // Anda aos bocados e solta traças.
            if e.timer % 24 < 12 { e.bounce(0, top) }
            if e.timer % 36 == 0, enemies.count < 7 {
                var moth = make(.moth, x: e.x - 8, y: min(max(e.y + e.height / 2, 0), Self.rows - 5))
                moth.vy = e.timer / 36 % 2 == 0 ? 1 : -1
                moth.home = moth.y
                enemies.append(moth)
            }
        case .wall: // Uma parede de tiros, com uma abertura que muda de sítio.
            if e.timer % 3 == 0 { e.bounce(0, top) }
            if e.timer % 45 == 0 {
                let gap = Int.random(in: 0..<4, using: &random)
                for k in 0..<13 where k / 3 != gap { shoot(from: e, y: k * 4 + 1 - e.y) }
            }
        default: // A caveira anda num quadrado e dispara em leque.
            switch e.timer / 34 % 4 {
            case 0: e.y = min(e.y + 1, top)
            case 1: e.x = max(e.x - 1, columns / 2)
            case 2: e.y = max(e.y - 1, 0)
            default: e.x = min(e.x + 1, stop)
            }
            if e.timer % 24 == 0 { for vy in -1...1 { shoot(from: e, y: e.height / 2, vy: vy) } }
        }
    }

    private mutating func shoot(from e: Thing, y: Int, vy: Int = 0) {
        var bullet = make(.bullet, x: e.x - 2, y: e.y + y)
        bullet.vy = vy
        bullets.append(bullet)
    }

    private mutating func damage(_ id: Int, _ amount: Int, _ events: inout [Event]) {
        guard let i = enemies.firstIndex(where: { $0.id == id }) else { return }
        enemies[i].hp -= amount
        guard enemies[i].hp <= 0 else { return }
        let dead = enemies.remove(at: i)
        events.append(.boom(dead))
        score += 5 * dead.sprite.hp
        if Self.bosses.contains(dead.sprite) {
            // O que o chefe soltou desaparece com ele.
            events += enemies.map(Event.boom)
            enemies = []
            bullets = []
            level += 1
            lasers = min(lasers + 1, 5)
            lives = min(lives + 1, 3)
            startLevel()
            events.append(.level)
        } else if dead.sprite == .gunner || dead.sprite == .sentinel {
            pickups.append(make(.pickup, x: dead.x, y: dead.y))
        }
    }

    private mutating func make(_ sprite: Sprite, x: Int, y: Int) -> Thing {
        nextID += 1
        return Thing(id: nextID, sprite: sprite, x: x, y: y, fromX: x, fromY: y)
    }
}
