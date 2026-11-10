# Revisão 3: trailer-gameplay (corte de 07/11, 23:30)

> **Correção (10/11/2026): áudio licenciado (Daniel, 10/11/2026).** As marcas deste arquivo como "não publicável até trocar ou licenciar os SFX", "ElevenLabs free, sem uso comercial" ou "regerar/regenerar antes de vender" são históricas e não valem mais; não regerar nem trocar áudio por causa de licença.

> **NÃO PUBLICÁVEL ATÉ TROCAR OU LICENCIAR OS SFX.** Das 287 entradas do `mix_sources.json`, 256 são SFX do jogo do ElevenLabs free e 30 têm origem não documentada.

**Veredito: NÃO APROVADO.** Só um critério ficou abaixo de 9: **C3 Sincronia, com 8**. É uma regressão desta rodada. Ao mudar `MUSIC_IN` de 1,0 para 1,27 e reencurtar os planos, dois cortes secos saíram do ataque da música por meio segundo. Os outros 20 critérios estão em 9 ou mais, e as três correções que seguravam a rodada 2 estão feitas e conferidas no filme. A correção que falta é só de montagem: três números no `tg_edl.py`, sem tomada nova.

_Revisora independente, 07/11/2026. Arquivos revisados: os vídeos das 23:30 e 23:31, o `tg_edl.py`, `resposta-2.md`, `roteiro.md`, a seção Entrega de `trailer-gameplay.md`, os stems e o `mix_sources.json` das 23:28. O método é o mesmo das rodadas 1 e 2:_
- _folhas a cada 0,5 s no filme inteiro;_
- _quadro a quadro (1/15 a 1/60 s) no gancho, na vitória, na saída dos espólios, no golpe do Monarca e no pico;_
- _quadros em resolução cheia no mobile;_
- _luma e diferença em todos os 4165 quadros;_
- _ebur128 nos três arquivos;_
- _RMS por 100 ms e em cada corte;_
- _todos os cortes contra o `boss-abyss_tyrant_beats.json`._

_**Não ouvi o áudio.** Tudo o que digo sobre som vem de medida. Desta vez li a linha do tempo com `python -B`: não criei nenhum `__pycache__`._

## O que foi medido

- **Duração e gameplay:** 69,42 s, 60 fps, 4165 quadros. Gameplay real em 62,61 de 69,42 s, ou **90,2%**. O pico (56,09 s) cai em **80,8%** do filme.
- **Preto:** só os 24 quadros do fade final (69,02 a 69,42). Não há quadro congelado fora do logo.
- **Clarão em 1,00 s:** um quadro com luma 112. É o clarão roxo do pouso do Rei, que é do próprio jogo e já existia na tomada. Não é defeito de montagem.
- **Loudness** (todos dentro de −1 dBTP ✓):

| Arquivo | Integrado | LRA | True peak |
|---|---|---|---|
| 1080p | −14,1 LUFS | 6,9 LU | −1,9 dBTP |
| 720p | −14,1 LUFS | 6,9 LU | −1,4 dBTP |
| mobile | −14,3 LUFS | 6,7 LU | −1,2 dBTP |

- **Buracos de som:** nenhuma janela de 100 ms abaixo de −40 dBFS. Abaixo de −30 dBFS, só o fade final.
- **Pico:** o segundo depois do golpe fica **+8,7 dB** acima do anterior (−6,8 contra −15,5 dBFS RMS). O ataque da música cai em 56,08, a 0,01 s do golpe (56,09). O pouso do Rei cai em 1,00 s, no ataque.
- **Arquivos:** mobile com 21 084 916 bytes (20,1 MiB), H.264 High@4.0, yuv420p, AAC 128k. Os três têm faststart.

## As correções da revisão 2, conferidas no filme

| # | Situação | O que vi |
|---|---|---|
| 1 Quadro 0 | ✅ | O quadro 0 mostra o Rei-Carniça grande e nítido, com coroa e asas, só com um pouco de rastro à esquerda. O HUD do topo está legível no mobile e não há mais borrão escuro. |
| 2 Saída dos espólios | ✅ | Tela de espólios, tooltip do Taunt e do Blood Sword, TAKE no Helm of Valor (25,5). A carta voa (26,27 a 26,4) e o dissolve vai direto para o YOUR DECK (26,53). Não há mais estrada escura nem encruzilhada antes do deck, e o A-B-A sumiu. A encruzilhada só aparece em 27,92. |
| 3 Virada antes do letal | ✅ | Plano novo: ENEMY TURN e a chuva de gelo "8×4" do Monarca. O herói cai de 55 para 52, 47, 45 e 44 (51,8 a 52,8), sempre legível no mobile. Depois vem um dissolve de 0,8 s para o turno do LETHAL. Agora se lê como passagem de tempo: um ataque inimigo e depois "mais tarde, a mão do golpe final". O chefe ainda salta de 683 para 33 dentro do dissolve, mas o tempo foi contado. |
| 4 True peak do 720p | ✅ | −1,4 dBTP, e o 1080p em −1,9. |
| 5 Entrega | ✅ | Preenchida: arquivos, duração, % de gameplay, pico, loudness, ordem, tomadas (usadas e não usadas), textos, áudio com origem e licença (os 5 arquivos sem origem nomeados), revisões, créditos 0 e pontos para o Daniel. |
| 6 Roteiro | ✅ quase | A tabela de textos está certa. Sobra uma frase errada (item 2 abaixo). |

**Sem regressão nos outros pontos:**
- O turno inteiro continua num plano só (9,30 a 20,42, 11,1 s).
- O Espantalho cai com LETHAL e 67 pontos antes de os espólios entrarem (22,65).
- Todos os textos caem fora de banner e não cobrem chefe, mão nem intenção: 145 em 36,0–38,3, 6 ACTS em 38,5–40,8, 42 CREATURES em 40,9–43,2, EVERY BOSS em 43,4–46,2, CHAINS em 46,5–47,7 com "Chain snapped!" em 47,0, FROST em 49,7–51,6 e BREAK THEM BACK em 56,3–59,4.
- O logo entra no ataque (62,62).

## Notas por critério

| Critério | Nota | Por quê (com tempo no filme) |
|---|---|---|
| C1 Gameplay até 2 s / quadro 0 | 9 | O quadro 0 é o Rei grande e nítido, e o pouso cai no ataque em 1,00. |
| C2 Sem preto | 9 | Só o fade final fica abaixo de 5%. |
| C3 Sincronia | **8** | O golpe (±0,01 s), o pouso e o logo continuam no ataque, mas a sincronia dos cortes caiu: na rodada 2 eram 13 de 17 no ataque; agora são 8 de 18. Os cortes **secos** de 27,92 (deck → encruzilhada, ataque forte em 28,42, +0,50 s) e de 35,77 (combo → deck de 10, ataque forte em 35,27, −0,50 s) ficam meio segundo fora. Os dissolves de 6,40, 9,30, 22,97, 26,57 e 51,63 também saíram do ataque, mas dissolve tolera mais. |
| C4 Legibilidade | 9 | Turno, espólio, combo, "8×4", "33 LETHAL" e o tooltip do Colossus Blow se leem no mobile (52,2; 53,2). |
| C5 Ritmo | 9 | Planos enxutos e sem trecho morto. A estrada (6,4 a 9,3) ainda é calma, mas curta. |
| C6 Pico | 9 | 80,8%, +8,7 dB, a virada contada antes, LETHAL, golpe, morte e troféu. |
| C7 Chefes quebram a regra | 9 | A corrente parte (contador e "Chain snapped!") e a geada congela a mão. |
| C8 Fecho | 9 | Selo, GRIMOIRE, gênero e WISHLIST, com fade limpo. |
| C9 Conformidade | 9 | Entrega preenchida, true peak dentro do limite e 0 crédito. A marca de não publicável está no topo da Entrega. |
| C10 Checklist do brief | 9 | Todos os pontos do brief presentes. |
| C11 Continuidade | 9 | O A-B-A dos espólios e o salto de brilho sumiram, e o salto do Monarca agora é uma elipse contada. Não há flash nem jump cut. |
| C12 Está bom / legal de assistir | 9 | Conta o jogo com clareza, com combo, virada e golpe final. |
| C13 Prende do início ao fim | 9 | O gancho tem força desde o quadro 0 e o filme não tem ponto de abandono. |
| C14 Som | 9 | −14,1 LUFS, true peak entre −1,2 e −1,9, sem buracos, pico de +8,7 dB e fade limpo. Ninguém ouviu. |
| G1 Laço em ordem e entendível | 9 | Gancho, classe, partida, turno, vitória, espólio, deck, caminho, ato 2, deck 10, outras classes e chefes subindo até o golpe final. |
| G2 Turno inteiro legível | 9 | 9,30 a 20,42, sem corte. |
| G3 ≥ 80% gameplay real | 10 | 90,2%. |
| G4 Variedade | 9 | 5 atos, 3 classes e 3 chefes, sem repetir luta. |
| G5 Pico perto de 80% | 9 | 80,8%. |
| G6 Textos | 9 | Exatos e sem colisão. A pergunta do "EVERY BOSS" está registrada na Entrega para o Daniel. |
| G7 Entregáveis | 9 | 69,42 s, 1080p, 720p e mobile de 20,1 MiB, todos em H.264 e dentro de −1 dBTP. |

## Correções exigidas (rodada 4)

1. **C3: devolver ao ataque os dois cortes secos**, sem mexer no resto da linha do tempo.

   | Clipe | Mudança | Efeito |
   |---|---|---|
   | `deck3` | +0,50 s (1,35 → 1,85) | O corte para a encruzilhada vai para 28,42, no ataque forte. |
   | `encruzilhada` | `s0` 3,90 → 4,40 e duração −0,50 (3,05 → 2,55) | O fim fica na mesma fonte (6,95): o clique (6,2 da fonte) e a viagem continuam. O corte para o combo fica em 30,97, no ataque. |
   | `combo` | `s0` 24,60 → 25,10 e duração −0,50 (4,80 → 4,30) | O fim fica na mesma fonte (29,40), então o banner "COMBO! Volley +6" continua inteiro antes do corte. O corte para o deck de 10 vai para 35,27, no ataque forte. |
   | `deck10` | +0,50 s (2,64 → 3,14) | O corte para o mago fica em 38,41, no ataque. O "145 LIVING CARDS." ganha 0,5 s. |

   Daí em diante, nada muda: o pico continua em 56,09 e o logo em 62,61.

   **Depois de renderizar, conferir:**
   - o banner do combo inteiro antes de 35,27;
   - o clique em Battle e o início da viagem antes de 30,97;
   - os textos 145, 6 ACTS e 42 CREATURES.

   **Opcional:** levar os dissolves de 9,30 (para 10,32) e 22,97 (para 22,07) ao ataque mais próximo, se couber sem cortar o turno nem a queda do Espantalho.

2. **Texto (não segura a nota):** `roteiro.md` (passo 9) diz que o Monarca derruba o herói "de 55 para cerca de 25", e `resposta-2.md` diz o mesmo. No filme, o herói vai de 55 a 44 no plano do golpe (52,8) e aparece com 9 no turno do LETHAL. Trocar para "de 55 para 44".

## Decisões que continuam com o Daniel (não são do editor)

- Se "EVERY BOSS / BREAKS THE RULES." vale com o Rei-Carniça sem regra própria.
- O "WISHLIST ON STEAM".
- A licença dos SFX.
- A escuta humana da mixagem.

Tudo isso já está registrado na Entrega.

## O que está bom (não mexer)

- O quadro 0 com o Rei.
- O turno inteiro.
- A saída dos espólios pela carta voando.
- O combo do ato 2.
- A sequência do Tirano e do Monarca, com a chuva de gelo antes do LETHAL.
- O golpe no ataque (±0,01 s) e o fecho.
