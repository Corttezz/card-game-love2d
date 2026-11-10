# Resposta à revisão 1 (rodada 2)

> **Correção (10/11/2026): áudio licenciado (Daniel, 10/11/2026).** As marcas deste arquivo como "não publicável até trocar ou licenciar os SFX", "ElevenLabs free, sem uso comercial" ou "regerar/regenerar antes de vender" são históricas e não valem mais; não regerar nem trocar áudio por causa de licença.

_Grimoire Dev, 07/11/2026. Os mesmos nomes de arquivo foram regravados (`grimoire_gameplay_1080p/720p/mobile.mp4`), 69,68 s. Timeline em `corte/tg_edl.py`._

## Tomadas novas (headless, 1 `lovec`, identidade `card-game-trailer-v9`, save isolado)

- `gp_tyrant`: entrada do Tirano (portão, porta de fogo, cartão "ABYSS TYRANT / Warden of the Burning Chains"). Um ataque só (Colossus Blow), escolhido pelo dano simulado, para o centro ficar livre. A vida foi preparada em 77% e a armadura zerada durante a entrada, então o golpe cruza a marca de 75% e a corrente parte ("Half strike / Chain snapped! +1 damage", contador de correntes 3 → 2).
- `gp_monarch`: entrada do Monarca (estrada nevada, nevasca, cartão "WINTER MONARCH"). A geada foi preparada no limiar, e o turno seguinte vem com as cartas congeladas. No golpe final, preparado como no corte 13c, o herói fica com 9 de vida e o chefe com o dano da jogada menos 3; aparece o LETHAL. Depois vêm o golpe, a morte com estilhaço de gelo e o troféu "Winter Aegis".
- `gp_mid2_ram_cultist`: ato 2, inimigo comum sem resistência; o combo leva a vida de 108 a 58.

## Item por item

1. **Flash em 40,02.** `deck10.s0 = 10.05`. O plano termina na fonte 12,65, antes de o baralho fechar.
2. **Combo do ato 2.** Plano novo `combo` (`gp_mid2_ram_cultist`, fonte 24,60–29,45): Play → 2 golpes → "COMBO! Volley +6" inteiro, com a vida de 108 para 58. Corte seco depois que o banner sai.
3. **Jump cut em 54,63 e virada.** O clímax agora é o Monarca. A virada é contada pela geada: as cartas congelam, depois vem o turno do LETHAL, com 9 de vida no herói. Entre a mão congelada e a mão do LETHAL há um dissolve de 0,35 s, para não haver corte seco no mesmo enquadramento.
4. **Hover longo.** O `turno` começa na fonte 10,25 e dura 11,15 s, num plano só e sem corte: hover no Strike, seleção das duas cartas, Play, dano, ENEMY TURN, ataque absorvido e YOUR TURN.
5. **Jump cut em 22,40.** `vitoria.s0 = 25.75`: o corte cai com as cartas já voando.
6. **Clímax no ato 1 e o "EVERY BOSS".** Os chefes agora sobem: Tirano (ato 3) e depois Monarca (ato 4), e o golpe letal é no Monarca. O Rei-Carniça só aparece no gancho (0–3,67 s, pouso e cartão do nome), sem texto. "EVERY BOSS / BREAKS THE RULES." fica sobre o cartão do Tirano, com as correntes em seguida. Os dois chefes do texto têm `mechanic` (`chains` e `frost`).
7. **Tirano.** Ver a tomada nova. "CHAINS." entra quando a corrente parte (+1,6 s no plano) e não cruza nenhum banner.
8. **Criaturas cobertas.** `mago_a3` (fonte 7,0) e `ladino_a5` (fonte 9,0) mostram a chegada da criatura e a mão sendo dada, com o inimigo livre.
9. **Abertura.** Nova abertura com o pouso do Rei-Carniça e os corvos. A música entra no segundo 1,0 da faixa (`MUSIC_IN = 1.0`), com energia já no primeiro segundo, e o pouso cai no ataque da faixa. Nenhuma luta se repete no filme.
10. **FROST. sobre YOUR TURN.** O plano `monarca` começa na fonte 28,7, depois de o banner sair. "BREAKS THE RULES." agora está em fonte 52, y=160, longe do painel de coringas.
11. **True peak do celular.** Limitador a −2,6 dB antes do AAC 128k. Medida: −14,5 LUFS e −1,4 dBTP.
12. **COMBO! sobre o troféu.** Não acontece mais: o troféu agora é o "Winter Aegis", e o plano termina na fonte 57,30, antes do banner, do `sting_act_complete` e da avaliação.
13. **Escolha do caminho.** `encruzilhada` (fonte 3,60–7,09) mostra o último hover e o clique em Battle (6,2), e a viagem começa.
14. **Áudio sem origem documentada.** São arquivos do próprio jogo: `sword-sound-260274.mp3`, `clickselect2-92097.mp3` e `punching-light-armour-87442.mp3` (padrão Pixabay pelo nome), `hoverCard.wav` e `deckStart.mp3`. Vão listados na Entrega como "origem não documentada", e a marca de não publicável continua.
15. **WISHLIST ON STEAM.** É o mesmo fecho dos cortes aprovados (o `logo_segment` dos cortes 9 e 13c). Vai na Entrega como ponto para o Daniel confirmar.
16. **Roteiro.** Atualizado: a encruzilhada é Rest, Battle e Event, o diário saiu do filme e o "0 joker" foi explicado. A tela YOUR DECK conta só as cartas de coringa dentro do deck, e os coringas da partida ficam no painel de cima. É a interface real do jogo.

## Sincronia (C3)

Todo corte, menos a entrada do golpe e o logo, é encaixado no ataque forte da faixa mais próximo (potência ≥ 0,75, até 0,25 s; `HITS` em `tg_edl.py`). O golpe final está a 56,36 s, ou 80,9% de 69,68 s, no drop da faixa (57,36 − 1,0).
