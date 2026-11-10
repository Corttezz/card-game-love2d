# Frente: trailer-gameplay (Grimoire)

> **Nome do jogo (10/11/2026):** o jogo agora se chama **Runemoire** (antes Grimoire). Este histórico mantém o nome antigo; os arquivos `grimoire_gameplay_*` não foram renomeados. A versão com o nome novo é `runemoire_gameplay_*` (frente nome-runemoire).


> **Correção (10/11/2026): áudio licenciado (Daniel, 10/11/2026).** As marcas deste arquivo como "não publicável até trocar ou licenciar os SFX", "ElevenLabs free, sem uso comercial" ou "regerar/regenerar antes de vender" são históricas e não valem mais; não regerar nem trocar áudio por causa de licença.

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
- Pode usar os SFX e a música já usados nos cortes aprovados. Se entrar SFX do ElevenLabs free, o vídeo sai marcado **"não publicável até trocar ou licenciar os SFX"**. — **áudio licenciado (Daniel, 10/11/2026)**
- Não sobrescrever masters nem tomadas antigos. Nada para Steam ou depot, nenhuma publicação.
- Commits em nome de Daniel Cortez, sem Co-Authored-By nem menção a Claude/Grok/Codex, sem push. Suíte completa só via `E:\dev\projects\_handoff\grimoire\suite_lock.sh`.
- Elementos aprovados (castelo no centro, arte-assinatura) não mudam.

### Insumos
- Corte 13c e o pipeline dele: `docs/handoff/trailer-do-zero/` (corte13.md, `corte/edl.py`, `build_video.py`, `mix.py`, `mux.py`) e `E:\dev\projects\card-game-trailer\build\timeline_c13c\`.
- Gravador headless: worktree `E:\dev\projects\card-game-trailer-zero` (branch `trailer-do-zero`); tomadas em `%APPDATA%\LOVE\card-game-trailer-v9\`.
- Textos aprovados: seção "Textos aprovados (01/11 16:39)" em `trailer-do-zero.md`.

## Entrega (grimoire-dev, 2026-11-07)

> **NÃO PUBLICÁVEL ATÉ TROCAR OU LICENCIAR OS SFX** (SFX do jogo gerados no ElevenLabs free; outros 5 arquivos do jogo sem origem documentada). Ninguém ouviu a mixagem: o som foi conferido só por medida. — **áudio licenciado (Daniel, 10/11/2026)**

- **Arquivos** em `E:\dev\projects\card-game-trailer\build\trailer\` (nomes novos; nenhum master antigo tocado):
  - `grimoire_gameplay_1080p.mp4`: 1920x1080, 60 fps, H.264 High, AAC 320k.
  - `grimoire_gameplay_720p.mp4`: 1280x720, 60 fps, H.264 High, AAC 256k.
  - `grimoire_gameplay_mobile.mp4`: 1280x720, 60 fps, H.264 High@4.0, 2 passadas, AAC 128k, 20,1 MB.
- **Duração:** 69,42 s (corte final da rodada 4, commit da branch `trailer-gameplay`). **Gameplay real:** 62,61 de 69,42 s = **90,2%**. Só o logo (6,8 s) não é captura. Nenhuma imagem de IA.
- **Pico:** golpe letal no Monarca do Inverno a 56,09 s (80,8%), no drop da faixa.
- **Som:** −14,1 LUFS no 1080p e no 720p e −14,3 no celular. True peak de −1,9, −1,4 e −1,2 dBTP.
- **Ordem do filme:**
  1. Gancho com o Rei-Carniça.
  2. Escolha da classe.
  3. A estrada e o primeiro turno inteiro (2 cartas, 11,1 s num plano só).
  4. A vitória e os espólios (deck de 3 cartas).
  5. A encruzilhada, com o clique.
  6. O combo do ato 2 (vida de 108 para 58).
  7. O deck de 10 cartas.
  8. O mago no ato 3 e o ladino no ato 5.
  9. O Tirano partindo uma corrente.
  10. O Monarca congelando a mão e derrubando o herói.
  11. O LETHAL, a morte e o troféu.
  12. O logo.

  Roteiro em `trailer-gameplay/roteiro.md`.
- **Tomadas:** headless, 1 `lovec` por vez, identidade `card-game-trailer-v9`, save real intocado, sem janela e sem matar processo por nome.
  - Saída: `%APPDATA%\LOVE\card-game-trailer-v9\trailer_gameplay\`, com `audio.jsonl`.
  - Tomadas: `gp_class`, `gp_first`, `gp_fork`, `gp_mid2_ram_cultist`, `gp_spoils`, `gp_mage_a3`, `gp_rogue_a5`, `gp_tyrant`, `gp_monarch`, `zero_carrion_c10c` (regravada nesta pasta).
  - Gravadas e não usadas: `gp_probe`, `gp_mid`, `gp_mid2_moon_gargoyle`, `zero_monarch` e `zero_tyrant`.
  - Gravador: `tools/trailer_record.lua` (`SHOTS.gp_*`).
- **Textos:** só os aprovados em 01/11 16:39:
  - 145 LIVING CARDS.
  - 6 ACTS.
  - 42 CREATURES.
  - EVERY BOSS / BREAKS THE RULES.
  - CHAINS.
  - FROST.
  - BREAK THEM BACK.
  - A ROGUELIKE DECKBUILDER (no logo).

  Os números foram recontados no código em 07/11: 145 cartas, 6 atos e 42 criaturas. Nenhum texto novo ⚠️.
- **Áudio, origem e licença** (lista completa em `build\trailer\gameplay\mix\mix_sources.json`):
  - Música: `audio/music/boss-abyss_tyrant.mp3` (ACE-Step 1.5 local, uso comercial).
  - 62 SFX do jogo em `audio/sfx/...`: ElevenLabs free, **sem uso comercial confirmado**. — **áudio licenciado (Daniel, 10/11/2026)**
  - `audio/sword-sound-260274.mp3`, `audio/clickselect2-92097.mp3` e `audio/punching-light-armour-87442.mp3`: padrão Pixabay pelo nome, origem não documentada.
  - `audio/hoverCard.wav` e `audio/deckStart.mp3`: origem não documentada.
- **Revisão independente:**
  - Rodada 1: não aprovado (`revisao-1.md`; resposta em `resposta-1.md`, com 3 tomadas novas).
  - Rodada 2: não aprovado, 19 de 21 critérios ≥ 9 (`revisao-2.md`).
  - Rodada 3: não aprovado, 20/21 ≥ 9; só C3 (sincronia) com 8 (`revisao-3.md`).
- **Rodada 4: PASS**, os 21 critérios (C1 a C14 e G1 a G7) com nota ≥ 9 (`revisao-4.md`). Notas opcionais para um corte futuro: os cortes de 40,81 e 44,86 poderiam ir para os ataques fortes de 40,42 e 44,41, e a tela do deck de 3 cartas fica parada 1,85 s.
- **Créditos gastos:** 0 (nada de PixelLab pago, Scenario, ElevenLabs ou Higgsfield).
- **Commits:** branch `trailer-gameplay`, worktree `E:\dev\projects\card-game-trailer-gameplay`, em nome de Daniel Cortez, sem push. Main intocada.
- **Merge na main / build de release:** não se aplica, é trailer. Nada para a Steam ou o depot.

### Pontos para o Daniel decidir
1. O Rei-Carniça abre o filme (gancho, sem texto), mas não tem regra própria no código. "EVERY BOSS / BREAKS THE RULES." aparece só sobre o Tirano e o Monarca, que têm. Vale assim?
2. "WISHLIST ON STEAM" no logo é o mesmo fecho dos cortes aprovados (9 e 13c), mas não está na lista de 01/11. Confirmar.
3. Licença dos SFX: até trocar ou licenciar, nada é publicável. — **áudio licenciado (Daniel, 10/11/2026)**
4. Escuta humana da mixagem (fone e caixa).
