import Foundation

/// A língua dos textos. Nos ficheiros os textos estão em português, e `t` troca-os pela tradução.
enum Language: String, CaseIterable {
    case pt, en, es, fr, de, it

    static var current = Language(rawValue: UserDefaults.standard.string(forKey: "language") ?? "") ?? ofTheMac {
        didSet {
            UserDefaults.standard.set(current.rawValue, forKey: "language")
            Paint.forget()
        }
    }

    /// Sem escolha, a primeira língua do Mac que a app tenha. Senão, inglês.
    static var ofTheMac: Language { Locale.preferredLanguages.lazy.compactMap { Language(rawValue: String($0.prefix(2))) }.first ?? .en }

    /// O nome da língua, na própria língua.
    var title: String {
        switch self {
        case .pt: "Português"
        case .en: "English"
        case .es: "Español"
        case .fr: "Français"
        case .de: "Deutsch"
        case .it: "Italiano"
        }
    }

    /// Cada texto em inglês, espanhol, francês, alemão e italiano, por esta ordem. Cada `{}` é um valor.
    static let texts: [String: [String]] = [
        // Estilos
        "Ecrã de telemóvel": ["Phone screen", "Pantalla de móvil", "Écran de téléphone", "Handy-Display", "Schermo di cellulare"],
        "Ecrã de telemóvel escuro": ["Dark phone screen", "Pantalla de móvil oscura", "Écran de téléphone sombre", "Dunkles Handy-Display", "Schermo di cellulare scuro"],
        "Consola portátil": ["Handheld console", "Consola portátil", "Console portable", "Handheld-Konsole", "Console portatile"],
        "Consola dos anos 70": ["70s console", "Consola de los 70", "Console des années 70", "70er-Konsole", "Console anni 70"],
        "Escritório de 1995": ["1995 office", "Oficina de 1995", "Bureau de 1995", "Büro von 1995", "Ufficio del 1995"],
        "Telemóvel": ["Phone", "Móvil", "Téléphone", "Handy", "Cellulare"],
        "Telemóvel escuro": ["Dark phone", "Móvil oscuro", "Téléphone sombre", "Handy dunkel", "Cellulare scuro"],
        "Portátil": ["Handheld", "Portátil", "Portable", "Handheld", "Portatile"],
        "Anos 70": ["70s", "Años 70", "Années 70", "70er", "Anni 70"],

        // Menu do ícone
        "Jogar": ["Play", "Jugar", "Jouer", "Spielen", "Gioca"],
        "Estilo": ["Style", "Estilo", "Style", "Stil", "Stile"],
        "Tamanho": ["Size", "Tamaño", "Taille", "Größe", "Dimensioni"],
        "Grande": ["Large", "Grande", "Grand", "Groß", "Grande"],
        "Pequeno": ["Small", "Pequeño", "Petit", "Klein", "Piccolo"],
        "Ao centro": ["Center", "En el centro", "Au centre", "In der Mitte", "Al centro"],
        "Em cima, à esquerda": ["Top left", "Arriba a la izquierda", "En haut à gauche", "Oben links", "In alto a sinistra"],
        "Em cima, à direita": ["Top right", "Arriba a la derecha", "En haut à droite", "Oben rechts", "In alto a destra"],
        "Em baixo, à esquerda": ["Bottom left", "Abajo a la izquierda", "En bas à gauche", "Unten links", "In basso a sinistra"],
        "Em baixo, à direita": ["Bottom right", "Abajo a la derecha", "En bas à droite", "Unten rechts", "In basso a destra"],
        "Pausa automática": ["Auto-pause", "Pausa automática", "Pause automatique", "Automatische Pause", "Pausa automatica"],
        "Quando um agente pára": ["When one agent stops", "Cuando un agente para", "Quand un agent s'arrête", "Wenn ein Agent stoppt", "Quando un agente si ferma"],
        "Quando todos os agentes param": ["When all agents stop", "Cuando todos los agentes paran", "Quand tous les agents s'arrêtent", "Wenn alle Agenten stoppen", "Quando tutti gli agenti si fermano"],
        "Um agente parou": ["An agent stopped", "Un agente ha parado", "Un agent s'est arrêté", "Ein Agent hat gestoppt", "Un agente si è fermato"],
        "Língua": ["Language", "Idioma", "Langue", "Sprache", "Lingua"],
        "Atalho": ["Shortcut", "Atajo", "Raccourci", "Tastenkürzel", "Scorciatoia"],
        "Atalho atual: {}": ["Current shortcut: {}", "Atajo actual: {}", "Raccourci actuel : {}", "Aktuelles Tastenkürzel: {}", "Scorciatoia attuale: {}"],
        "Gravar novo atalho": ["Record new shortcut", "Grabar nuevo atajo", "Enregistrer un nouveau raccourci", "Neues Tastenkürzel aufnehmen", "Registra nuova scorciatoia"],
        "Carrega nas teclas do atalho novo": ["Press the keys for the new shortcut", "Pulsa las teclas del nuevo atajo", "Appuie sur les touches du nouveau raccourci", "Drücke die Tasten für das neue Kürzel", "Premi i tasti della nuova scorciatoia"],
        "Usa ⌘ ou ⌃, com mais uma destas: ⌃ ⌥ ⇧ ⌘.\nSe nada acontecer, outra app já usa esse atalho.": [
            "Use ⌘ or ⌃, plus another of these: ⌃ ⌥ ⇧ ⌘.\nIf nothing happens, another app already uses that shortcut.",
            "Usa ⌘ o ⌃, con otra de estas: ⌃ ⌥ ⇧ ⌘.\nSi no pasa nada, otra app ya usa ese atajo.",
            "Utilise ⌘ ou ⌃, avec une autre de ces touches : ⌃ ⌥ ⇧ ⌘.\nS'il ne se passe rien, une autre app utilise déjà ce raccourci.",
            "Nimm ⌘ oder ⌃ und noch eine davon: ⌃ ⌥ ⇧ ⌘.\nWenn nichts passiert, nutzt schon eine andere App dieses Kürzel.",
            "Usa ⌘ o ⌃, con un altro di questi: ⌃ ⌥ ⇧ ⌘.\nSe non succede nulla, un'altra app usa già questa scorciatoia."],
        "Este atalho não dá. Escolhe outro.": ["This shortcut can't be used. Choose another.", "Este atajo no se puede usar. Elige otro.", "Ce raccourci ne marche pas. Choisis-en un autre.", "Dieses Kürzel geht nicht. Wähle ein anderes.", "Questa scorciatoia non va bene. Scegline un'altra."],
        "Guardar": ["Save", "Guardar", "Enregistrer", "Sichern", "Salva"],
        "Cancelar": ["Cancel", "Cancelar", "Annuler", "Abbrechen", "Annulla"],
        "Som": ["Sound", "Sonido", "Son", "Ton", "Audio"],
        "Abrir com o Mac": ["Open at login", "Abrir al iniciar sesión", "Ouvrir à la connexion", "Bei der Anmeldung öffnen", "Apri al login"],
        "Ligar ao Codex": ["Connect to Codex", "Conectar con Codex", "Connecter à Codex", "Mit Codex verbinden", "Collega a Codex"],
        "Ligar": ["Connect", "Conectar", "Connecter", "Verbinden", "Collega"],
        "A app junta alguns hooks ao ficheiro ~/.codex/hooks.json, para saber quando o Codex trabalha ou espera por ti. Não guarda as conversas.\n\nDepois, abre o Codex e aprova os hooks: escreve /hooks no terminal, ou vai a Settings > Hooks na app.": [
            "The app adds a few hooks to the file ~/.codex/hooks.json, to know when Codex is working or waiting for you. It does not save your conversations.\n\nThen open Codex and approve the hooks: type /hooks in the terminal, or go to Settings > Hooks in the app.",
            "La app añade algunos hooks al archivo ~/.codex/hooks.json, para saber cuándo Codex trabaja o te espera. No guarda las conversaciones.\n\nDespués, abre Codex y aprueba los hooks: escribe /hooks en el terminal, o ve a Settings > Hooks en la app.",
            "L'app ajoute quelques hooks au fichier ~/.codex/hooks.json, pour savoir quand Codex travaille ou t'attend. Elle ne garde pas les conversations.\n\nEnsuite, ouvre Codex et approuve les hooks : tape /hooks dans le terminal, ou va dans Settings > Hooks dans l'app.",
            "Die App fügt der Datei ~/.codex/hooks.json einige Hooks hinzu, um zu wissen, wann Codex arbeitet oder auf dich wartet. Sie speichert keine Unterhaltungen.\n\nÖffne danach Codex und genehmige die Hooks: Tippe /hooks im Terminal oder geh in der App zu Settings > Hooks.",
            "L'app aggiunge alcuni hook al file ~/.codex/hooks.json, per sapere quando Codex lavora o ti aspetta. Non salva le conversazioni.\n\nPoi apri Codex e approva gli hook: scrivi /hooks nel terminale, o vai in Settings > Hooks nell'app."],
        "Não consegui mudar o ficheiro ~/.codex/hooks.json": ["Couldn't change the file ~/.codex/hooks.json", "No he podido cambiar el archivo ~/.codex/hooks.json", "Impossible de modifier le fichier ~/.codex/hooks.json", "Die Datei ~/.codex/hooks.json konnte nicht geändert werden", "Non sono riuscito a modificare il file ~/.codex/hooks.json"],
        "Sair": ["Quit", "Salir", "Quitter", "Beenden", "Esci"],
        "Não consigo ver os agentes": ["Can't see the agents", "No puedo ver los agentes", "Impossible de voir les agents", "Agenten nicht erreichbar", "Non riesco a vedere gli agenti"],
        "Nenhum agente a trabalhar": ["No agents working", "Ningún agente trabajando", "Aucun agent au travail", "Kein Agent arbeitet", "Nessun agente al lavoro"],
        "1 agente a trabalhar": ["1 agent working", "1 agente trabajando", "1 agent au travail", "1 Agent arbeitet", "1 agente al lavoro"],
        "{} agentes a trabalhar": ["{} agents working", "{} agentes trabajando", "{} agents au travail", "{} Agenten arbeiten", "{} agenti al lavoro"],
        "{} espera por ti": ["{} is waiting for you", "{} te espera", "{} t'attend", "{} wartet auf dich", "{} ti aspetta"],
        "{} acabou": ["{} is done", "{} ha terminado", "{} a terminé", "{} ist fertig", "{} ha finito"],

        // Ecrã inicial e resultados
        "Escolhe um jogo": ["Choose a game", "Elige un juego", "Choisis un jeu", "Wähle ein Spiel", "Scegli un gioco"],
        "Resultados": ["Results", "Resultados", "Résultats", "Ergebnisse", "Risultati"],
        "Som: ligado": ["Sound: on", "Sonido: sí", "Son : activé", "Ton: an", "Audio: sì"],
        "Som: desligado": ["Sound: off", "Sonido: no", "Son : coupé", "Ton: aus", "Audio: no"],
        "{} · {} a jogar · {} com agentes a trabalhar": [
            "{} · {} played · {} with agents working", "{} · {} jugando · {} con agentes trabajando", "{} · {} de jeu · {} avec des agents au travail",
            "{} · {} gespielt · {} mit arbeitenden Agenten", "{} · {} di gioco · {} con agenti al lavoro",
        ],
        "1 jogo": ["1 game", "1 partida", "1 partie", "1 Spiel", "1 partita"],
        "{} jogos": ["{} games", "{} partidas", "{} parties", "{} Spiele", "{} partite"],
        "Ainda sem resultados": ["No results yet", "Aún sin resultados", "Pas encore de résultats", "Noch keine Ergebnisse", "Ancora nessun risultato"],
        "sem data": ["no date", "sin fecha", "sans date", "ohne Datum", "senza data"],
        "Voltar": ["Back", "Volver", "Retour", "Zurück", "Indietro"],

        // Pausa
        "Pausa": ["Paused", "Pausa", "Pause", "Pause", "Pausa"],
        "Agentes": ["Agents", "Agentes", "Agents", "Agenten", "Agenti"],
        "espera por ti · {}": ["waiting for you · {}", "te espera · {}", "t'attend · {}", "wartet auf dich · {}", "ti aspetta · {}"],
        "e mais {}": ["and {} more", "y {} más", "et {} de plus", "und {} weitere", "e altri {}"],
        "Continuar": ["Continue", "Continuar", "Continuer", "Weiter", "Continua"],
        "Sair do jogo": ["Leave game", "Salir del juego", "Quitter le jeu", "Spiel verlassen", "Esci dal gioco"],
        "Esc esconde o jogo": ["Esc hides the game", "Esc oculta el juego", "Échap masque le jeu", "Esc blendet das Spiel aus", "Esc nasconde il gioco"],

        // Pontos e recordes
        "Recorde {}": ["Best {}", "Récord {}", "Record {}", "Rekord {}", "Record {}"],
        "Novo recorde!": ["New record!", "¡Nuevo récord!", "Nouveau record !", "Neuer Rekord!", "Nuovo record!"],
        "Fim. {} pontos": ["Game over. {} points", "Fin. {} puntos", "Fini. {} points", "Ende. {} Punkte", "Fine. {} punti"],
        "{} minas, {} s": ["{} mines, {} s", "{} minas, {} s", "{} mines, {} s", "{} Minen, {} s", "{} mine, {} s"],
        "nível {}": ["level {}", "nivel {}", "niveau {}", "Level {}", "livello {}"],
        "Nível {}": ["Level {}", "Nivel {}", "Niveau {}", "Level {}", "Livello {}"],
        "Nível {} · {} linhas": ["Level {} · {} lines", "Nivel {} · {} líneas", "Niveau {} · {} lignes", "Level {} · {} Reihen", "Livello {} · {} righe"],
        "Nível {} · Laser {}": ["Level {} · Laser {}", "Nivel {} · Láser {}", "Niveau {} · Laser {}", "Level {} · Laser {}", "Livello {} · Laser {}"],
        "Nível {} · até {}": ["Level {} · first to {}", "Nivel {} · hasta {}", "Niveau {} · jusqu'à {}", "Level {} · bis {}", "Livello {} · fino a {}"],
        "Tamanho {}": ["Length {}", "Tamaño {}", "Taille {}", "Länge {}", "Lunghezza {}"],
        "Maior: {}": ["Highest: {}", "Mayor: {}", "Max : {}", "Höchste: {}", "Massimo: {}"],
        "Minas por marcar: {}": ["Mines left: {}", "Minas por marcar: {}", "Mines à marquer : {}", "Minen übrig: {}", "Mine da segnare: {}"],
        "{} a {}": ["{} to {}", "{} a {}", "{} à {}", "{} zu {}", "{} a {}"],

        // Ajudas
        "Clica ou carrega no espaço para jogar outra vez": [
            "Click or press space to play again", "Haz clic o pulsa espacio para jugar otra vez", "Clique ou appuie sur espace pour rejouer",
            "Klick oder Leertaste: noch einmal spielen", "Clicca o premi spazio per giocare ancora",
        ],
        "Clica para jogar outra vez": ["Click to play again", "Haz clic para jugar otra vez", "Clique pour rejouer", "Klick: noch einmal spielen", "Clicca per giocare ancora"],
        "Clica para lançar · Esc faz pausa": [
            "Click to launch · Esc: pause", "Haz clic para lanzar · Esc: pausa", "Clique pour lancer · Échap : pause", "Klick: Ball starten · Esc: Pause", "Clicca per lanciare · Esc: pausa",
        ],
        "Clica para começar · Os tiros saem sozinhos · Clique: laser · Esc: pausa": [
            "Click to start · Shots fire on their own · Click: laser · Esc: pause", "Haz clic para empezar · Los disparos salen solos · Clic: láser · Esc: pausa",
            "Clique pour commencer · Les tirs partent tout seuls · Clic : laser · Échap : pause", "Klick: starten · Schüsse kommen von selbst · Klick: Laser · Esc: Pause",
            "Clicca per iniziare · I colpi partono da soli · Clic: laser · Esc: pausa",
        ],
        "Usa as setas · Esc: pausa": ["Use the arrow keys · Esc: pause", "Usa las flechas · Esc: pausa", "Utilise les flèches · Échap : pause", "Pfeiltasten benutzen · Esc: Pause", "Usa le frecce · Esc: pausa"],
        "A seguir": ["Next", "Siguiente", "Suivant", "Nächster", "Prossimo"],
        "← →  mover\n↑  rodar\n↓  descer\nespaço  largar": [
            "← →  move\n↑  rotate\n↓  down\nspace  drop", "← →  mover\n↑  girar\n↓  bajar\nespacio  soltar", "← →  bouger\n↑  tourner\n↓  descendre\nespace  lâcher",
            "← →  bewegen\n↑  drehen\n↓  senken\nLeertaste  ablegen", "← →  muovi\n↑  ruota\n↓  scendi\nspazio  lascia",
        ],
        "Seta para cima: voar · Esc: pausa": ["Up arrow: flap · Esc: pause", "Flecha arriba: volar · Esc: pausa", "Flèche haut : voler · Échap : pause", "Pfeil hoch: fliegen · Esc: Pause", "Freccia su: vola · Esc: pausa"],
        "Seta para cima para jogar outra vez": ["Up arrow to play again", "Flecha arriba para jugar otra vez", "Flèche haut pour rejouer", "Pfeil hoch: noch einmal spielen", "Freccia su per giocare ancora"],
        "Clique: abrir · Botão direito: bandeira · Esc: pausa": [
            "Click: open · Right click: flag · Esc: pause", "Clic: abrir · Botón derecho: bandera · Esc: pausa", "Clic : ouvrir · Clic droit : drapeau · Échap : pause",
            "Klick: öffnen · Rechtsklick: Flagge · Esc: Pause", "Clic: apri · Tasto destro: bandiera · Esc: pausa",
        ],
        "Ganhaste em {} s! Clica para jogar com mais minas": [
            "You won in {} s! Click to play with more mines", "¡Has ganado en {} s! Haz clic para jugar con más minas", "Gagné en {} s ! Clique pour jouer avec plus de mines",
            "Gewonnen in {} s! Klick: mit mehr Minen spielen", "Hai vinto in {} s! Clicca per giocare con più mine",
        ],
        "Era uma mina. Clica para jogar outra vez": [
            "That was a mine. Click to play again", "Era una mina. Haz clic para jugar otra vez", "C'était une mine. Clique pour rejouer", "Das war eine Mine. Klick: noch einmal spielen", "Era una mina. Clicca per giocare ancora",
        ],
        "Ganhaste!": ["You won!", "¡Has ganado!", "Gagné !", "Gewonnen!", "Hai vinto!"],
        "Ganhou o Mac": ["The Mac won", "Ha ganado el Mac", "Le Mac a gagné", "Der Mac hat gewonnen", "Ha vinto il Mac"],
        "Clica ou carrega no espaço: o Mac fica mais rápido": [
            "Click or press space: the Mac gets faster", "Haz clic o pulsa espacio: el Mac será más rápido", "Clique ou appuie sur espace : le Mac devient plus rapide",
            "Klick oder Leertaste: Der Mac wird schneller", "Clicca o premi spazio: il Mac diventa più veloce",
        ],
        "Clica ou carrega no espaço para a desforra": [
            "Click or press space for a rematch", "Haz clic o pulsa espacio para la revancha", "Clique ou appuie sur espace pour la revanche", "Klick oder Leertaste: Revanche", "Clicca o premi spazio per la rivincita",
        ],
        "Clica para começar · Rato ou setas ↑ ↓ · Esc: pausa": [
            "Click to start · Mouse or arrows ↑ ↓ · Esc: pause", "Haz clic para empezar · Ratón o flechas ↑ ↓ · Esc: pausa", "Clique pour commencer · Souris ou flèches ↑ ↓ · Échap : pause",
            "Klick: starten · Maus oder Pfeile ↑ ↓ · Esc: Pause", "Clicca per iniziare · Mouse o frecce ↑ ↓ · Esc: pausa",
        ],
        "Rato: apontar, segurar para andar · Setas: ← → rodar, ↑ andar · Os tiros saem sozinhos": [
            "Mouse: aim, hold to move · Arrows: ← → turn, ↑ move · Shots fire on their own", "Ratón: apuntar, mantener para avanzar · Flechas: ← → girar, ↑ avanzar · Los disparos salen solos",
            "Souris : viser, maintenir pour avancer · Flèches : ← → tourner, ↑ avancer · Les tirs partent tout seuls", "Maus: zielen, halten zum Fliegen · Pfeile: ← → drehen, ↑ fliegen · Schüsse kommen von selbst",
            "Mouse: mira, tieni premuto per avanzare · Frecce: ← → gira, ↑ avanza · I colpi partono da soli",
        ],
    ]
}

/// O texto na língua escolhida, com os valores no lugar de cada `{}`.
func t(_ text: String, _ values: Any...) -> String {
    let place = Language.allCases.firstIndex(of: .current)!
    let found = place == 0 ? text : Language.texts[text]?[place - 1] ?? text
    guard !values.isEmpty else { return found }
    let parts = found.components(separatedBy: "{}")
    return parts.enumerated().map { i, part in i < values.count && i < parts.count - 1 ? "\(part)\(values[i])" : part }.joined()
}
