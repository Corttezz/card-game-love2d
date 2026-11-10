# Revisão 1: trailer-gameplay (corte de 07/11, 22:24)

> **Correção (10/11/2026): áudio licenciado (Daniel, 10/11/2026).** As marcas deste arquivo como "não publicável até trocar ou licenciar os SFX", "ElevenLabs free, sem uso comercial" ou "regerar/regenerar antes de vender" são históricas e não valem mais; não regerar nem trocar áudio por causa de licença.

> **NÃO PUBLICÁVEL ATÉ TROCAR OU LICENCIAR OS SFX** (SFX do jogo gerados no ElevenLabs free: 273 das 306 entradas do `mix_sources.json`; outras 32 entradas têm origem não documentada, ver item 14).

**Veredito: NÃO APROVADO.** 9 critérios ficaram abaixo de 9. A nota mais baixa é C11 (continuidade), com 6.

_Revisora independente, 07/11/2026. Arquivos revisados: `grimoire_gameplay_1080p.mp4`, `_720p.mp4` e `_mobile.mp4` (22:24 a 22:26), `tg_edl.py`, `tg_build.py`, `roteiro.md` e `mix_sources.json`. Método: folhas de contato a cada 0,5 s no filme inteiro, quadro a quadro (1/60 s) em todos os cortes e no pico, quadros em resolução cheia no 1080p e no mobile, luma e diferença por quadro nos 4232 quadros, ebur128 e RMS por trecho e por 100 ms nos três arquivos e nos stems. **Não ouvi o áudio.** Tudo o que digo sobre som vem de medida._

## O que foi medido

- **Duração:** 70,53 s, 60 fps, 4232 quadros. A mesma nos três arquivos.
- **Gameplay real:** 63,73 de 70,53 s, ou **90,4%**. Só o bloco do logo (63,73 a 70,53) não é captura. Não há imagem de IA.
- **Mapa de clipes** (calculado do `tg_edl.py`):

| Clipe | Tempo no filme |
|---|---|
| h_fogo | 0–3,00 |
| classes | 3,00–6,40 |
| estrada | 6,40–9,40 |
| turno | 9,40–22,40 |
| vitoria | 22,40–25,40 |
| espolio | 25,40–28,40 |
| deck3 | 28,40–29,93 |
| encruzilhada | 29,93–33,33 |
| combo | 33,33–37,13 |
| deck10 | 37,13–40,13 |
| mago_a3 | 40,13–42,73 |
| ladino_a5 | 42,73–45,33 |
| monarca | 45,33–49,33 |
| tirano | 49,33–52,83 |
| rei_nome | 52,83–54,63 |
| rei_letal | 54,63–63,73 |
| logo | 63,73–70,53 |

  O pico (57,36 s) cai em **81,3%** do filme.
- **Quadros pretos** (luma média abaixo de 5% dentro do vidro): só os 24 quadros do fade final (70,13 a 70,53). Fora o logo parado (65 a 69,6 s), não há quadro congelado.
- **Loudness:** −14,1 LUFS nos três arquivos, LRA 9,0 LU. True peak: −1,0 dBTP no 1080p, −0,9 no 720p e **−0,1 dBTP no mobile**.
- **Nenhum buraco de silêncio:** nenhuma janela de 100 ms abaixo de −40 dBFS.
- **Saltos de nível nos cortes** (300 ms antes e depois):
  - +6,6 dB em 29,93
  - −7,5 dB em 37,13
  - −7,1 dB em 40,13

  Os três vêm da dinâmica da própria faixa. Os cortes de 3,00, 22,40, 33,33, 37,13, 40,13 e 57,36 caem a até 0,05 s de um ataque da música.
- **Pico no som:** a música desce a −36 dB nos 0,3 s antes do golpe. O segundo depois do golpe fica 4,0 dB acima do segundo anterior (−5,9 contra −9,9 dBFS RMS). O pico é audível por medida.
- **Final:** fade limpo de 1,2 s. O último 0,2 s fica em −40 dBFS.
- **Mobile:** 21,6 MB (20,6 MiB), H.264 High@4.0, yuv420p, 1280x720 a 60 fps, AAC 128k, faststart. O 1080p e o 720p também usam H.264 High, yuv420p e faststart.
- **Contagens conferidas no código:**
  - `src/data/cards/*.lua`: basic 27, boss 6, mage 42, rogue 37 e warrior 33, sem id duplicado. Total **145** ✓.
  - `Config.TotalActs = 6` (`Config.lua:141`) ✓.
  - `Enemies.ROSTER` tem 6 atos × 7 ids únicos = **42** ✓.
  - `STARTER_DECKS.warrior = {warrior_strike, warrior_defend}`: o deck de 2 cartas é verdadeiro ✓.
  - **Mas o Rei-Carniça não tem `mechanic`** em `enemies.lua:95-106`. Só Lich, Tirano, Monarca, Colosso e Rainha têm uma regra própria (`runes`, `chains`, `frost`, `roots` e `moon`). Ver item 6.

## Notas por critério

| Critério | Nota | Por quê (com tempo no filme) |
|---|---|---|
| C1 Gameplay até 2 s / quadro 0 | 8 | O quadro 0 já é combate real. Mas é o meio de um turno, com o tooltip "Arcane Amulet" cortado, e a música está a −42 dBFS no primeiro segundo (a mixagem a −27). A abertura não tem força. |
| C2 Sem preto | 9 | Só o fade final (70,13 a 70,53) fica abaixo de 5%. O flash de 40,02 não é preto e entra em C11. |
| C3 Sincronia | 8 | Seis cortes caem no ataque da música (±0,05 s). De 42,73 a 54,63, os cortes não casam com nenhum ataque forte (42,73, 45,33, 49,33, 52,83 e 54,63). |
| C4 Legibilidade | 7 | No turno, custo, efeito, intenção e LETHAL se leem bem até no mobile (12,0 s, 57,1 s). Mas a recompensa do combo do ato 2 aparece dentro do dissolve (36,6 a 37,13). O "Chain snapped! +1 damage" fica atrás das cartas (51,6). A criatura do "42 CREATURES." está coberta por 3 cartas (43,5), e o cão de fogo do "6 ACTS." também (41,5). Os rótulos da encruzilhada ficam pequenos no mobile. |
| C5 Ritmo | 7 | O turno inteiro é ótimo, mas 9,5 a 15,0 são 5,5 s só passando o mouse em duas cartas (Defend, Strike, Strike, Defend), com a música 9 dB abaixo. É o trecho mais parado e cai em 13 a 21% do filme. De 40 a 45 s são três planos de 2,6 s seguidos. |
| C6 Pico | 8 | A posição (81,3%) e o som (+4 dB) estão certos, e o "21/21 LETHAL" com o herói a 9/70 se lê bem. Mas o golpe tem só "−33" pequeno, o chefe é pequeno no quadro e o filme salta do nome do Rei direto para o Rei já a 21/220 (54,63). A virada não é construída. |
| C7 Chefes quebram a regra | 7 | A geada se prova: cartas viram gelo em 48,5. As correntes aparecem, mas a regra não se lê (51,6). O chefe do clímax, o Rei, não tem regra própria. |
| C8 Fecho | 9 | Selo, GRIMOIRE, gênero e WISHLIST em 6,8 s sobre o fundo do jogo escurecido. Fade limpo. |
| C9 Conformidade | 8 | Sem 4K, nomes novos certos, 0 crédito e marca de não publicável no roteiro. Mas o true peak do mobile é −0,1 dBTP, 32 fontes de áudio não têm origem documentada e a seção "Entrega" do brief continua vazia. |
| C10 Checklist do brief | 8 | Atende duração, % de gameplay, turno inteiro, variedade, pico, nome e entregáveis. Falha em dois pontos: a escolha do caminho não acontece (30 a 33 s, só hover) e o laço volta do ato 5 para o chefe do ato 1. |
| C11 Continuidade | **6** | Flash de 7 quadros de outra cena em 40,02 a 40,12. Jump cut no mesmo enquadramento em 22,40 e em 54,63. A mesma luta (mago contra o cão de fogo, ato 3) aparece em 0 a 3 e em 40,13 a 42,73. Os chefes regridem de ato (4, 3, 1) e o clímax mostra "ACT 1 floor 8/8". A tela YOUR DECK diz "0 joker" (37,5) logo depois de um combate com JOKERS 3/3 (36,6). |
| C12 Está bom / legal de assistir | 7 | É honesto e claro: dá para entender o jogo. Mas os dois combos do filme (36,6 e 52,2) somem no dissolve, e o combo do ato 2 é fraco (RESISTS, de 200 para 197 de vida). |
| C13 Prende do início ao fim | 7 | A abertura é fraca e silenciosa (0 a 2 s) e o hover longo (9,5 a 15,0) é ponto de abandono. Do Monarca em diante o filme prende. |
| C14 Som | 7 | Loudness certo, sem buracos e pico enfatizado. Mas o true peak do mobile é −0,1, o primeiro segundo está em −27 dBFS RMS e o turno passa 13 s entre −18 e −25 dBFS/s. Há ainda 32 fontes sem origem e o "COMBO!" do jogo soando sobre o troféu (62,5). Ninguém ouviu a mixagem. |
| G1 Laço em ordem e entendível | 7 | A ordem estrada, turno, vitória, espólio, deck, encruzilhada, mais tarde, chefes e golpe final funciona. Mas a escolha do caminho não é feita (nem clique, nem viagem). A avaliação depois da vitória não aparece. O gancho fora de ordem (0 a 3) se repete em 40,13. O clímax volta para o ato 1. |
| G2 Turno inteiro legível | 9 | O turno vai de 9,40 a 22,40 num plano só, sem corte. Mostra a mão, os tooltips ("Deal 8 damage", custo 1), a intenção ⚔5, Play Cards, 16 → 8, o bloqueio 7, End Turn, ENEMY TURN, o ataque absorvido e YOUR TURN em 22,0. Tudo se lê no mobile. Só perde pelo excesso de hover (C5). |
| G3 ≥ 80% gameplay real | 10 | 90,4%. |
| G4 Variedade | 8 | São 5 dos 6 atos (1, 2, 3, 4 e 5), as 3 classes e 3 chefes. Mas a luta do ato 3 aparece duas vezes, e os planos do mago e do ladino (2,6 s cada) mostram as cartas na frente do inimigo. |
| G5 Pico perto de 80% | 8 | Ver C6. |
| G6 Textos aprovados, verdadeiros e sem colisão | 7 | Os 8 textos batem letra por letra com a lista de 01/11 16:39, mas "WISHLIST ON STEAM" não está na lista. "EVERY BOSS / BREAKS THE RULES." não vale para o Rei-Carniça, que é justamente o chefe do clímax. Colisões: "FROST." empilhado sobre o banner "YOUR TURN" do jogo (48,4 a 49,0); "BREAKS" encostado no painel de coringas (46,3); "42 CREATURES." sobre uma criatura escondida (43,5). |
| G7 Entregáveis | 8 | Duração, 1080p, 720p, mobile de 21,6 MB, H.264 e faststart estão certos. O true peak do mobile, −0,1 dBTP, está fora do limite de −1 dBTP usado nos cortes aprovados. |

## Correções exigidas

**Exijo os itens 1 a 11 para a rodada 2. Os itens 12 a 16 devem ser corrigidos ou respondidos com motivo.**

1. **40,02–40,12: flash de 7 quadros.** Uma estrada noturna do ato 2 (topo "10 cards") aparece entre a tela YOUR DECK e o mago. A tomada `gp_spoils` fecha o baralho em ~13,09 s, antes do fim do clipe.
   - **Correção:** `deck10.s0 = 10.05` em vez de 10.20, mantendo 3,00 s, para não mexer no resto da linha do tempo. Depois confira que 37,13 a 37,4 ainda abre na tela do deck.
   - **Alternativa:** encerrar o clipe na fonte 13,05 e segurar o último quadro bom.

2. **36,6–37,13: a recompensa do combo do ato 2 está dentro do dissolve.** "COMBO! Volley +6" e o dano aparecem quando o deck já está entrando. O combo também é fraco: o chefe mostra RESISTS e vai de 200 para 197.
   - **Correção:** recuar o `combo.s0` cerca de 0,8 s, para o banner e o número de dano caírem em 35,8–36,6, e trocar o dissolve de 0,25 s para o deck por corte seco depois do dano.
   - **Melhor ainda:** procurar na `gp_mid` uma janela em que a barra de vida do inimigo caia de forma visível, sem RESISTS.
   - **Se a tomada não tiver essa janela, vai precisar de uma tomada headless nova.** Ato 2, deck de 8 a 10 cartas e coringas, combo de 3 cartas sem resistência, em que a barra perca pelo menos 25% em cerca de 4 s.

3. **54,63: jump cut no mesmo enquadramento.** O filme salta do Rei no trono, com a vida cheia e sem HUD, para o Rei a 21/220 com o herói a 9/70, numa pose diferente. A virada não existe.
   - **Correção:** inserir 1,5 a 2,0 s da luta da `zero_carrion_c10c`, de preferência o Rei batendo e o herói caindo para perto de 9/70 ou a Revoada. Depois disso, a mira do LETHAL.
   - **De onde tirar o tempo:** do hover do item 4. Assim o PEAK continua em cerca de 57,4 s.

4. **9,5–15,0: hover longo** (Defend, Strike, Strike, Defend). A correção não pode criar corte picado no turno.
   - **Correção:** começar o `turno` mais tarde, com `s0 ≈ 10.0–10.5` em vez de 8.4, entrando pela estrada com o dissolve que já existe. O turno continua inteiro e sem corte: mão já na tela, um hover por carta, Play, dano, End Turn, ENEMY TURN e YOUR TURN.
   - **Meta:** 11 s ou menos. Os segundos ganhos vão para os itens 3 e 13.

5. **22,40: jump cut no mesmo enquadramento.** O banner YOUR TURN sai e as duas cartas pulam para "selecionadas" (a fonte salta de 21,4 para 25,4).
   - **Correção:** começar `vitoria` no voo das cartas, com `s0 ≈ 25.9`, para o corte cair em movimento, ou usar um dissolve de 0,2 s. O que não pode é o corte seco entre dois quadros quase iguais.

6. **Clímax no chefe do ato 1 e "EVERY BOSS BREAKS THE RULES." sem prova no Rei.**
   - Os chefes vêm na ordem Monarca (ato 4), Tirano (ato 3) e Rei (ato 1). Em 57,1 s o HUD mostra "ACT 1 floor 8/8" no golpe final.
   - No código, o Rei-Carniça é o único chefe sem `mechanic`: só invoca corvos e se cura.
   - **Correção mínima, só de montagem:** pôr o Tirano antes do Monarca (ato 3 e depois ato 4), para os chefes subirem. Escrever **PERGUNTA** ao Lead e ao Daniel sobre o texto valer para o Rei.
   - **Correção completa, com tomada headless nova:** golpe letal com LETHAL visível no Tirano (correntes) ou no Monarca (geada), herói com pouca vida e o número de dano grande. Essa tomada substitui o Rei no pico e resolve ordem e verdade de uma vez.

7. **49,33–52,83: Tirano.** A regra das correntes não se lê: "Half strike / Chain snapped! +1 damage" fica atrás das cartas jogadas (51,6). E o "COMBO! Volley +6 Pair +4" aparece em 52,2 e é cortado pelo dissolve.
   - **Correção:** escolher na `zero_tyrant` uma janela em que uma corrente se parta com a mensagem livre, antes de as cartas cobrirem o centro.
   - Encerrar o clipe antes do banner de combo (por volta de 52,1) ou deixar o banner inteiro antes do dissolve.

8. **43,5: "42 CREATURES." sobre um inimigo coberto por 3 cartas.** Em 41,5, "6 ACTS." tem o mesmo problema com o cão de fogo.
   - **Correção:** recuar o `s0` de `ladino_a5` e o de `mago_a3` para o momento antes de jogar as cartas, com a criatura, o nome e a intenção visíveis. Plano da criatura, não das cartas.

9. **0–3,0: abertura fraca e repetida.**
   - É a mesma luta (`gp_mage_a3`) que volta em 40,13.
   - A música está a −42/−38 dBFS nos dois primeiros segundos, porque a faixa começa na intro.
   - **Correção:** abrir com uma janela de outra tomada que não se repita, por exemplo as cartas virando gelo no Monarca ou uma corrente partindo no Tirano. Outra saída é tirar o gancho e abrir direto na escolha de classe.
   - Testar `MUSIC_IN` com um deslocamento que ponha energia já no quadro 0.

10. **48,4–49,0: "FROST." empilhado em cima do banner "YOUR TURN" do jogo.**
    - **Correção:** fazer o FROST. entrar quando o banner sai (≈ 49,0) e alongar o `monarca` em ~0,4 s, para as cartas de gelo aparecerem com o texto e sem o banner.
    - De quebra, afastar "BREAKS THE RULES." do painel de coringas (46,3): fonte 52 ou y=160 com margem.

11. **Mobile com true peak de −0,1 dBTP.**
    - **Correção:** na passada 2 do mobile, passar o áudio por um limitador para −1,5 dBTP antes do AAC 128k, por exemplo `alimiter`, ou `loudnorm` com TP=−1.5 e I=−14.
    - Medir de novo os três arquivos.

12. **62,5–63,0: o banner "COMBO!" do jogo aparece sobre o troféu "Carrion Crown"** depois que a luta acabou. Confunde quem nunca viu o jogo.
    - **Correção:** encerrar `rei_letal` em ~62,4 e começar o logo 0,6 s antes. Ou cortar o troféu antes do banner.

13. **30,0–33,3: a escolha do caminho não acontece.** Há só hover em Rest, Event e Battle, e depois o filme corta para o ato 2.
    - **Correção:** alongar `encruzilhada` em ~1 s, com o clique em Battle e a transição do caminho, se a `gp_fork` tiver isso.
    - **Se não tiver, vai precisar de uma tomada headless nova:** hover em 2 caminhos, clique em um e a viagem até o próximo encontro, em cerca de 4 s.

14. **Áudio com origem não documentada:** `sword-sound-260274.mp3` (9 usos), `clickselect2-92097.mp3` (6), `punching-light-armour-87442.mp3` (6), `hoverCard.wav` (9) e `deckStart.mp3` (2).
    - Documentar a origem e a licença na seção Entrega ou trocar os arquivos. A marca de não publicável continua de qualquer forma.

15. **"WISHLIST ON STEAM"** não está na lista de 01/11 16:39. Confirmar que vale por ter sido usado nos cortes aprovados, ou marcar ⚠️ para o Daniel.

16. **`roteiro.md` diverge do filme.**
    - Diz "Elite, Battle, Event", mas a tela mostra "Rest, Battle, Event" (33,0).
    - Cita "o diário da jornada", que não está no filme.
    - Diz "deck de 10 cartas e coringas", mas a tela YOUR DECK em 37,5 mostra "0 joker".
    - Corrigir o roteiro ou o filme e preencher a seção Entrega do brief.

## O que está bom (não mexer)

- O turno inteiro sem corte (9,4–22,4) é a melhor coisa do filme e cumpre G2.
- O espólio "Spoils of Battle" com o tooltip do Taunt (26,5) e a sequência 2 cartas → 3 cartas → 10 cartas contam bem o deck crescendo.
- O Monarca com as cartas virando gelo (48,5) e o "21/21 LETHAL" com o herói a 9/70 (57,1) leem-se até no mobile.
- 90,4% de gameplay, −14,1 LUFS, nenhum buraco de som, música e golpe casando a 0,02 s (57,34 contra 57,36), fecho limpo.
