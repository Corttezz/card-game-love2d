# Trailer v7 (21/Out/2026): desenho

Refino do v6 a partir do feedback do dono. Nada da direcao visual muda: pixel art, CRT do jogo, atmosfera e ordem geral ficam. O que muda e intencao, ritmo e sincronia.

## Promessa

Construir um grimorio vivo e atravessar seis atos ate o castelo, enfrentando chefes que sao quebra-cabecas. Cada take responde a uma pergunta: mundo, escolha, carta, consequencia, chefe ou climax.

## Regras absolutas

- A moldura do CRT (gravada com o jogo) nunca sai do quadro. Todo efeito do editor (zoom, flash, glitch, tremor, texto) fica DENTRO da tela: mascara estatica `build/trailer/brand/bezel_mask.png` + anel `bezel_ring.png` gerados por `tools/trailer_bezel.py` a partir dos proprios quadros gravados; `keep_bezel()` recompoe o anel por cima no fim de cada quadro. Os salaos 4K do Higgsfield tambem recebem o anel.
- Nenhum PLACEHOLDER/PRESS/PLAYTESTER. As telas pretas de citacao sairam; os textos sao promessas do jogo sobre a imagem, com entrada e saida de runa (dissolucao por ruido + brasas + aberracao cromatica curta): "SIX ACTS. ONE ROAD TO THE CASTLE.", "BUILD A LIVING DECK.", "YOUR CARDS DECIDE WHAT SURVIVES.", "EVERY BOSS IS A PUZZLE.".
- Sem morte. A luta contra o chefe termina num combo grande com o numero de dano na tela; corte por glitch para o logo.
- Som da porta = `castleGateOpen` do proprio log de audio do jogo (quadro exato), com +5 dB.
- Musica: T4 inteira sem emenda, do offset 19,17 s. Assim as batidas caem em multiplos de 0,6 s desde t=0, o silencio da faixa (54 a 60 s) cobre a porta, o drop (59,97 s) cai no nome do Rei-Carnica em t=40,8 s e o fim natural (69,5 s) cai no ultimo golpe em t=50,4 s. Nao ha segunda musica: depois so o logo com o sting.

## Estrutura (B = 0,6 s)

| t | bloco | fonte | observacao |
|---|---|---|---|
| 0,0 a 2,4 | TV liga | `poweron` | sem anel (a TV apagada tem moldura diferente) |
| 2,4 a 4,2 | castelo | `fork_a1` quadros 0 a 108 | cursor fora; texto SIX ACTS |
| 4,2 a 14,4 | atos | `night_a1` 1,5x (2B), `fork_a2..a6` 120 a 228 (3B cada) | encruzilhada com o cursor passando pelas 3 marcas; glitch curto entre atos; ambiente alto |
| 14,4 a ~25,8 | deck | `deck` (velocidade de combate 0,72: impactos a cada 1,2 s = 2B) | selecao de 4 cartas, JOGAR na batida, 4 impactos com flash/tremor interno; segunda jogada mais curta |
| ~25,8 a ~33,0 | arsenal | `card_1..6` (2B cada) | Helm of Valor, Blood Sword, Sacred Chalice, Sage's Gem, Aegis of Winter, Healing Potion |
| ate 40,8 | porta | `boss5` 13B antes do sting | portao abre, olhos, pouso; musica some do portao ao drop |
| 40,8 a 42,0 | nome do chefe | `boss5` | drop |
| 42,0 a 45,6 | salaos | 4K lich, tyrant, ice, heart (0,9 s cada) | cortes nos acentos 61,2 / 62,1 / 64,8 da faixa |
| 45,6 a 50,4 | luta | `boss5` (velocidade 0,54: impactos a cada 0,9 s) | impactos em 66,0 / 66,9 / 67,8 da faixa |
| 50,4 a 57,3 | logo | `brand:logo_sting` | WISHLIST ON STEAM |

Total ~57 s (alvo 45 a 60).

## Coringas e cartas

Os tres coringas do v6 (Halo do Eclipse, Chuva de Laminas, Senhor Vampiro) eram rostos. O v7 usa objetos: Runa do Poder (livro), Gema do Sabio (rubi), Egide do Inverno (escudo de gelo). Arsenal so com cartas de objeto bonitas; o pacote azul ("Seer's Reliquary") e a grade da colecao sairam.

## Ferramentas

Editor Python/ffmpeg (`tools/trailer_v3.py`) com `TRAILER_CUT=trailer_v7_cut`. Remotion foi considerado e descartado: a composicao por camadas que ele daria (fonte, mascara de zoom, moldura, texto, audio) ja existe no editor com a mascara do anel, e migrar custaria dias sem ganho visivel. Beat sync feito por grade de 0,6 s + leitura do log de audio do jogo (`events()` no cut).

## Checklist do skill game-trailer-production aplicado

- Verdade de gameplay: tudo e captura do jogo real (build atual de main) com velocidade de combate (opcao do jogo) acelerada; os salaos 4K sao b-roll gerado e vem SEPARADOS dos takes de jogo pela ficha do chefe; declarar IA na Steam.
- Sem citacoes inventadas; sem claims de performance.
- Flashes: transicoes `flash` de 0,18 a 0,22 s e `hit_fx` de 0,3 s, nunca mais de 3 por segundo; o glitch e ruido, nao estrobo.
- Audio: SFX do jogo pelo log; loudnorm -14 LUFS.
- Pendencias antes de publicar: licenca ElevenLabs dos SFX; capsulas sem texto extra.
