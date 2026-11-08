# Trailer gameplay: roteiro

_Grimoire Dev, 07/11/2026. Frente `trailer-gameplay` (`docs/handoff/trailer-gameplay.md`)._

## Ideia

O corte 13c é a versão cinematográfica. Esta é a versão **"o jogo como ele é"**: uma partida contada na ordem em que se joga, com a tela inteira do jogo (moldura CRT, barra do topo, HUD, mão, botões e texto das cartas), sem zoom e sem tomada encenada fora do jogo.

O arco é o do próprio gênero: **começar pequeno e crescer**.
1. A partida começa com **2 cartas** (Golpe e Defender, o deck inicial real do guerreiro, `CardRegistry.STARTER_DECKS`).
2. O primeiro inimigo chega pela estrada; um **turno inteiro** é mostrado sem corte: passar o mouse nas cartas (o texto aparece), escolher, Play Cards, dano, End Turn, o inimigo cumpre a intenção, "YOUR TURN".
3. A vitória, a avaliação e os **espólios**: escolher 1 de 3 cartas, e o deck vira 3 cartas (tela YOUR DECK).
4. A encruzilhada com os caminhos rotulados (Elite, Battle, Event) e a viagem.
5. **Mais adiante na partida** (ato 2, deck de 10 cartas e coringas): um turno com combo.
6. Outras classes e outros atos: mago no ato 3, ladino no ato 5.
7. O deck cresceu (YOUR DECK) e o diário da jornada.
8. Os chefes quebram a regra: a Geada do Monarca do Inverno congela a mão, as Correntes do Tirano.
9. O pico (~80%): o golpe letal no Rei-Carniça e a morte do chefe.
10. Nome do jogo.

## Textos (só os aprovados em 01/11 16:39, nenhum novo)

| texto | sobre | conferência no código (07/11) |
|---|---|---|
| 145 LIVING CARDS. | o deck crescendo | `src/data/cards/*.lua`: basic 27 + boss 6 + mage 42 + rogue 37 + warrior 33 = 145 |
| 6 ACTS. | estradas de atos diferentes | `Config.TotalActs = 6` (`src/core/Config.lua:141`) |
| 42 CREATURES. | inimigos de atos diferentes | 42 ids únicos em `enemies.lua` `ROSTER` (lua, 07/11) e 42 pastas em `audio/sfx/enemies` |
| EVERY BOSS / BREAKS THE RULES. | Monarca congela a mão | mecânica de chefe real (`BossMechanics.frostSpec`) |
| FROST. | cartas congeladas | idem |
| CHAINS. | Tirano | mecânica de chefe real (corrente nas cartas) |
| BREAK THEM BACK. | golpe letal no chefe | |
| A ROGUELIKE DECKBUILDER | logo | |

"WISHLIST ON STEAM" no logo, igual aos cortes aprovados.

## Som

- Música: `boss-abyss_tyrant.mp3` (ACE-Step local, uso comercial), a faixa principal dos cortes aprovados.
- Sons do jogo refeitos do `audio.jsonl` de cada tomada (SFX do jogo, ElevenLabs free): **o vídeo sai marcado "não publicável até trocar ou licenciar os SFX"**.
- Nada gerado novo (0 crédito).
