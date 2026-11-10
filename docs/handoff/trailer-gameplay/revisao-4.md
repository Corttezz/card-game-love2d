# Revisão 4: trailer-gameplay (corte de 07/11, 23:43)

> **Correção (10/11/2026): áudio licenciado (Daniel, 10/11/2026).** As marcas deste arquivo como "não publicável até trocar ou licenciar os SFX", "ElevenLabs free, sem uso comercial" ou "regerar/regenerar antes de vender" são históricas e não valem mais; não regerar nem trocar áudio por causa de licença.

> **NÃO PUBLICÁVEL ATÉ TROCAR OU LICENCIAR OS SFX.** Os SFX do jogo foram gerados no ElevenLabs free, e há 5 arquivos sem origem documentada, já listados na Entrega.

**Veredito: PASS.** Os 21 critérios (C1 a C14 e G1 a G7) estão em 9 ou mais. O C3, único abaixo de 9 na rodada 3, subiu para 9.

_Revisora independente, 07/11/2026. Arquivos revisados: os vídeos das 23:43 a 23:46 e o `tg_edl.py`, lido com `python -B`, sem criar `__pycache__`. Método:_
- _folhas a cada 0,5 s no filme inteiro;_
- _quadro a quadro (1/30 s) nos quatro cortes que mudaram (28,42, 30,97, 35,27 e 38,41) e em toda a janela do `deck10`;_
- _luma e diferença em todos os 4165 quadros, comparadas com a rodada 3;_
- _ebur128 nos três arquivos;_
- _RMS em cada corte;_
- _todos os cortes contra o `boss-abyss_tyrant_beats.json`._

_**Não ouvi o áudio.** Tudo o que digo sobre som vem de medida._

## O que mudou e foi conferido

- **Escopo da mudança:**
  - Fora da janela de 26,5 a 38,5 s, **nenhum quadro mudou** em relação à rodada 3: a diferença de luma por quadro ficou em zero em todos.
  - O pico (56,09 s, ou 80,8%), os textos depois de 38,41 e o logo (62,61) estão iguais.
  - Por isso as notas da rodada 3 valem para o resto do filme.
- **Os quatro cortes da correção:**

| Corte | Passagem | Tipo | Ataque da música |
|---|---|---|---|
| 28,42 | deck de 3 → encruzilhada | seco | 28,42 (1,0) |
| 30,97 | encruzilhada → combo | dissolve de 0,25 s | 30,97 (1,0) |
| 35,27 | combo → deck de 10 | seco | 35,27 (1,0) |
| 38,41 | deck de 10 → mago | seco | 38,41 (0,82) |

  Os quatro caem a 0,00 s do ataque.
- **Sincronia no filme todo:**
  - **10 de 18 cortes** caem exatamente num ataque de potência ≥ 0,75.
  - Contando só os cortes secos, são 7 de 9. Os dois que sobram, 40,81 e 44,86, ficam a 0,16 e 0,11 s de um ataque mais leve e não mudaram desde a rodada 2.
  - O golpe (56,09, a 0,01 s do ataque), o pouso (1,00) e o logo continuam no ataque.
- **`deck10` (s0 = 9,86, fonte 9,86 a 13,00):**
  - Abre em 35,27 com o YOUR DECK de 10 cartas já inteiro.
  - Não há flash, quadro estranho nem início de abertura ou fechamento do baralho.
  - "145 LIVING CARDS." fica de 35,47 a 38,31, agora com 2,8 s.
  - No fim (38,31 a 38,41) só se vê a dissolução em pixels do próprio texto. O baralho não fecha.
- **Combo (fonte 25,10 a 29,40):**
  - O plano entra com as cartas sendo jogadas (31,0 a 31,5) e mostra os dois golpes (32,0).
  - A vida vai de 108 para 59, com "50/50".
  - "COMBO! Volley +6" fica inteiro de 34,4 a 35,23, antes do corte.
  - Perde-se só o quadro de "Play Cards" sendo clicado, mas a jogada continua clara.
- **Encruzilhada (fonte 4,40 a 6,95):**
  - Os três rótulos aparecem (28,5).
  - O tooltip "Standard fight. Reward: 1 card + gold." aparece sobre Battle (30,0), e a viagem começa antes do dissolve.
- **Preto e congelamento:**
  - Só os 24 quadros do fade final ficam abaixo de 5% de luma.
  - O YOUR DECK de 3 cartas (26,57 a 28,42) é uma tela parada do jogo, com só a vela piscando. É legível e não é congelamento de montagem.
- **Som:**

| Arquivo | Integrado | True peak |
|---|---|---|
| 1080p | −14,1 LUFS | −1,8 dBTP |
| 720p | −14,2 LUFS | −1,7 dBTP |
| mobile | −14,3 LUFS | −1,2 dBTP |

  - Nenhuma janela de 100 ms abaixo de −40 dBFS.
  - O nível sobe nos cortes novos (+6,7 dB em 28,42 e +6,4 dB em 30,97), porque eles agora caem no ataque. É o efeito pretendido.
  - O pico fica +8,7 dB acima do segundo anterior (−6,9 contra −15,6).
- **Arquivos:** 69,42 s e 4165 quadros a 60 fps nos três. Mobile com 21 083 978 bytes (20,1 MiB), H.264 High@4.0, AAC 128k e faststart.
- **Documentos:** `roteiro.md` e `resposta-2.md` agora dizem "55 para 44", como no filme.

## Notas por critério

| Critério | Nota | Por quê |
|---|---|---|
| C1 Gameplay até 2 s / quadro 0 | 9 | Sem mudança: o quadro 0 é o Rei grande e nítido. |
| C2 Sem preto | 9 | Só o fade final fica abaixo de 5%. |
| C3 Sincronia | **9** | Os quatro cortes da correção caem a 0,00 s do ataque. São 7 de 9 cortes secos e o golpe a 0,01 s. Os cortes de 40,81 e 44,86 ficam perto de ataques leves (ver Observações). |
| C4 Legibilidade | 9 | O combo inteiro e o "145 LIVING CARDS." com mais tempo. O resto não mudou. |
| C5 Ritmo | 9 | Os planos do meio estão mais firmes. O deck de 3 cartas (1,85 s parado) está no limite, mas segura. |
| C6 Pico | 9 | Sem mudança (80,8%, +8,7 dB). |
| C7 Chefes quebram a regra | 9 | Sem mudança. |
| C8 Fecho | 9 | Sem mudança. |
| C9 Conformidade | 9 | A Entrega está preenchida e os três arquivos ficam dentro de −1 dBTP. |
| C10 Checklist do brief | 9 | Tudo presente. |
| C11 Continuidade | 9 | Sem flash no `deck10` nem quadro estranho nos quatro cortes. A ordem deck → caminho → combo → deck está clara. |
| C12 Está bom / legal de assistir | 9 | Os cortes no ataque dão pulso ao trecho do meio. |
| C13 Prende do início ao fim | 9 | Sem ponto de abandono. |
| C14 Som | 9 | Loudness e true peak dentro do alvo, sem buracos. Ninguém ouviu. |
| G1 Laço em ordem e entendível | 9 | Sem mudança na ordem. |
| G2 Turno inteiro legível | 9 | 9,30 a 20,42, intocado. |
| G3 ≥ 80% gameplay real | 10 | 90,2%. |
| G4 Variedade | 9 | Sem mudança. |
| G5 Pico perto de 80% | 9 | 80,8%. |
| G6 Textos | 9 | Exatos, no tempo certo e sem colisão. |
| G7 Entregáveis | 9 | Duração, resoluções, mobile com 20,1 MiB e H.264 estão certos. |

## Observações (não seguram a aprovação; para o Lead e um possível corte 2)

1. Os cortes secos de 40,81 (mago → ladino) e 44,86 (cartão do Tirano → luta) ficam 0,16 e 0,11 s antes de ataques leves (potência 0,57 e 0,59). Se houver outra rodada, dá para levar os dois a um ataque forte: 40,42 e 44,41.
2. O YOUR DECK de 3 cartas fica 1,85 s parado (26,57 a 28,42). Poderia ter 1,3 s, mas o corte precisa continuar em 28,42.

## Decisões que continuam com o Daniel

Já estão registradas na Entrega:
- se "EVERY BOSS / BREAKS THE RULES." vale com o Rei-Carniça sem regra própria;
- o "WISHLIST ON STEAM";
- a licença dos SFX, porque o filme **não é publicável** até ela;
- a escuta humana da mixagem.
