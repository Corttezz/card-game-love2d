# Revisão 2: trailer-gameplay (corte de 07/11, 23:11)

> **Correção (10/11/2026): áudio licenciado (Daniel, 10/11/2026).** As marcas deste arquivo como "não publicável até trocar ou licenciar os SFX", "ElevenLabs free, sem uso comercial" ou "regerar/regenerar antes de vender" são históricas e não valem mais; não regerar nem trocar áudio por causa de licença.

> **NÃO PUBLICÁVEL ATÉ TROCAR OU LICENCIAR OS SFX.** Das 285 entradas do `mix_sources.json`, 254 são SFX do jogo gerados no ElevenLabs free e 30 têm origem não documentada.

**Veredito: NÃO APROVADO.** Dois critérios ficaram em 8: C1 (quadro 0) e C11 (continuidade). Os outros 19 estão em 9 ou mais. O corte melhorou muito. As três correções que faltam são só de montagem: não precisa de tomada nova.

_Revisora independente, 07/11/2026. Arquivos revisados: `grimoire_gameplay_1080p.mp4`, `_720p.mp4` e `_mobile.mp4` (23:11 a 23:14), `tg_edl.py` e `tg_build.py` (23:05), `resposta-1.md` e `roteiro.md` (23:15), além dos stems e do `mix_sources.json` (23:00). O método é o mesmo da rodada 1:_
- _folhas a cada 0,5 s no filme inteiro;_
- _quadro a quadro em todos os cortes, no gancho, no pico e nos trechos suspeitos;_
- _quadros em resolução cheia no 1080p e no mobile;_
- _luma e diferença em todos os 4181 quadros;_
- _ebur128 nos três arquivos;_
- _RMS por clipe, por 100 ms e em cada corte;_
- _ataques da música e o `boss-abyss_tyrant_beats.json`._

_**Não ouvi o áudio.** Tudo o que digo sobre som vem de medida._

_Nota de transparência: ao importar o `tg_edl.py` para ler a linha do tempo, criei sem querer um `corte/__pycache__/` com um `.pyc`. Apaguei logo em seguida. Nenhum arquivo do editor foi alterado._

## O que foi medido

- **Duração:** 69,68 s, 60 fps, 4181 quadros, igual nos três arquivos.
- **Gameplay real:** 62,88 de 69,68 s, ou **90,2%**. O pico (56,36 s) cai em **80,9%** do filme.
- **Mapa de clipes** (do `tg_edl.py`):

| Clipe | Tempo no filme |
|---|---|
| h_rei | 0–3,67 |
| classes | 3,67–7,22 |
| estrada | 7,22–10,59 |
| turno | 10,59–21,74 |
| vitoria | 21,74–24,48 |
| espolio | 24,48–28,08 |
| deck3 | 28,08–29,75 |
| encruzilhada | 29,75–33,24 |
| combo | 33,24–38,09 |
| deck10 | 38,09–40,69 |
| mago_a3 | 40,69–43,26 |
| ladino_a5 | 43,26–45,76 |
| tirano_nome | 45,76–47,34 |
| tirano | 47,34–50,34 |
| monarca_nome | 50,34–51,94 |
| monarca | 51,94–54,44 |
| letal | 54,44–62,88 |
| logo | 62,88–69,68 |

- **Preto** (luma abaixo de 5% no vidro): só os 24 quadros do fade final (69,28 a 69,68). Não há quadro congelado fora do logo.
- **Loudness:**

| Arquivo | Integrado | LRA | True peak |
|---|---|---|---|
| 1080p | −14,2 LUFS | 7,4 LU | −1,0 dBTP |
| 720p | −14,2 LUFS | 7,4 LU | **−0,9 dBTP** |
| mobile | −14,5 LUFS | 6,7 LU | −1,4 dBTP ✓ |

- **Buracos de som:** nenhuma janela de 100 ms abaixo de −40 dBFS. Abaixo de −30 só há 27,4 (−32,3) e o fade final.
- **Pico no som:** o segundo depois do golpe fica **+9,5 dB** acima do segundo anterior (−6,4 contra −15,9 dBFS RMS). O ataque da música cai em 56,34, a 0,02 s do golpe.
- **Sincronia:** 13 de 17 cortes caem exatamente (±0,01 s) num ataque de potência ≥ 0,75 do mapa de batidas. Só 45,76, 50,34, 51,94 (os cartões de nome) e 54,44 ficam fora.
- **Saltos de nível nos cortes:** +7,9 dB em 10,59 e +7,8 dB em 38,09. Os dois são ataques da faixa e são intencionais. Nos outros cortes o salto fica em ±3,5 dB ou menos.
- **Mobile:** 21,2 MB, H.264 High@4.0, yuv420p, 1280x720 a 60 fps, AAC 128k, faststart.
- **Contagens:** 145, 6 e 42 batem com o código, como na rodada 1. O Tirano (`chains`) e o Monarca (`frost`) têm `mechanic` em `enemies.lua`. O Rei-Carniça continua sem `mechanic` (ver Decisão para o Daniel).

## Os 16 itens da revisão 1, conferidos no filme

| # | Situação | O que vi |
|---|---|---|
| 1 Flash em 40,02 | ✅ | Não há mais quadro estranho entre o deck e o mago. O corte seco de 40,69 cai no ataque. |
| 2 Combo do ato 2 | ✅ | O inimigo é novo (Ram Cultist, sem RESISTS). "COMBO! Volley +6" aparece inteiro (37,0 a 37,9), com a vida de 108 para 59 e "50/50". O banner se lê no mobile e o corte vem depois que ele sai. |
| 3 Virada / jump cut do Rei | ⚠️ parcial | O jump cut do Rei acabou. Mas a virada no Monarca virou uma elipse de 0,35 s no mesmo enquadramento: o chefe vai de 690/690 para 33/690 e o herói de 55 para 9 (54,09 a 54,44). Ver item 3 abaixo. |
| 4 Hover longo | ✅ | O turno tem 11,15 s num plano só. Strike, Defend, Play (14,5), cartas no inimigo, 16 → 8 e bloqueio 7, End Turn (17,5), ENEMY TURN (18,0), "Lunge" absorvido (18,5), YOUR TURN (21,5). O hover caiu de 5,5 para cerca de 3,9 s. |
| 5 Jump cut em 22,40 | ✅ | O corte de 21,74 sai do YOUR TURN para as cartas já em voo. É corte na ação e lê bem. |
| 6 Clímax no ato 1 | ✅ | Os chefes sobem (Tirano no ato 3, Monarca no ato 4) e o golpe letal é no Monarca, "ACT 4 floor 8/8". |
| 7 Correntes legíveis | ⚠️ quase | O contador de correntes passa de 3 para 2 e "Chain snapped! +1 damage" se lê no 1080p e no mobile (49,6). "Half strike" fica atrás da carta Colossus Blow. A tomada não tem janela sem a carta, então aceito. |
| 8 Criaturas cobertas | ✅ | O cão de fogo (41,5) e o lich do ato 5 (44,0) aparecem livres sob o texto. A mão só entra no fim. |
| 9 Abertura | ✅ com ressalva | Agora não se repete nenhuma luta, e a música e o SFX têm energia desde o quadro 0 (−8, −7 e −9 dBFS nos três primeiros segundos). Mas o quadro 0 é borrão de movimento escuro (item 1 abaixo). |
| 10 FROST. sobre YOUR TURN | ✅ | O FROST. entra (52,09) sem o banner, sobre a mão com 2 cartas de gelo. "BREAKS THE RULES." fica a cerca de 20 px do painel de coringas (47,6), apertado mas sem tocar. |
| 11 True peak do mobile | ✅ | −1,4 dBTP. Mas o 720p ficou em −0,9 (item 4 abaixo). |
| 12 COMBO! sobre o troféu | ✅ | O troféu "Winter Aegis" fica limpo (60,0 a 62,88), sem banner. |
| 13 Escolha do caminho | ✅ | Tooltip "Standard fight. Reward: 1 card + gold." sobre Battle (32,0). Depois os rótulos somem e a câmera avança pelo caminho do meio (32,3 a 33,0). Não há cursor, mas lê. |
| 14 Áudio sem origem | ⚠️ | Continua sem origem documentada. A seção Entrega do brief está vazia nas duas cópias (`card-game-love2d` e `card-game-trailer-gameplay`), embora a resposta diga que os arquivos "vão listados na Entrega". |
| 15 WISHLIST ON STEAM | encaminhado | Decisão do Daniel. Não seguro o corte por isso. |
| 16 Roteiro | ✅ quase | Atualizado. Restam duas frases soltas: a tabela diz que "EVERY BOSS" é sobre o Monarca, mas no filme está sobre o Tirano; e diz "corrente nas cartas", mas as correntes ficam no chefe. |

## Notas por critério

| Critério | Nota | Por quê (com tempo no filme) |
|---|---|---|
| C1 Gameplay até 2 s / quadro 0 | **8** | Há gameplay real desde o quadro 0 e o pouso do Rei com a onda (1,33) é forte. Mas o quadro 0, que vira miniatura em muitos players, é um borrão de rastro roxo, escuro (luma 37/255) e com o Rei pequeno no canto. Em 0,27 s o Rei já está grande e nítido. |
| C2 Sem preto | 9 | Só o fade final fica abaixo de 5%. O trecho escuro de 27,4 a 27,6 (luma 31) entra em C11. |
| C3 Sincronia | 9 | 13 de 17 cortes caem no ataque (±0,01 s) e o golpe fica a 0,02 s do ataque da faixa. |
| C4 Legibilidade | 9 | Turno, espólio com tooltip, combo, LETHAL "33/33" e as cartas de gelo leem no mobile. Perdem um pouco: "Half strike" atrás da carta (49,6) e o "−36" sobre o nome da carta no golpe (56,3). |
| C5 Ritmo | 9 | O hover foi enxugado e os planos curtos agora mostram ação. Observação, sem segurar a nota: a estrada (7,5 a 10,0) são 2,5 s com o Espantalho parado. |
| C6 Pico | 9 | 80,9%, +9,5 dB, LETHAL legível com o herói a 9/70, golpe, morte com estilhaço e troféu. A elipse antes dele está no item 3. |
| C7 Chefes quebram a regra | 9 | A geada se prova por inteiro (52 a 54). A corrente se prova pelo contador e pela mensagem, com ressalva. |
| C8 Fecho | 9 | Selo, GRIMOIRE, gênero e WISHLIST, com fade limpo de 1,2 s. |
| C9 Conformidade | 9 | Sem 4K, nomes certos e 0 crédito. Pendências: o 720p em −0,9 dBTP e a seção Entrega vazia. |
| C10 Checklist do brief | 9 | Tudo presente, e agora com a escolha do caminho. |
| C11 Continuidade | **8** | Dois defeitos novos ou que sobraram, descritos nos itens 2 e 3 abaixo: (a) A-B-A em volta do deck3 e um salto de brilho de 27,4 a 28,08; (b) a dissolução curta de 54,09 a 54,44 com o estado do chefe e do herói saltando. |
| C12 Está bom / legal de assistir | 9 | Conta o jogo com clareza e tem dois picos reais (o combo e o golpe letal). |
| C13 Prende do início ao fim | 9 | O gancho tem energia e não há ponto de abandono longo. |
| C14 Som | 9 | Loudness certo, sem buracos e com pico enfatizado. Observações: no gancho (t=0) há entradas de ambiente iguais começando juntas (wind-3 ×2, night-crickets-2 ×2, boss-room-1 ×3), e há grilos dentro do salão. Tudo fica a −34 dBFS, sob uma mixagem de −9 dBFS. Ninguém ouviu. |
| G1 Laço em ordem e entendível | 9 | Gancho, classe, partida, turno, vitória, espólio, deck, caminho, ato 2, deck 10, outras classes, chefes subindo, golpe e nome. A volta à encruzilhada em 27,65 (item 2) embaralha um pouco. |
| G2 Turno inteiro legível | 9 | 10,59 a 21,74 sem corte, tudo legível no mobile (16,5). |
| G3 ≥ 80% gameplay real | 10 | 90,2%. |
| G4 Variedade | 9 | Atos 1, 2, 3, 4 e 5, as 3 classes e 3 chefes (Rei, Tirano e Monarca), sem repetir luta. |
| G5 Pico perto de 80% | 9 | 80,9%. |
| G6 Textos | 9 | Os 7 textos de tela e o gênero batem com a lista. Não há colisão com a UI (41,5, 44,0, 46,6, 47,6, 49,6, 53,5 e 57,2). A pergunta sobre o "EVERY BOSS" está mais abaixo. |
| G7 Entregáveis | 9 | Duração, resoluções, mobile de 21,2 MB com −1,4 dBTP, H.264 e faststart estão certos. O 720p em −0,9 dBTP é para corrigir na mesma passada (item 4). |

## Correções exigidas (rodada 3)

Os itens 1 a 3 seguram a aprovação. O item 4 é para fazer na mesma passada.

1. **0,00: o quadro 0 é borrão escuro.**
   - **Correção:** `h_rei.s0 = 15.04 + 0.27 ≈ 15.31`, mantendo a duração. No quadro 0 o Rei fica grande e nítido, já no voo (o que hoje está em 0,27 s).
   - Confira que o pouso (hoje em 1,28 a 1,33) continua num ataque. Se não continuar, ajuste a duração do `h_rei` para o próximo ataque.

2. **27,30–28,08: o fim do espólio tem A-B-A e um salto de brilho.**
   - Depois que a carta voa para o deck, entra a estrada escurecida (luma 31). Em 27,62 o brilho salta de uma vez para a luma 70 (diferença de 27 num quadro). Aparece a encruzilhada (27,65 a 27,9), entra o YOUR DECK e, em 29,75, volta a encruzilhada. Quem assiste vê o lugar, o deck e o lugar de novo.
   - **Correção:** terminar o `espolio` no voo da carta. Por exemplo, `espolio.s0 ≈ 39.5` (0,6 s antes, mostrando a tela de espólios chegando), com a mesma duração, para o dissolve de 0,25 s para o `deck3` sair da carta voando e não da estrada.
   - Depois confira, quadro a quadro, que nenhum quadro da estrada escura e nenhum da encruzilhada entram antes de 28,08.

3. **54,09–54,44: dissolução de 0,35 s no mesmo enquadramento com o estado saltando.**
   - Em 0,35 s o chefe vai de 690/690 para 33/690 com o "−33" e o fogo. O herói vai de 55 para 9. As cartas de gelo viram outra mão.
   - Tão curta, a dissolução se lê como um jump cut amaciado, não como "a luta continuou".
   - **Correção sem tomada nova:** alongar a dissolução para 0,8 a 1,0 s, com o "FROST." saindo antes dela começar, para ler claramente como passagem de tempo. Compense no `monarca` ou no `letal` para manter o PEAK em 56,36.
   - **Melhor, se a `gp_monarch` tiver:** 1,0 a 1,5 s de um golpe do Monarca no herói (a vida caindo) entre a mão congelada e a mão do LETHAL.

4. **True peak do 720p em −0,9 dBTP** (e o do 1080p exatamente em −1,0).
   - **Correção:** aplicar ao áudio do 1080p e do 720p o mesmo limitador já usado no mobile, antes do AAC.
   - Meta: −1,0 dBTP ou menos nos três arquivos.

**Para fechar a entrega (não seguram a nota):**

5. Preencher a seção **Entrega** do brief: arquivos, duração, % de gameplay, tomadas (inclusive as novas `gp_tyrant`, `gp_monarch` e `gp_mid2_ram_cultist`), origem e licença de cada áudio, com os 5 arquivos sem origem, os textos, as revisões e os créditos (0).
6. **`roteiro.md`, tabela de textos:** "EVERY BOSS" está sobre o Tirano, não sobre o Monarca, e as correntes estão no chefe, não "nas cartas".
7. **Opcional:** encurtar a estrada parada (7,5 a 10,0) em cerca de 1 s, se der para mostrar o Espantalho chegando.

## Decisão para o Daniel / Lead (não é do editor)

**PERGUNTA, "EVERY BOSS / BREAKS THE RULES.":**
- No código, 5 dos 6 chefes têm uma regra própria (`runes`, `chains`, `frost`, `roots` e `moon`).
- O Rei-Carniça (`enemies.lua:95-106`) não tem: só invoca corvos, ganha armadura e se cura.
- O filme não põe mais o texto sobre o Rei, mas abre com ele.
- O texto é aprovado e não pode ser trocado pelo editor. Para ser verdadeiro ao pé da letra, falta dar uma regra ao Rei no jogo ou o Daniel aceitar o texto assim.

Também continuam com o Daniel: o "WISHLIST ON STEAM" e a licença dos SFX.

## O que está bom (não mexer)

- O turno inteiro de 10,59 a 21,74.
- O combo novo do ato 2 (37,0) e a sequência de decks com 2, 3 e 10 cartas.
- O Tirano com o cartão de nome e a corrente partindo.
- O Monarca com as cartas de gelo e "33/33 LETHAL".
- Morte, troféu e fecho.
- Sincronia nos ataques, +9,5 dB no golpe e 90,2% de gameplay.
