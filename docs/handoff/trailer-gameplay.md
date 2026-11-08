# Frente: trailer-gameplay (Grimoire)

## Frente
_Pedido do Daniel em 07/11/2026, pelo chat do Grimoire Lead. Nível M. Executor: Grimoire Dev._

Pedido do Daniel, nas palavras dele: "gere uma versão alternativa a essa [o corte 13c] … ver o jogo, o que que é o jogo de fato. É só isso por enquanto."

### Objetivo
Fazer uma versão **alternativa** ao corte 13c (`E:\dev\projects\card-game-trailer\build\trailer\grimoire_trailer_c13c_720p.mp4`), sem substituí-lo. O foco é mostrar **o jogo como ele é de fato**: quem assiste precisa sair sabendo o que é o Grimoire e como se joga.

### O que precisa aparecer (gameplay real, capturado do jogo)
- O laço do jogo, na ordem em que se joga: a estrada ou o mapa do ato, a escolha do caminho, o combate por turnos com cartas, a recompensa e o deck crescendo, e um chefe.
- **Combate legível:** mão de cartas, custo e efeito lidos na tela, carta jogada, dano ou efeito acontecendo, intenção do inimigo, fim de turno. Pelo menos um turno inteiro mostrado sem corte picado.
- Variedade real: mais de um ato ou bioma, mais de uma classe ou estilo de deck, se o jogo tiver.
- Um momento forte de gameplay (combo, virada, chefe quebrando a regra) perto de 80% do vídeo.
- Final com o nome do jogo.

### Critério de pronto
- Duração entre 60 e 90 s, a decidir pelo ritmo.
- Pelo menos 80% do tempo de tela é captura real do jogo. Salões do Higgsfield e outras imagens de IA no máximo como ponte curta; o corte 13c continua sendo a versão cinematográfica.
- Textos na tela curtos e em inglês, só os aprovados ou novos marcados ⚠️ para o Daniel decidir. Cada texto descreve algo verdadeiro do jogo (números conferidos no código).
- Entregáveis: 1080p, 720p e uma versão leve para celular (H.264, menos de 25 MB) em `build\trailer\` com nomes novos (`grimoire_gameplay_*`).
- Revisão independente com nota ≥ 9 em todos os critérios, como na régua do `trailer-do-zero.md` (o corte só sai depois da aprovação). Depois o Grimoire Lead revisa antes do Daniel.

### Limites
- Só headless: nunca abrir janela, nunca roubar o foco do PC, nunca abrir o jogo na tela. Captura headless, 1 `lovec` por vez, identidade `card-game-trailer-v9`, nunca o save real. Nunca matar processo por nome (só PID verificado).
- Nada pago: 0 crédito, sem PixelLab pago, sem Scenario, sem gerar no ElevenLabs, sem Higgsfield novo.
- Pode usar os SFX e a música já usados nos cortes aprovados. Se entrar SFX do ElevenLabs free, o vídeo sai marcado **"não publicável até trocar ou licenciar os SFX"**.
- Não sobrescrever masters nem tomadas antigos. Nada para Steam ou depot, nenhuma publicação.
- Commits em nome de Daniel Cortez, sem Co-Authored-By nem menção a Claude/Grok/Codex, sem push. Suíte completa só via `E:\dev\projects\_handoff\grimoire\suite_lock.sh`.
- Elementos aprovados (castelo no centro, arte-assinatura) não mudam.

### Insumos
- Corte 13c e o pipeline dele: `docs/handoff/trailer-do-zero/` (corte13.md, `corte/edl.py`, `build_video.py`, `mix.py`, `mux.py`) e `E:\dev\projects\card-game-trailer\build\timeline_c13c\`.
- Gravador headless: worktree `E:\dev\projects\card-game-trailer-zero` (branch `trailer-do-zero`); tomadas em `%APPDATA%\LOVE\card-game-trailer-v9\`.
- Textos aprovados: seção "Textos aprovados (01/11 16:39)" em `trailer-do-zero.md`.

## Entrega
_(Grimoire Dev preenche: caminhos dos mp4, duração, resolução, % de gameplay real, lista de tomadas, origem e licença de cada áudio, textos usados, notas da revisão, commits, créditos gastos = 0.)_
