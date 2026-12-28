# Notas técnicas

Como a app funciona por dentro. A apresentação está no [README](README.md), em inglês.

## Como funciona

- Um ícone na barra de menus abre o jogo (**Jogar**) e fecha a app (**Sair**). És tu que abres o jogo.
- **⌥⌘G** (Option + Command + G), em qualquer app, também abre o jogo. Com o jogo aberto, esconde-o e guarda-o. No ícone, em **Atalho**, vês o atual e podes gravar outro.
- A app abre sozinha com o Mac, sem mostrar o jogo. Desliga-se no ícone, em **Abrir com o Mac**, ou nas Definições do Sistema, em Início de sessão.
- O jogo aparece ao centro, dentro de um aparelho antigo. À volta vê-se o ecrã do Mac, um pouco escuro.
- O fundo do ecrã do aparelho deixa ver o que está por trás, para acompanhar o trabalho a jogar (`opacity`, em `Style.swift`).
- O ecrã do aparelho é sempre 3:2, em qualquer Mac, por isso o campo de jogo é igual em todos os ecrãs.
- O primeiro ecrã tem um mosaico para cada minijogo.
- **Esc** no jogo faz pausa e abre um menu: **Continuar**, **Som** ou **Sair do jogo** (volta aos mosaicos). Ao lado mostra os agentes: quem espera por ti, quem está a trabalhar e há quanto tempo. O tempo conta desde que a app os viu nesse estado.
- **Esc** outra vez esconde tudo. O jogo fica guardado, e **Jogar** continua onde estava.
- Se a app fechar ou o Mac reiniciar, o jogo a meio também fica guardado (a cada segundo, na preferência `saved`). **Jogar** continua-o.
- Também dá para jogar sem agentes a trabalhar.
- O jogo pausa sozinho e esconde-se quando um agente pára, e volta quando esse agente recomeça. No ícone da barra de menus, em **Pausa automática**, podes mudar para pausar só quando todos os agentes param.
- Em **Tamanho**, no mesmo menu, escolhes o aparelho **Grande** ou **Pequeno**. O pequeno ocupa um quarto do ecrã, num canto ou ao centro, e não escurece o resto.
- Se outra app passar para a frente, o jogo continua e recupera o teclado.
- Se o ecrã do jogo se desligar ou mudar de tamanho, o jogo passa para um ecrã que exista, com o aparelho à medida, e espera no menu de pausa. Ligar outro ecrã não o interrompe.
- Se foste tu a esconder o jogo, ele só volta com **Jogar** ou com o atalho.
- Sempre que um agente acaba, ou fica à espera de uma resposta, aparece uma notificação dentro do jogo.
- Se o jogo bloquear enquanto tapa o ecrã, fecha-se sozinho ao fim de cerca de 3 segundos.

Minijogos (todos se jogam só com uma mão):

- Breaking Changes (partir tijolos): rato ou setas; clique ou espaço para lançar a bola.
- Infinite Loop (a cobra): só com as setas. Sair por um lado é entrar pelo outro.
- Bug Hunt (naves): rato ou setas; os tiros saem sozinhos; clique ou espaço para o laser. Há 10 naves diferentes e 6 chefes, um por nível.
- Full Stack (blocos que caem): ← → mover, ↑ rodar, ↓ descer mais depressa, espaço largar.
- Cloud Nine (voar entre canos): só a seta para cima.
- Edge Case (minas): clique abre, botão direito (ou ctrl+clique) põe bandeira. Clicar num número com as bandeiras certas abre as casas à volta.
- 2048: setas.
- Ping Me (raquetes, contra o Mac): rato ou setas ↑ ↓. Ganha quem chegar aos 7; cada vitória torna o Mac mais rápido.
- Rocky Deploy (rochas no espaço): rato (apontar, segurar o botão para andar) ou setas (← → rodar, ↑ andar). Os tiros saem sozinhos.

## Recordes

Cada jogo guarda o melhor resultado, só neste Mac (nas preferências da app, `record.<jogo>`). Aparece na barra de cima e no mosaico, e conta mesmo se saíres a meio.
Quase todos contam pontos. No Ping Me conta o nível mais alto que venceste. No Edge Case conta o tabuleiro com mais minas e, com as mesmas minas, o melhor tempo.
Ao passar o recorde a meio do jogo, aparece um aviso. No Ping Me e no Edge Case o resultado só se sabe no fim, por isso o aviso também.

O botão **Resultados**, no ecrã inicial, mostra os 5 melhores resultados de cada jogo com a data, o número de jogos, o tempo jogado e quanto desse tempo foi com agentes a trabalhar.
Um jogo conta quando acaba, ou quando sais a meio já com pontos. Isto fica em `history.<jogo>`.
As chaves usam os nomes internos dos jogos (`Minigame`, em `HomeScene.swift`): por exemplo, o Infinite Loop é `Snake`.
Para apagar tudo de um jogo, com a app fechada: `defaults delete com.samuapps.humanentertainer "record.Snake"` e o mesmo com `"history.Snake"`.

## Sons

Os sons são feitos por contas, em `Sound.swift`, sem ficheiros. As notas são iguais em todos os estilos, mas o timbre muda com o estilo.
Quando um agente fica à espera de uma resposta, toca uma campainha. Quando só acaba, não toca nada.
Ligam-se e desligam-se no ecrã inicial, no menu de pausa ou no ícone da barra de menus.

## Estilos

No fundo do ecrã inicial, ou no ícone da barra de menus em **Estilo**, escolhes o aspeto de todos os jogos: Ecrã de telemóvel, Ecrã de telemóvel escuro (pontos verdes em fundo preto), Consola portátil (verde-azulada, com ecrã âmbar), Consola dos anos 70 (numa televisão de madeira) ou Escritório de 1995 (num monitor bege).
Cada estilo tem o seu aparelho, desenhado em `Device.swift`. Lá também se muda o tamanho dele (`share`) e quanto escurece à volta (`shade`). Os botões do aparelho são só decoração.
A app lembra-se da escolha. Dá para mudar com um jogo a meio, sem o perder.
Todos os jogos se desenham com as peças de `Paint`, em `Style.swift`. Um jogo novo usa essas peças e fica com todos os estilos.
As peças dos dois telemóveis são desenhadas ponto a ponto, em `LCD.swift`.
As letras Jersey 10 e Silkscreen estão em `Fonts/`, com a licença (SIL Open Font License).

## Línguas

Português, inglês, espanhol, francês, alemão e italiano. Muda-se no ícone da barra de menus, em **Língua**. Sem escolha, fica a língua do Mac, ou inglês se a app não a tiver.
Os nomes dos jogos são iguais em todas as línguas.
No código, os textos escrevem-se em português dentro de `t("...")`. As traduções estão em `Language.swift`, e um teste avisa se faltar alguma. Os registos ficam em português.

## Deteção dos agentes

A app pergunta a cada ferramenta a cada segundo durante o jogo, e a cada 5 segundos com o jogo escondido. Se uma falhar, as outras continuam.
As fontes estão em `AgentMonitor.sources`. Uma fonte nova é uma função que devolve os agentes, ou `nil` se a ferramenta não estiver instalada.

- **Claude Code**: corre `claude agents --json`. Contam as sessões com o estado `busy`, dentro e fora do T3 Code. Sem o comando do terminal, usa o que vem dentro do Claude Desktop.
- **OpenCode 2**: pergunta ao serviço local dele (`OpenCode.swift`). O endereço e a palavra-passe vêm de `~/.local/state/opencode/service.json`. Só fala com este Mac, e nunca abre o serviço. Um subagente conta como parte da sessão que o abriu. Não vê o OpenCode 1, nem o que corre com `--standalone` ou `opencode serve`.
- **Codex**: usa hooks (`Codex.swift`). Liga-se e desliga-se no ícone, em **Ligar ao Codex**, que só aparece com a pasta `~/.codex`. Depois é preciso aprovar os hooks no Codex. Eles escrevem o estado, o processo e a pasta de cada sessão em `~/Library/Application Support/Human Entertainer/codex`. Um pedido só conta como à espera de ti ao fim de 8 segundos, porque o Codex pode decidir sozinho (modo "Approve for me"). Se o Codex acabar com uma pergunta aberta, conta como à espera de ti até ao pedido seguinte. Ao autorizar um comando, o Codex só volta a contar como a trabalhar quando esse comando acaba.

## Registos

A app escreve no registo do macOS tudo o que decide, e porquê. Os agentes aparecem só pelo pid.

```sh
log show --last 10m --style compact --predicate 'subsystem == "com.samuapps.humanentertainer"'   # os últimos 10 minutos
log stream --style compact --predicate 'subsystem == "com.samuapps.humanentertainer"'            # em direto
```

## Construir e testar

```sh
./build.sh    # cria "build/Human Entertainer.app"
swift test
```
