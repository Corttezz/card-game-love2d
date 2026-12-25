---
name: cena-v2-revisao
description: Documento de controle do acabamento visual da cena nova (CENA_V2). Matriz de tudo que aparece na tela, fila, diário e comandos. LER PRIMEIRO ao retomar.
type: project
---

# Cena V2: controle da revisão visual

**Regra do Daniel (25/12/2026):** revisar sempre todas as profundidades, todos os cenários, tudo que pode aparecer na tela, em toda distância. Nada pode ficar perdido no meio do caminho. Só parar quando estiver no máximo.

**Estado:** padrão do jogo desde 25/12/2026, liberado pelo Daniel. `CENA_V2=0` volta ao cenário antigo. Passagem para outra sessão: `docs/handoff/2026-12-25-cena-nova.md`.

## Como retomar (contexto perdido ou compactado)
1. Ler este arquivo inteiro. O estado real está em **Fila** e **Diário**.
2. Seguir do primeiro item aberto da Fila. Um item por vez: antes, mudança, depois, veredito, diário.
3. Ao terminar um item, atualizar a Fila e a Matriz AQUI, na hora. Nunca deixar estado só na conversa.
4. Imagem "antes" da rodada: `scratchpad/antes/`. Referência: `tools/preview_out/fork_ideias/referencia_luz.png`.

## Onde mexer
| Assunto | Arquivo |
|---|---|
| Luz por profundidade, sombra por fonte, brilho | `engine/SceneLight.lua` |
| Posição e força de cada fonte | `src/data/light_points.lua` |
| Ajustes por ato, ganchos, chegada | `src/data/scene_v2.lua` |
| Estrada, castelo, painter | `src/ui/WorldRoad.lua` (teto de 200 locals) |
| Textura da estrada | `engine/RoadTiles.lua` |
| Sombra do sol | `engine/ShadowEngine.lua` |
| Arte nova | `assets/sprites/world_v2/` (originais intactos em `world/`) |

## Comandos
- Auditoria de luz: `python tools/auditoria_luz.py`
- Varredura de tudo: `python tools/varredura_cena.py` (saída em tools/preview_out/fork_ideias/varredura_*.png)
- Lojas, descanso, evento, mini-chefe e troca de ato: `python tools/varredura_cena.py paradas` (gera varredura_marcos.png e varredura_troca.png)
- Portão do chefe: `PORTA_ACTS=1-2 lovec . test_one shot_porta_castelo`
- Comandos longos: gravar em arquivo `.sh` e rodar. No máximo 3 processos em paralelo.

## Matriz de checagem (6 atos cada)
Marcar só depois de OLHAR a imagem do estado atual. `ok` / `ruim: motivo` / `-` não visto desde a última mudança.

| Situação | O que olhar | A1 | A2 | A3 | A4 | A5 | A6 |
|---|---|---|---|---|---|---|---|
| Encruzilhada descanso/batalha/loja | luz, sombra, ramos, rótulos | ok | ok | ok | ok | ok | ok |
| Encruzilhada evento/elite/loja | cor das fontes | ok | ok | ok | ok | ok | ok |
| Viagem: poste longe, médio, perto, saindo da tela | brilho, corte, contorno | ok | ok | ok | ok | ok | ok |
| Viagem: objeto surgindo na crista | nada flutua, nada na frente | ok | ok | ok | ok | ok | ok |
| Inimigo longe, médio, parado na luta | luz do castelo atrás, poste | ok | ok | ok | ok | ok | ok |
| Parado na loja, descanso, evento | poste não cobre o lugar | ok | ok | ok | ok | ok | ok |
| Mini-chefe (andar 11) | luz do marco, castelo grande | ok | ok | ok | ok | ok | ok |
| Portão do chefe fechado e aberto | pares, porta livre, clarão | ok | ok | ok | ok | ok | ok |
| Hora 0,62 (início do ato) e 1,0 (fim) | luz forte ou fraca demais | ok | ok | ok | ok | ok | ok |
| Troca de ato | sem salto, sem travada | ok | ok | ok | ok | ok | ok |
| Tela 4:3, 16:9 e ultralarga | nada cortado | ok | ok | ok | ok | ok | ok |

## Fila
| # | Item | Estado |
|---|---|---|
| 1 | Sombra por fonte de luz | FEITO, vista na encruzilhada, viagem e portão |
| 2 | Luz mais forte colada na fogueira do que na estrada | FEITO nos 6 atos (encruzilhada, 0,82) |
| 3 | Sombra chapada da bandeira de batalha | FEITO, vista de perto nos 6 atos |
| 4 | Estrada do ato 4 lisa e com contorno pontilhado | FEITO (snowTrack em RoadTiles; pontilhado era o traço roadEdge do `decorate`, desligado por WorldRoad.EDGE_INK.frost=0) |
| 5 | Céu do ato 5 e sol do ato 6 sem vida | brilho do céu pronto (setSky em SceneLight); FEITO: sol do 6 aceso; céu do 5 repintado em degradê na faixa V2 (marsh_mountains e _front) |
| 6 | Postes dos atos 4 e 5 lavados pelo brilho | FEITO, visto de perto e na viagem |
| 7 | Estrada do ato 3 laranja demais perto da câmera | FEITO (veio com o item 2) |
| 8 | Pedras da fogueira do ato 1 claras demais | FEITO: luz própria menor + base do chão sem xadrez (LandmarkBase.SOFT, 6 atos) |
| 9 | Vida: fumaça na chaminé, faíscas, vaga-lumes | FEITO nos 6 atos: M.smoke, EMBER_MAX=5, FF_DUSK/FF_K/FF_NEAR/FF_LIFT (scene_v2.apply) |
| 10 | `test_poste_profundidade`: inimigo 6 a 9% na frente do poste | FEITO: era só a borda suave de 1 px; teste mede o miolo e reprova 12/12 com sabotagem |
| 11 | Poste cobrindo a loja ou o descanso na chegada (`cobre`) | FEITO na V2 (continuidade 0/6). Com V2=0 falha 6/6, igual ao commit a68d7018: defeito antigo do jogo atual |
| 12 | `test_world_props` V2 e 8 PNG na troca de ato | FEITO: nuvens da V2 no prewarm (18/0); tocha do ato 3 e poste do ato 5 flutuavam 4 a 6 px, assentados (362/0) |
| 13 | Custo por quadro | FEITO: média do chão calculada em 1/4 da resolução. Medida alternada (3 rodadas, PC ocupado por outro processo): luz nova 27,9 ms, luz antiga 29,5, sem luz 28,4. Falta medir com o PC livre se passa de 16,7 ms |
| 15 | Ato 4 na batalha: cena toda lavada de cinza claro, poste perto translúcido (véu de nevasca/névoa) | FEITO: HAZE_DEPTH em WeatherEngine, névoa densa no horizonte e quase nula perto |
| 16 | Varredura: viagem com poucos quadros e batalha fotografada antes do inimigo chegar | FEITO: 12 quadros de viagem + chega1..4 + batalha |
| 17 | Troca de ato: montanha nova entrava opaca no 1º quadro, estrada trocava seca | FEITO na V2 (WorldRoad.CROSSFADE); no jogo atual o defeito continua |
| 18 | Tronco do descanso em cima da estrada | FEITO na V2 (LandmarkBase.OUTER, sempre do lado de fora); no jogo atual continua |
| 19 | Meu test_castle_arrival e test_castle_glow_depth ligavam a V2 dentro da suíte V2=0 e sujavam os testes seguintes (falso erro em test_sombras_item) | FEITO: agora pulam com aviso quando V2=0 |
| 20 | Sombra da bandeira de batalha não cobre a pegada (atos 3 e 4, test_sombras_item V2=1, 18 a 38%) | FEITO: lenK 0,42, baseK 0,05, alphaK 0,80 (463/0) |
| 21 | test_tufos_base V2=1: ato 4 desvio 18 px | FEITO: o teste confundia dois objetos com a mesma chave; probe leva n (20/0 nos dois modos) |
| 22 | test_castle_light V2=1: ato 5 faixa escura no fim da estrada com p 0 e 0,3 (4 falhas; era 87/0) | sozinho passa 87/0 em 4 rodadas; só falha dentro da suíte, depende do estado deixado por outro teste |
| 23 | test_enemy_entrances V2=1: 10 falhas de âncora (moon_gargoyle, ember_imp, pit_brute, leech_horror) | FEITO: o teste compara quadros com e sem luz; agora mede com SceneLight desligado (963/0) |
| 24 | test_tree_anim V2=1: árvores novas do ato 1 (fields_tree 0 a 5) sem quadros de folha; só balançam pelo vento | ABERTO para o Daniel: precisa de PixelLab |
| 25 | test_light_emit, _spill, _falloff V2=1: medem a poça antiga, que a V2 troca pelo SceneLight | FEITO: emit e spill pulam com aviso na V2; falloff confere que a poça antiga está apagada (58/0) |
| 26 | test_perf_budget V2=1 na suíte: draw calls NEGATIVO (-1595), contador zerado no meio pelo present do mem_guard | sozinho 18/0; o negativo vem do present do mem_guard na suíte, também com V2=0 |
| 27 | Pedido do Daniel (25/12): nenhum poste nasce no percurso final até a porta do castelo | FEITO na V2: ARRIVE.posts = {} (os pares no portão saíram), planGate esconde o que está atrás da crista, travel{gate=true} no chefe. Não recolocar postes ali |
| 14 | Matriz inteira marcada `ok` + suíte completa | FEITO: Matriz toda ok; suíte inteira rodada nos dois modos (12 fatias) antes dos itens 13 e 20 a 25; depois deles, só os testes ligados |

## Diário
- 25/12: portão do chefe visto nos 6 atos (fechado e aberto), 4:3 e 21:9 vistos nos 6. Clarão do castelo do ato 3 ao abrir é da arte aprovada, não mexer.
- 25/12: rodada aberta. Sombra por fonte em `SceneLight` (função `blocked`), resposta do chão à luz igualada entre grama e estrada.
- 25/12: chão normalizado pela média da região (12 amostras no COMP), para clarear a grama escura sem perder textura.
- 25/12: setSky, snowTrack e sombra da bandeira aplicados; capturas C (6 atos) e D (4 e 6). Testes de luz ainda NÃO rodados depois dessas mudanças.
- 25/12: captura G ok para fumaça e brasas. Testes de luz rodados antes da fumaça: todos 0 falhas.
- 25/12: `test_weather` V2 pegou vaga-lume de dia claro; trocado por faixa de entardecer FF_DUSK (148/0 nos dois modos).
- 25/12: `test_road_fork_surface` V2 falhava 10 por causa de ROAD_FAR=0,12 (rodada anterior); agora 0,18 (66/0; 0,15 ainda falha).
- 25/12: varredura_cena.py criada (34 s). Encruzilhada nas 3 horas vista em miniatura nos 6 atos, sem defeito aparente.
- 25/12: luz do marco agora cai com alfa ao cubo (não deixa clarão fantasma quando loja/evento somem na viagem). Varredura de 6 atos vista: viagem ok.
- 25/12: estalo de brilho de 1 quadro (test_fork_flow V2, atos 5 e 6): M.flicker usava relógio de parede; agora usa WorldRoad._time.
- 25/12: estalo de verdade era meu: alfa ao cubo com destaque do cursor (alfa 1,4) dava 2,75x de luz num quadro; cubo só abaixo de 1. fork_flow V2 38/0.
- 25/12: suíte completa rodando em 3 fatias (scratchpad/suite.sh, resumo em suite_resumo.txt). Faltam na Matriz: parado na loja/descanso/evento, mini-chefe, troca de ato.
- 25/12 02:40: suíte ainda na 1ª metade (V2=0). Próximo passo ao terminar: ler suite_resumo.txt, comparar falhas com o HEAD (cópia limpa em scratchpad/head), rodar a varredura `paradas`, remedir o custo da viagem no ato 1 com o PC livre.
- 25/12 03:00: suíte de 3 fatias abandonada: fatia 1 V2=0 morreu no teto de 4000 MB em test_act_intro. Refeita em 12 fatias (scratchpad/suite12.sh, logs s12_<V2>_<fatia>.log).
- 25/12: falhas V2=0 iguais ao commit a68d7018 (não são da cena nova): test_sky_strip 2, test_loja_base 1, test_bestiary_lore 5, test_no_comments_no_prints 2, test_scene_continuity 6. Crash de test_clutter_continuity era meu (GroundClutter.eased sem relógio), corrigido 27/0.
- 25/12: test_music_flow falhou 238 na suíte antiga; sozinho 0 falhas até o corte de 160 s (HEAD e meu). Conferir na suíte nova.
- 25/12 03:10: suite12.sh rodando em segundo plano (V2=1 primeiro, depois V2=0), resumo em scratchpad/s12_resumo.txt. Mudanças de CROSSFADE e OUTER entram nessa rodada. Não editar código do jogo enquanto ela roda. Depois: item 13, relatório final, CronDelete 9d8b1884.
- 25/12 03:10: triagem da suíte V2=1 virou os itens 20 a 26. Otimização da luz pronta em scratchpad/otimiza_luz.py (média do chão em 1/4 da resolução + pular sombra onde a luz é ínfima); aplicar SÓ depois da suíte, comparar print antes/depois e medir.
- 25/12: fechamento. Defeitos antigos do jogo, iguais no commit a68d7018: test_sky_strip, test_loja_base, test_bestiary_lore, test_no_comments_no_prints, test_scene_continuity (V2=0; e o salto de ~10 px do inimigo do ato 6 nos dois modos), test_fork_flow às vezes, test_enemy_stage quando a mão sorteia warrior_kite_guard em 2560x1440.
- 25/12: a suíte regravou 5 PNG de tools/preview_out/audio_fluxo (test_music_flow); não são da cena, não commitar junto.
- 25/12: Daniel aprovou, mandou subir para a main e escolheu a cena ligada para todos.
