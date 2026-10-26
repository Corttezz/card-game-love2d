# Trailer v8 (25/Out/2026): desenho

Regravacao do jogo atual (entradas por criatura, estados visuais, estradas refeitas) com o corte dirigido pelos graves MEDIDOS da T4. Nada da direcao visual muda: pixel art, CRT do jogo, moldura sagrada, textos de runa sobre a imagem.

## O que o dono pediu sobre o v7

1. Musica nao comeca no segundo 0: primeiro a TV ligando, so depois a musica.
2. As mesmas cenas regravadas no jogo atual.
3. Inimigo de verdade = a entrada dele desde o quadro 0.
4. Menos gameplay, mais animacao.
5. Gameplay sem o mago (chefe com o guerreiro, cartas com o ladino).
6. Som da porta do castelo audivel, o do jogo.
7. Chefe entrando inteiro.
8. Musica que para e volta SINCRONIZADA, como no v4: cada corte num grave.
9. Salas do Higgsfield nos acentos da musica.
10. Sons e sincronia no logo/WISHLIST enquanto o selo preenche.
11. Mais sincronia com o audio, revisao quadro a quadro.

## Regra nova: corte so em grave medido

`tools/trailer_beats.py` mede os transientes de grave (20 a 150 Hz) da `trailer_T4.wav` com o mesmo detector do salao reativo (`music_cues.py`) e grava `trailer_T4_beats.json`. Os graves da T4 NAO sao uma grade de 0,6 s: sao grupos (34,18 / 38,62 / 43,42 / 48,03 / 52,83 ...) com dois drops (33,60 e 59,94). O v7 cortava numa grade calculada e por isso os saloes cairam entre graves. No v8 todo corte, toda troca de sala e o primeiro golpe de cada jogada caem num grave do JSON (`onset()` no cut), e os pulsos de brilho (`hits`) tambem.

## Linha do tempo (p = segundo da faixa; t = p - 13)

| t | p | bloco | fonte |
|---|---|---|---|
| 0,0 a 3,0 | | TV liga (som da TV + ambiente, SEM musica) | `poweron` 30 a 210 |
| 3,0 | 16,0 | musica entra (fade 0,6 s) sobre a estrada | `poweron` 210+ |
| 4,0 | 17,00 | castelo + encruzilhada, SIX ACTS | `fork_a1` 100+ |
| 7,5 | 20,50 | estrada a noite 1,5x | `night_a1` |
| 11,0 a 20,6 | 23,99 / 26,11 / 29,17 / 31,40 | encruzilhadas atos 2 a 5 | `fork_a2..a5` |
| 20,6 | 33,60 drop 1 | grifo da tempestade (relampago, mergulho, pouso) | `entr_storm_griffin` |
| 25,6 | 38,62 | cao infernal (investida, derrapada) | `entr_hellhound` |
| 27,9 | 40,85 | serpente de gelo (sai do monte, ergue, sopro) | `entr_ice_wyrm` |
| 31,2 | 44,20 | anjo caido (desce, pousa em 45,74) | `entr_fallen_angel` |
| 35,0 | 48,03 | ladino joga: clique no grave, golpes em 48,57 / 49,5 / 50,5, bruto envenenado | `deck8` 1,17x |
| 39,6 | 52,55 | porta: castleGateOpen EM 53,91 (+7 dB), silencio da faixa, entrada do rei 1,25x | `boss8` |
| 46,9 | 59,94 drop 2 | nome do chefe | `boss8` sting |
| 48,2 / 49,1 | 61,20 / 62,11 | saloes lich e tirano | 4K |
| 51,8 | 64,80 | luta: 3 golpes em 66,00 / 66,91 / 68,17 | `boss8` turno 1 |
| 55,4 | 68,40 | preto + glitch, logo com sons (vortex, 8 raios, carga, impacto, letras, varredura, WISHLIST) | `brand:logo_sting` |

Total 62 s.

## Gravacao

`tools/trailer_record.lua`: takes `entrances` (12 criaturas, so o mundo, marcas `travel/handoff/arrived` no log), `deck8` (ladino contra o bruto do fosso, da viagem ate 2 turnos a 0,72), `boss8` (guerreiro, ato 1 chefe, 2 turnos a 0,54, sem morte). Identidade `card-game-trailer-v8`, 1080p60, noite 0,85, sem barra superior.

## Revisao

`python tools/trailer_review.py <shot:nome|mp4> t0 t1 passo` gera folhas de contato com tempo e quadro; cada take foi olhado antes de entrar no corte (grifo, golem, ceifador, cao, serpente, anjo, cartas, porta, luta).
