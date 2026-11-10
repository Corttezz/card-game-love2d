# Trailer gameplay: roteiro

> **Correção (10/11/2026): áudio licenciado (Daniel, 10/11/2026).** As marcas deste arquivo como "não publicável até trocar ou licenciar os SFX", "ElevenLabs free, sem uso comercial" ou "regerar/regenerar antes de vender" são históricas e não valem mais; não regerar nem trocar áudio por causa de licença.

_Grimoire Dev, 07/11/2026. Frente `trailer-gameplay` (`docs/handoff/trailer-gameplay.md`)._

## Ideia

O corte 13c é a versão cinematográfica. Esta é a versão **"o jogo como ele é"**: uma partida contada na ordem em que se joga, com a tela inteira do jogo (moldura CRT, barra do topo, HUD, mão, botões e texto das cartas), sem zoom e sem imagem de fora do jogo. Preparações feitas dentro do jogo pelo gravador, como nos cortes aprovados: a vida do Espantalho (16), a vida do Tirano (77%, para a corrente partir no primeiro golpe), a geada do Monarca no limiar, e o golpe letal (chefe com o dano da jogada menos 3, herói com 9).

O arco é o do próprio gênero: **começar pequeno e crescer** (rodada 3, 69,42 s).
0. Gancho (0–3,4 s): o Rei-Carniça pousa no salão, com os corvos e o cartão do nome, no ataque da música. Sem texto.
1. Escolha da classe (mago → guerreiro).
2. A partida começa com **2 cartas** (Golpe e Defender, o deck inicial real do guerreiro, `CardRegistry.STARTER_DECKS`). O primeiro inimigo chega pela estrada.
3. Um **turno inteiro** num plano só (11,12 s): hover no Strike (o texto aparece), escolher, Play Cards, dano, End Turn, o inimigo cumpre a intenção, "YOUR TURN".
4. O golpe final e os **espólios**: escolher 1 de 3 cartas, e o deck vira 3 cartas (tela YOUR DECK).
5. A encruzilhada com os caminhos rotulados (Rest, Battle, Event), o clique em Battle e a viagem.
6. **Mais adiante na partida** (ato 2, deck de 10 cartas com 3 coringas no painel do topo): combo de 2 ataques, vida de 108 para 58. A tela YOUR DECK conta só as cartas do deck ("0 joker" = nenhuma carta de coringa no deck; os coringas da partida ficam no painel).
7. O deck cresceu: YOUR DECK com 10 cartas.
8. Outras classes e outros atos: mago no ato 3 e ladino no ato 5, com a chegada da criatura.
9. Os chefes quebram a regra, subindo de ato: o Tirano (ato 3) perde uma corrente; o Monarca do Inverno (ato 4) congela a mão e, no turno dele, derruba o herói de 55 para 44 com a chuva de gelo.
10. O pico (56,09 s, 80,8%): golpe letal no Monarca, com o herói a 9 de vida, a morte e o troféu "Winter Aegis".
11. Nome do jogo.

## Textos (só os aprovados em 01/11 16:39, nenhum novo)

| texto | sobre | conferência no código (07/11) |
|---|---|---|
| 145 LIVING CARDS. | o deck crescendo | `src/data/cards/*.lua`: basic 27 + boss 6 + mage 42 + rogue 37 + warrior 33 = 145 |
| 6 ACTS. | estradas de atos diferentes | `Config.TotalActs = 6` (`src/core/Config.lua:141`) |
| 42 CREATURES. | inimigos de atos diferentes | 42 ids únicos em `enemies.lua` `ROSTER` (lua, 07/11) e 42 pastas em `audio/sfx/enemies` |
| EVERY BOSS / BREAKS THE RULES. | cartão do Tirano, antes das correntes | Tirano e Monarca têm `mechanic` em `enemies.lua` (`chains` e `frost`). O Rei-Carniça (gancho, sem texto) não tem: ponto para o Daniel |
| CHAINS. | a corrente do Tirano partindo | `mechanic = { kind = "chains", marks = { 0.75, 0.5, 0.25 } }`; mensagem do jogo "Chain snapped!" |
| FROST. | a mão congelada do Monarca | `mechanic = { kind = "frost", threshold = 4, freeze = 2 }` |
| BREAK THEM BACK. | golpe letal no chefe | |
| A ROGUELIKE DECKBUILDER | logo | |

"WISHLIST ON STEAM" no logo, igual aos cortes aprovados.

## Som

- Música: `boss-abyss_tyrant.mp3` (ACE-Step local, uso comercial), a faixa principal dos cortes aprovados.
- Sons do jogo refeitos do `audio.jsonl` de cada tomada (SFX do jogo, ElevenLabs free): **o vídeo sai marcado "não publicável até trocar ou licenciar os SFX"**.
- Nada gerado novo (0 crédito).
