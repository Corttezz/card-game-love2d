---
name: lighting_engine
description: LightEngine v1 — plano completo do motor de iluminação do WorldRoad (lightmap ¼ multiply-only, micro-luzes, dados por bioma); doutrina de luz do projeto e armadilhas conhecidas
type: project
---

# LightEngine v1 — motor de iluminação do WorldRoad

**STATUS: IMPLEMENTADO (Jul/2026)** — F0 (fundação) + F1 (ambiente por bioma) +
F2 (fontes pontuais: lanterna/braseiro procedurais, janelas do castelo com
ÂNCORAS REAIS extraídas por análise de pixel dos PNGs + cor por bioma, flicker
noise) + F3 parcial (vagalumes como micro-luzes, gate por LUMINÂNCIA do
ambiente, cap 14 no escuro) + **F6.1 ENTARDECER POR ANDAR** + **OCLUSÃO POR
SILHUETA**.

## Luz com profundidade (23/Dez/2026, protótipo CENA_V2, `engine/SceneLight.lua`)
Pedido do dono, com uma imagem de referência (`tools/preview_out/fork_ideias/referencia_luz.png`): cada fonte
ilumina o que está em volta, de perto e de longe, com a própria cor.
- Limite do LightEngine: ele só multiplica (teto = a cor da arte) e não sabe distância em profundidade.
- O SceneLight copia a cena antes do multiply e monta um mapa de 1/2 resolução com o PÉ de cada sprite
  (`ShadowEngine.mask` já é chamado por todo sprite, na ordem do painter). A luz é calculada pela distância real:
  lado, altura e pé. Soma por `screen`, depois do composite.
- Sprite acende pelo lado da fonte e na borda voltada para ela; relevo da folha sai da luminância da arte.
  `own` reduz a luz da fonte sobre o próprio sprite; `core` acende só o pixel que já é claro na arte e tem a cor dela.
- Fontes em `src/data/light_points.lua`: {x, y (fração da arte), raio (larguras), força, cor, halo, own}.
  Postes, castelo e fator por bioma no fim do arquivo. `CENA_LUZ=0` desliga para comparar.
- Com ele ligado, a poça emissiva antiga (`LuminaireEngine.EMIT.on`) fica desligada.
- Custo medido em 1080p: cerca de 1 ms (CPU + GPU).
- Trava: `test_scene_light`.

### REGRA DO DONO: auditar toda emissão antes de dar ok
Mexeu em luz, rode `python tools/auditoria_luz.py` e OLHE `tools/preview_out/fork_ideias/auditoria_luz.png`:
toda fonte (poste perto, médio, longe, descanso, loja, evento, elite, castelo) × os 6 atos, com a referência na
primeira linha. Senso crítico: se algo pode melhorar, refaça e audite tudo de novo. Só dar ok quando estiver bom
em todas as distâncias e em todos os atos.

## Luz suave (Out/2026, queixa do dono: "no fim da luz fica quadriculado")
O fim de toda poça (poste, tocha, braseiro, fogueira, porta, janela) saía em
blocos de 4 px: a luz era POSTERIZADA (8 degraus + Bayer 4x4) no lightmap de 1/4
com amostragem nearest, e a poça emissiva (`light_emit.glsl`) tinha 3 degraus
com Bayer em célula de 4 px. Agora:
- `light_dither.glsl`: queda (1-d²)² LISA, sem degrau nem Bayer; poça de chão
  (sy < 0,9) tem contorno orgânico (`LightEngine.POOL_WOBBLE` 0,14, onda angular
  por `seed`; só encolhe, nunca passa do quad). `levels/dither/ditherAmt` dos
  submits ficaram sem efeito.
- Duas passadas de lightmap: `canvas` (duro, nearest) = ambiente + silhuetas
  chapadas dos oclusores; `softCanvas` (rgba16f, linear) = TODAS as luzes, com
  os oclusores atingidos (`hitL`) apagando em preto o que vinha de trás. Soma
  linear = o mesmo painter de antes. `light_cover.glsl` soma o suave com
  filtro bilinear (pixel inteiro de tela, sem bloco) e o zera onde o texel
  mais próximo está apagado (borda de oclusor/faixa do horizonte não vaza —
  sem isso o castelo longe acendia o chão 1 a 4/255, `test_castle_light`).
- Luz suave posicionada sem `floor` (não anda aos pulos de 4 px na viagem);
  o lightmap do corpo do monstro (`coverCanvas`) segue nearest e com floor.
- Micro-luz: sprite 32x32 liso `min(1, 1,6·(1-d²)^1,3)` (energia ≈ o antigo
  núcleo + anel 45%), filtro linear.
- `light_emit.glsl`: mesma queda lisa e contorno orgânico; `EMIT.levels=255,
  cell=1` viram só ruído anti-banding de ±0,5/255 por pixel.
Trava: `test_light_falloff` (1080p: nenhum degrau acima de 2·rampa local +
2,5/255 nem subida ao longo de 4 raios de 4 poças e da poça emissiva; o código
antigo dá 13/255). Capturas: `lovec . test_one screenshot_luz_suave
<rótulo>[:WxH[:atos]]` → `tools/preview_out/luz_suave/<rótulo>/<res>/`
(quadro de batalha, `_so_luz` = só a contribuição da luz ×6, recortes 2x/4x da
borda da poça). Custo medido: +1 troca de canvas e +5 a +25 draws por quadro.

## Luz derrama na grama (25/Out/2026, dono: "as luzes não conseguem iluminar alguns matos, algumas gramas")
Causa medida (`lovec . test_one screenshot_luz_grama <rótulo>:1,2,4,6`, 1080p, tod 0,9): a poça EMISSIVA
aditiva (`LuminaireEngine.drawPool`, `LandmarkBase` drawPool) é desenhada no slot do poste e a grama/mato da
FRENTE, desenhados depois pelo painter, a cobriam inteira; sobrava só o multiply do lightmap, que satura na cor
da própria arte (grama verde-escura continua verde-escura). Ato 1 antes: grama no centro da poça luma 15→31,
chão 38→59. Correção: `engine/LightSpill.lua`. O `drawPool` registra a mesma elipse (centro, raio, sy, upK,
cor×intensidade, em pixel de tela por `transformPoint`) e o shader de pixel da grama (`GrassField.SHADER_PIXEL`)
e o shader de sprite do mato (`GroundClutter.draw`, `PropCut.spill` = tuft/flowers) somam a mesma queda lisa de
`light_emit.glsl`, ponta da lâmina 1,30 / raiz 0,85 (`LightSpill.TIP`). Profundidade sai de graça: só vê a poça
quem é desenhado DEPOIS dela (a grama de trás já recebe a poça por cima). Vento segue no vertex shader, replay
da grama intacto (só uniformes, `LightSpill.apply` por versão), zero custo por lâmina na CPU, teto 8 poças.
Depois: ato 1 grama no centro 15→45 (razão 3,0), ato 2 23→70, ato 4 56→94, ato 6 22→56; chão igual.
Fontes só de lightmap (janelas/portão do castelo, vagalumes, brilho de loja) não mudaram: iluminam grama e chão
pelo mesmo multiply. Trava: `test_light_spill`. Provas: `tools/preview_out/luz_grama/` (antes/depois/viagem).

## F6.1 — entardecer progressivo por andar
`lightDay`/`lightNight` por bioma em biomes.lua; `WorldRoad.setTimeOfDay(t,
instant)` (0=dia..1=anoitecer, ease 0.30/s durante a viagem — amanhecer suave
ao entrar num ato novo); GameplayScene seta por `floorInAct` com curva
`0.62 + 0.38·((floor-1)/7)^1.35` — **PISO 0.62** (Jul/07: primeiro 0.5 —
"o jogo base está sem a iluminação do demo", tod=0 dava luz ~branca; depois
"pode começar um pouco mais escuro" → 0.62; fecha em tod=1 no boss).
Default tod=1 (tools mostram o mood cheio). Prefixos do screenshot tool:
`day_`/`mid_`; demo tecla T cicla 0→0.5→1. fields no andar do boss = o look
da REFERÊNCIA.
`lightAmbient` virou fallback (saiu de ENV_FIELDS — currentLightAmbient()
faz lerp dia/noite + blend de bioma).

## Oclusão por silhueta (pedido: luz atrás de corpo não vaza por cima)
`LightEngine.submitOccluder{z, bx, by, w, h, img/fn...}`: o composite vira um
PAINTER no lightmap — entradas (luzes + oclusores) ordenadas por z DESC; a
silhueta do oclusor é desenhada na cor AMBIENTE (alpha do sprite recorta
pixel-perfeito), apagando luz vinda de trás; luzes mais próximas (z menor)
desenham depois e ainda iluminam o corpo. Culling: oclusor só entra se alguma
luz mais funda toca seu retângulo (custo ~zero no bench). Oclusores ativos:
árvores/arbustos (drawProps), inimigo em batalha (EnemyRenderer.draw — fn com
anim; CUIDADO: SpriteAnimation:draw IGNORA setColor sem tint, repassar via
getColor), encounter descendo a estrada. Janelas do castelo têm z=999 (tudo
oclui); poças/núcleos z=rel do prop; vagalumes/brasas z=-1 (nunca ocluídos).
**Franja de luz no monstro (22/Out/2026, dono: "bordas tipo de iluminação... nenhum mob", "um rastro").**
O lightmap é 1/4 da tela: o oclusor rasteriza só no CENTRO de cada texel, então a
borda do sprite (até 3 px) caía em texel não coberto e recebia a luz de trás
(laranja em céu de pôr do sol, castelo, lanterna), em degraus de 4 px que seguem o
corpo como rastro. Correção: `cover = true` no oclusor. O composite renderiza DOIS
lightmaps de 1/4 (cena sem os oclusores `cover`; e com eles, silhueta desenhada 9x
com deslocamento de 1,5 px) e uma MÁSCARA em resolução cheia da silhueta; o shader
`shaders/light_cover.glsl` escolhe pixel a pixel (corpo = lightmap com oclusor, resto
= lightmap da cena). Só dilatar NÃO serve: o `flatColor` do inimigo é mais claro que
o ambiente e a dilatação pintou um contorno claro no chão em volta (2ª queixa do
dono no mesmo dia). Usado no inimigo de
batalha (`EnemyRenderer`) e no encontro da estrada/entrada (`WorldRoad`); o
encontro e a batalha também submetem o oclusor com alpha >= 0,5 (antes só com
alpha 1, então todo fade acendia o corpo inteiro). Trava: `test_enemy_light_fringe`.
Arquivos: `engine/LightEngine.lua`, `shaders/light_dither.glsl`, `Config.Lighting`
(src/core/Config.lua), `lightAmbient`/`lightWindowColor` em src/data/biomes.lua,
integração em WorldRoad.lua (beginFrame no draw; submits em drawCastleOf/drawProps/
critters/embers; API drawLightComposite/drawForkOverlay/drawOverlays) +
GameplayScene (composite após inimigo, antes do HUD) + SettingsMenu (toggle
"Iluminacao", persistido como `lighting`). Tools: demo_worldroad (teclas L/O/P),
screenshot_worldroad (prefixo `nolight_` para A/B).
Validado: A/B ON≤OFF por pixel (delta máx 32 = só ambiente), scissor protege HUD,
zoom 3× sem franja/xadrez em silhueta, bench +0.70ms/frame, blend6/fork/travel ok.
Calibração fina: teclas O/P no demo alteram LightEngine.debugAmbientScale ao vivo.

**Plano completo:** [`docs/plan/lighting-engine-v1.md`](../docs/plan/lighting-engine-v1.md)
(pesquisa 9 frentes + revisão adversarial incorporada, Jul/2026). Prova de conceito:
`docs/plan/lighting-engine-v1-mockup.png` (simulação offline do pipeline sobre captura
real do `screenshot_worldroad enemy1_cursed_scarecrow`).

## Emissivos por monstro (v1.2 — Jul/2026)
Todos os 21 inimigos revisados pixel-a-pixel: micro-luzes nos emissivos que
a ARTE pintou (olhos do espantalho, orbe do tower_lich, runas do rune_golem,
fornalha do abyss_tyrant, olho vermelho único do abyss_wraith...). Dados em
`src/data/enemy_emissives.lua`; pipeline padrão pra monstro novo em
memory/enemy_pipeline.md (extrator + revisão da folha anotada). Runtime:
EnemyRenderer (pulso lento, apaga na morte, mesma z da silhueta — tie-break
do engine desenha luz depois do oclusor no mesmo plano) + billboard da
viagem (drawEncounterFront).
**REGRA DO USUÁRIO (Jul/2026): TODO monstro tem OLHOS emitindo luz na cor
dos olhos**. Revisão 1-por-1 NO ESCURO (prefixo `dark_` do screenshot tool,
ambiente a 55%) achou e corrigiu: (a) pulso POR ÂNCORA deixava um olho a 72%
e outro a 100% no mesmo frame — "só um olho aceso"; agora fase POR MONSTRO
(olhos pulsam juntos, offset 0.3 rad entre âncoras); (b) raio grande sobre
caveira branca TINGE o osso (wraith rosa) — olho pequeno = raio ≤0.03;
(c) órbita única (grave_slime ciclope) ganha UMA luz central, não duas;
(d) cor do olho deve CONTRASTAR com o rosto e o bioma (mire_hag: violeta em
rosto lilás lavava → verde-bruxa; bog_ghoul verde precisou 0.55 no marsh);
(e) monstro grande com 1 luz só = "poucas partes" (glacier_knight ganhou
glint na lâmina, medido: cluster 220px em 0.448/0.818) — inclusive órbitas escuras de caveira/visor (cor coerente com
o monstro: reaper=brasa, monarch=ciano, rune_golem=violeta...). A exceção
de contenção do harvest_reaper foi REVOGADA por esse pedido. Posições de
olho são MEDIDAS por pixel (scan numérico), não lidas de zoom com grade —
células com padding enganam a leitura visual (frost_wight: zoom dizia
x=0.23, medição deu 0.46).

## Calibração por feedback do usuário (Jul/2026)
- **Vagalumes**: "só no meio da estrada, luz grande demais" → spawn nas FAIXAS
  DE VEGETAÇÃO laterais (xr 0.03-0.33 ∪ 0.67-0.97; só 12% livres), faixa de
  profundidade 0.42-0.90, FIREFLY radius 9→6 / intensity 0.7→0.45, halo e
  micro-luz escalam com a profundidade (`depth = 0.45 + 0.55*yr`).
- Vagalume acende por LUMINÂNCIA do ambiente (< 0.75), não por bioma — fields
  ao anoitecer (F6.1) ganha vagalumes como na referência.
- **BUG corrigido**: culling de oclusores testava contra `entries` (que já
  continha oclusores aceitos, sem `.r`) → crash aritmético. Testar interseção
  SÓ contra a lista de luzes.
- Captura estática esquenta só ~1s — vagalumes acumulam até o cap em ~30s de
  jogo; validação de densidade é no demo interativo, não no screenshot.

## Armadilhas descobertas NA implementação (além do plano)
- Poça de chão de lanterna DISTANTE ditherizava a copa das árvores vizinhas
  (F-1 na prática) → `Config.Lighting.POOL_MIN_T = 0.42`: poça só quando o prop
  está no terço de baixo da perspectiva; de longe fica só o núcleo (micro-luz).
- Cor da luz de janela segue a JANELA PINTADA do castelo do bioma
  (`lightWindowColor`: marsh verde, abyss brasa, frost azul) — laranja fixo
  denunciava no castelo verde do marsh.
- Capturas de modos diferentes do screenshot tool NÃO são comparáveis por diff
  (estado do RNG diverge → nuvens em posições diferentes); A/B sempre
  like-for-like: `full1` vs `nolight_full1`.

## Arquitetura em uma linha
Canvas de luz ¼ res nearest (rgba8) limpo com `lightAmbient` do bioma (alpha=1!)
com as silhuetas dos oclusores + canvas SUAVE ¼ res (rgba16f, bilinear) com as
luzes `add` de queda lisa (desde Out/2026, ver "Luz suave"; antes eram degraus +
Bayer 4×4, que viravam blocos de 4 px), micro-luzes (cap 64) para vagalumes/chamas/janelas,
composto com `multiply, premultiplied` + scissor sobre a cena ANTES da UI.
Multiply-only ⇒ nunca clareia acima da arte (a lição-mãe do projeto).

## Doutrina de luz do projeto (não repetir erros)
- "Luz em pixel art se DESENHA na paleta, não se sobrepõe com alpha" (WorldRoad ~1157).
  Removidos no v7: god rays, rim light, glow de janela, sombra de nuvem (ciclo 26 —
  razão CONCEITUAL), faixa de crista. Sombra de nuvem/god rays só voltam GATED (F5).
- Zero stencil (NVIDIA). Scissor ok. light_world/lighter usam stencil ⇒ banidas.
- Emissivo = pintado na arte (glow assado no PNG) + micro-luz por cima. `boost()`
  (dividir pela ambient) foi REJEITADO na revisão: não restaura canal saturado e
  clareia acima da arte perto de luz pontual.
- Luz screen-space vaza sobre occluders ⇒ raio ∝ persp(t), janelas = luzes pequenas
  POR JANELA (radiusK 0.18, int ≤ 0.6), poça só com emissor visível no frame.
- Fork marks/pills = UI in-world ⇒ desenhar APÓS o composite (drawForkOverlay).
- Interiores não chamam WorldRoad.draw ⇒ composite tem guard (no-op sem beginFrame).

## Fases
F0 fundação fail-safe (toggle `lighting`, diff<1% ON neutro) → F1 ambiente por bioma
(`lightAmbient` em ENV_FIELDS = crossfade grátis) → F2 fontes pontuais (assets
lantern/brazier PixelLab + janelas do castelo) → F3 vida emissiva (vagalumes micro)
→ F4 bruma por fatia de profundidade → F5 gated (LUT, variação tonal, god rays)
→ F6 decisões abertas (entardecer progressivo por andar; interiores; bloom Kawase).

## API LÖVE — pegadinhas verificadas
`multiply` exige `premultiplied` (erro senão); multiply multiplica alpha do destino
(clear do lightmap com alpha=1); GLSL do LÖVE sem array initializer (Bayer = if-chain);
`rectangle` não tem UV útil (desenhar Image branca 2×2 escalada com o shader);
`screen_coords` do effect() = pixel do render target ativo; transformPoint converte
coords dentro do room-sway.

## ⛔ ADITIVO NO LIGHTMAP: NÃO TENTE DE NOVO (P6', Set/2026)

**Se você chegou aqui pensando "o motor só escurece, bastava um termo
aditivo pra luz aparecer" — essa ideia já foi tentada, removida, e rejeitada
outra vez em revisão. Leia antes de implementar.**

Tentado no v6, em 4 commits, todos ADITIVO SOBRE A ARTE:
- `a246f1e` v6.3 — rim light no castelo (cópia do sprite deslocada 2px na
  direção do sol, cor do celestial, alpha 0.28)
- `06815f9` v6.4 — `CASTLE_GLOW_K`: glow de corpo (1.25×iw) + de portão
  (0.55×iw), pulsante
- `95b35e7` v6.5 — banda de luz aditiva na crista (0.06)
- `c194d9a` v6.6 — god rays aditivos (0.03-0.06 oscilando)

Todos REMOVIDOS no v7. Lápide no código, `src/ui/WorldRoad.lua:2100-2102`:
"glow radial translúcido em cena pixel art lia como 'mancha transparente de
cor estranha', feedback direto. **Luz em pixel art se DESENHA na paleta, não
se sobrepõe com alpha.**"

**Por que falha (é específico de pixel art):** gradiente translúcido sobre
paleta limitada produz cores que NÃO EXISTEM na paleta. O olho lê como
sujeira no sprite, não como luz. Não é serrilhado de borda — é contaminação
de cor no corpo do sprite.

**A fronteira exata** (`docs/plan/lighting-engine-v1.md` §3 regra 5): o
banido é *gradiente colado em silhueta de sprite*, liso OU posterizado.
Véu grande de baixa frequência (véu atmosférico, vinheta) é ACEITO; poça de
chão aditiva é ACEITA ("dither só em poça de chão", padrão Stardew).

**Rejeitado uma segunda vez** em revisão adversarial (§11, achado F-3
grave): "boost() não preserva emissivo saturado e pode clarear acima da
arte → rejeitado → micro-luzes".

**O caminho designado pra halo de verdade** (chama contra céu escuro) tem
nome e não é o lightmap: **bloom Kawase seletivo sobre canvas emissivo,
F6.3**. Tabela de riscos: "halo real além da silhueta = F6.3 (bloom), NÃO
lightmap".

### Exceção implementada: poça de CHÃO emissiva (18/Out/2026, rodada 4)
A fronteira acima permite poça de chão aditiva, e o dono pediu fogo e lanternas que EMITEM no entardecer
(tod 0,85: a poça multiplicativa sumia no chão escuro). `LuminaireEngine.drawPool` desenha, no slot de
profundidade da luminária e ANTES do sprite dela, uma elipse aditiva (`shaders/light_emit.glsl`): 3 degraus +
Bayer em célula de 4 px, cor da chama, × `dayK` (zero de dia), metade de trás 2,2× mais curta para não subir em
objeto do fundo. Props da frente, grama e o próprio poste cobrem; o lightmap multiplica depois. NÃO é aditivo em
silhueta: borda quente de vizinho continua só pelo multiply. Calibração em `LuminaireEngine.EMIT`; trava
`test_light_emit`; provas em `tools/preview_out/rodada4/item3/`.

### O sintoma que faz a ideia parecer boa — e a causa real
"Braseiro aceso e o chão não muda" (medido em `enemy4_winter_monarch`: dois
fogos, chão intacto). A causa NÃO é falta de aditivo: é o AMBIENTE claro
demais. O motor é multiply-only com teto 1.0 — a luz só devolve a arte na
medida em que o ambiente escureceu. Luma do ambiente no gameplay real
(tod 0.62 no andar 1 → 1.0 no boss; curva em `GameplayScene.lua:657`):

| bioma | andar 1 | boss |
|---|---|---|
| fields | 0.674 | 0.491 |
| highlands | 0.755 | 0.698 |
| abyss | 0.651 | 0.593 |
| marsh | 0.732 | 0.674 |
| dusk | 0.555 | 0.499 |
| **frost (antes)** | **0.887** | **0.826** |

O frost era o único fora da curva, e o único onde o gate `ambientLuma() <
0.75` (glow de luminária, `WorldRoad.lua:1822/4161`) NUNCA disparava. A 83%
não sobra margem. **Corrigido com DADO, não com motor**: `lightDay`
0.97/0.99/1.00 → 0.86/0.90/0.98 e `lightNight` 0.76/0.83/0.98 →
0.61/0.66/0.78 (`src/data/biomes.lua`), mantendo o viés frio B>G>R.
Resultado medido: contraste da poça do braseiro **+14.2 → +42.2** (3×) e,
de brinde, o degrau de luminância do horizonte **105 → 66** (−38%).

**NOTA IMPORTANTE:** `lightDay` NUNCA é aplicado puro no gameplay — a curva
tem piso 0.62. Queixa de "de dia o motor é inerte" vinda do
`screenshot_worldroad day_` é artefato da FERRAMENTA (ela força tod=0), não
do jogo. Não reequilibre um bioma com base nela.

### Como medir se a poça aparece
`love . measure_lightpool [bioma]` — renderiza o MESMO frame com e sem luz
(`LightEngine.debugNoLights`) e tira a diferença por pixel. Arte assada no
PNG das montanhas é idêntica nos dois e **subtrai a zero**, então a métrica
não é contaminável por nuvem/sol baked (foi exatamente esse tipo de
contaminação que invalidou uma medição de nuvens antes).
⚠️ A diff **não serve** como detector de franja: o toggle esvazia a lista de
luzes, o teste `hit` de oclusor (`LightEngine.lua:272`) muda, e as árvores
acendem na diff sem haver defeito. Controle que fecha: bioma não alterado
(highlands) dá o mesmo padrão. Pra franja, compare o frame de produção
antes/depois com zoom 3× e em movimento.

## Oclusores de pool (Out/2026, perf)
O WorldRoad passa ao `submitOccluder` tabelas de um POOL por frame (era 1
tabela nova por árvore por frame). Contrato: o motor só lê o oclusor até o
`composite` do MESMO frame — nunca guarde a referência entre frames
(o slot é reescrito no frame seguinte). Mesma regra vale pro `ShadowEngine`.

**Franja colorida do CRT no monstro (22/Out/2026, mesma queixa, segunda causa).** O `crt.glsl` deslocava o
vermelho e o azul 0,9 px na tela INTEIRA (`caB`), o que desenhava contorno ciano/vermelho em toda silhueta
escura sobre fundo claro (asas no céu do pôr do sol). Saiu: sobra só a convergência radial, ~zero no centro,
onde ficam os monstros, e crescendo para a borda do tubo. Trava em `test_crt_levels` (centro sem franja).

- Out/2026: oclusor de HORIZONTE (WorldRoad._horizonLight, z=998) = a esfera esconde o que está além da crista no lightmap; luz que deve cair no chão do lado de cá precisa de z < 998 (poça do portão usa REL_CREST-0.05). Micro de intensidade 0 força o composite de dia para a curvatura valer sempre.

## Inimigo na frente do castelo e chegada ao portão (24/Dez/2026, protótipo CENA_V2)

- Quem emerge atrás da crista entra no mapa de profundidade por `WorldRoad.markBehind` (inimigo, postes, árvores, entulho) com alpha 0,5; o shader de profundidade corta essa parte dentro do domo. A luz do castelo é `back`: nunca ilumina a frente de quem está entre ele e a câmera. O brilho antigo do lightmap é tapado por `WorldRoad.hideFromCastle` (z entre `HORIZON_Z` e `CASTLE_LIGHT_Z`). Trava: `test_castle_glow_depth`.
- O castelo distante não acende o chão: `floorK = castleSpillK(progress)`. Trava: `test_castle_light`.
- Chegada: `WorldRoad.ARRIVE` (dados em `scene_v2.lua`, nil no jogo normal) abre o fim da estrada até a largura do portão e aplaina o domo de `from` a `to` do trecho. `domeGeom` e `roadK` são a fonte única; ninguém lê `ROAD_FAR` direto. Trava: `test_castle_arrival`.
- Portão do chefe: ao escolher a bandeira do chefe, `WorldRoad.planStop(..., gate=true)` chama `planGate`, que põe dois pares simétricos de postes (`ARRIVE.posts`, rel 9,2 e 19) e tira os avulsos ainda fora da vista. Trava: `test_castle_arrival`. Captura pelo fluxo real, com sementes: `PORTA_ACTS=1-2 lovec . test_one shot_porta_castelo`.
- Quadros da porta em `world_v2/anim/{abyss,marsh,dusk}_castle_door` saem de `python tools/portas_castelo.py` (fonte intacta em `tools/preview_out/portas_origem`): abyss tinha o vão transparente, marsh um bloco e uma folha soltos, dusk fitas amarelas.

## Cena V2: acabamento de 25/12/2026 (padrão do jogo; `CENA_V2=0` volta ao cenário antigo)
- **Sombra por fonte** (`engine/SceneLight.lua`, `blocked`): do pixel de chão marcha até a luz pelo mapa de profundidade; quem tem o pé perto da própria fonte não conta. Luz `back` não faz sombra.
- **Resposta do chão**: no COMP o chão é normalizado pela média da região (12 amostras), senão grama escura some e estrada clara estoura.
- **Céu** (`SceneLight.setSky`, dados em `light_points.sky`): brilho em volta do sol ou horizonte; `disc`/`core` acendem o disco pintado (atos 3 e 6).
- **Tremulação** (`M.flicker`) usa `WorldRoad._time`, nunca `love.timer.getTime`: com relógio de parede um engasgo vira salto de brilho.
- **Luz do marco** cai com alfa ao cubo só abaixo de 1. O destaque do cursor passa alfa 1,4: elevar ao cubo dava 2,75x num quadro.
- **Névoa de intenção** (`WeatherEngine.HAZE_DEPTH`): densa no horizonte, quase nula perto da câmera, sem retângulo chapado.
- **Vaga-lumes**: `FF_DUSK = { luma onde começa, luma onde completa, fração }`; dia claro tem que dar zero (`test_weather`).
- **Outros ganchos**: `WorldRoad.EDGE_INK` (traço da borda, 0 na neve), `RoadTiles.SNOW2`, `LandmarkBase.SOFT` (borda em xadrez vira alfa suave), `LuminaireEngine.EMBER_MAX`, `WorldRoad.smokeV2`.
- `ROAD_FAR` abaixo de 0,18 estica a textura dos ramos além do limite de `test_road_fork_surface`.
- Conferência: `python tools/varredura_cena.py` e `python tools/varredura_cena.py paradas`.
