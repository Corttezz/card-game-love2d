---
name: trailer_capture
description: Recording the real game frame by frame for the trailer and store (tools/trailer_record.lua) and editing it (tools/trailer_build.py) — how it works, how to film a new shot, and the four traps that cost time (CRT, virtual UI scale, clock, a fight left mid-turn)
type: reference
---

# Trailer and store capture (Oct/2026)

The trailer, GIFs and screenshots come from the REAL game, recorded offline at a steady 30 fps.
There is no screen capture and no real time: the tool steps the game frame by frame and saves each one.

## How to record

```bash
cd <checkout>
CARDGAME_HEADLESS=1 CARDGAME_IDENTITY=card-game-trailer \
  lovec . test_one trailer_record intro,menu,act1_mage,reward
```

- Frames go to `%APPDATA%/LOVE/card-game-trailer/trailer/<shot>/00001.tga…` (1920x1080).
- The sounds the game played are logged in `trailer/audio.jsonl`: shot, frame, code, file path, volume, pitch.
- The edit rebuilds the audio from that log, so it stays in sync without capturing real audio.
- `TRAILER_SIZE=WxH` changes the resolution. `TRAILER_LOCALE` sets the language (default `en`). `TRAILER_TOASTS=1` shows achievement toasts, which are off by default because they clutter the shot.
- Speed: about 25 to 30 frames per second of real time at 1080p. A 50 s shot takes about 1 min. One lovec at a time (see one-lovec-at-a-time).
- The save is isolated (`card-game-trailer`). The cheat runs `isolate=false` because the identity is already isolated.

## How it works

1. **Boot:**
   - `love.window.setMode` at the target size, off screen (`CARDGAME_HEADLESS`), followed by `HW.hide()`.
   - Then `love.load({})` is called again, which boots the normal game the same way `test_cheat_mode` does.
   - CheatMode is turned on, with its panel and `CheatMode.draw` set to no-op.
2. **Each frame:** `love.update(1/30)`, then `love.draw()`, then `captureScreenshot` (TGA), then `present`.
3. **Clock:** `love.timer.getTime` returns the SIMULATED time. Without this, shaders and animations driven by `getTime` run at the speed of the real clock while the capture runs at another speed.
4. **Mouse:** `love.mouse.getPosition` returns the script's virtual cursor. Movements also call `love.mousemoved`. The cursor is drawn by the game itself (`CursorManager`), so it shows up in the video.
5. **Shots:** each shot is a function in `SHOTS` (intro, menu, classsel, act1_mage, reward, hand_hover, fork, journal, montage, boss_carrion, bosses, shop, victory, collection).
6. **Builds:** `BUILDS` sets the deck and jokers for the trailer (the mage is the most visual, with fire, lightning and orbs), plus 5 mana and god mode.
7. **Forcing an enemy:** `forceEnemy(id)` wraps `EnemyRoster.pick`.

## The 4 traps (each one cost a round)

1. **The CRT bends the input.** The game turns the physical mouse into content coordinates with `CRTShader.screenToContent`. To aim at a point, invert it numerically (`toScreen`: fixed point, `p += alvo - screenToContent(p)`, which converges in about 5 iterations).
2. **The UI lives in VIRTUAL space** (`UiScale`, k = 1.5 at 1080p). Hand cards, buttons, the menu, the shop and class selection are in virtual coordinates: multiply by `UiScale.k()` BEFORE inverting the CRT (`moveToContent`). The world (`WorldRoad`, fork marks) is drawn outside the scale: use `moveToReal` with no k.
3. **Card hover** uses the card's `layoutX/layoutY` (top-left corner) times its size `image * targetScale`. Center = x + w/2.
4. **Never leave a fight halfway.** Calling `goToAct`/`jumpTo` with a fight still on the enemy turn leaves `combatReady(true)` false forever, and the next shot waits out its full timeout (50 s of a frozen screen). Every shot ends with `closeBattle()`, which runs `winInstant` after the player turn and waits for the cash out.

## How to review

Build contact sheets (one frame per second) with a small PIL script before using a shot. The ffmpeg `drawtext` filter crashes on this machine because fontconfig is missing.

Choosing enemies for the video: what reads best on screen (`scratchpad` sheet of 2026-10-20) per act:
- Act 1: scarecrow, reaper, and the carrion king (who has a cinematic).
- Act 2: gargoyle, griffin, lich.
- Act 3: hellhound.
- Act 4: ice wyrm and the monarch.
- Act 5: spore mother.
- Act 6: dullahan, fallen angel, and the eclipse queen.

In the road scene the enemy takes up about 15% of the height: in the edit it gets a 1.3 to 1.5x crop.

## Licensing

- The ACE-Step boss tracks (`boss-carrion_king/tower_lich/winter_monarch/abyss_tyrant.mp3`) are local generations and can be used commercially.
- The act music and the SFX come from the ElevenLabs free plan, which does NOT allow commercial use.
- A published trailer can only go out after the license is sorted (see known_gaps).

## Lessons from 20/Oct, second round (owner feedback on v3)

1. **Record at 1920x1080, never at 4K.** Scanlines, the phosphor grid and the CRT aberration are drawn in SCREEN pixels. Captured in 4K and scaled down, they average out and vanish, and the owner reads that as "the screen effects disappeared". The game's identity is the CRT. Zoom in the edit at most about 1.3x.
2. **Record the CURRENT code.** v3 came out of a branch based on a commit from days earlier, with older grass, tree bases and lighting. The owner saw it immediately ("the grass doesn't even seem fully rendered"). Rebase the trailer branch onto `main` before recording, and confirm `main` has no uncommitted changes.
3. **No game TV frame:** `TRAILER_NOBEZEL=1` loads `crt.glsl` with `BEZEL_PX = 0.0` and the cabinet branch switched off, by substitution in `love.graphics.newShader`, so the game is untouched. All the effects stay (curvature, scanlines, aberration, glitches). The trailer frame is the editor's (`build/trailer/brand/tv_frame.png`).
4. **Top bar off:** `TRAILER_NOTOPBAR=1`. World only (no hand or HUD): `GameplayScene.WORLD_ONLY`. Switch it on only AFTER the crossroads pick: the fork marks are part of what the scene draws, and with world-only on before the pick, the pick never happens.
5. **Walking without a monster:** the rest node does not travel along the road (it opens the campfire straight away). Use a battle node with `EnemyRenderer.draw` and `getEncounterBillboard` stubbed out during the shot.
6. **Higgsfield:** download from the CDN URL (1280x720, Veo 3.1). Do NOT re-pixelize to 400x225: the owner saw the quality drop. Use the original with a lanczos upscale to 1080.
7. **Game sound in the edit:** block coins, gold, buttons, menus, purchases and achievements (`SFX_BLOCK` in `trailer_v3.py`); give each segment a `sfx_allow`. Ambient sound (rain, frogs, wind) is the star of the calm stretch.
8. **Only assets in use** (see [[only-in-use-assets]] in the session memory): `assets/sprites/scenes/` has legacy scenes.

## Round three (21/Oct, v6): what settled the quality problem

- **Grass at 4K comes out sparse.** The GrassField density is calculated per screen pixel, so a 4K capture makes the tufts proportionally smaller and the scenery looks bare. The owner spotted it right away. Record at **1920x1080** (identical to what the owner sees when playing), with the game's own bezel (do not use `TRAILER_NOBEZEL` again), and export 4K with **nearest neighbour 2x** (`upscale4k` in the cut). That keeps the CRT and the grass identical to the game and leaves the pixels sharp.
- **Wait for `WorldRoad.isPrewarmed(WorldRoad._biomeIndex)`** after `goToAct` before recording any act.
- **Night:** `TRAILER_NIGHT=0.85`. Full night (1.0) flattens the grass and the owner felt the shadows were missing.
- **Fork without labels:** `WorldRoad.hideForkLabels = true` (a switch in the game, used only by the recorder).
- **Transitions:** `tr = {type = dissolve|flash|glitch|zoom, d}` per segment, plus beat punches (`punches`) in `trailer_v3.py`. The owner rejected dry cuts.
- **Music:** the owner prefers T4 (ACE-Step, `build/trailer/music/trailer_T4.wav`, 100 BPM; beats at 4.77 + 0.6k of the track; drop at 59.91). Do NOT use the game's music in the trailer (tested in v5 and rejected). Cut on the beat.
- The final boss (Eclipse Queen) never appears in the trailer.

## Round four (21/Oct, v7): the owner's point-by-point review of v6

Design in `docs/steam/trailer-v7-design.md`. What changed in the tools:

- **The bezel is sacred.** Any whole-frame zoom (punches, the `zoom` transition) cut the game's CRT frame and the owner saw it at once. `tools/trailer_bezel.py` builds `build/trailer/brand/bezel_mask.png` + `bezel_ring.png` from pixels that are identical across six very different frames; `keep_bezel()` in `trailer_v3.py` pastes the ring back after every effect (`"bezel": True` in the cut, `bezel=False` on the TV-off `poweron` shot). The 4K Higgsfield halls go under the same ring, so the TV never disappears.
- **Impact inside the screen, not outside:** `hits` (times from the audio log) do a short brightness pulse + 5 px shake (`hit_fx`), `punch` is 0.03 at most. No more outer zoom.
- **Text in-world:** overlay kind `rune` (noise-threshold dissolve, chroma shift, embers) over the footage. Black quote cards and all PLACEHOLDER copy are gone; copy is the game's promise.
- **Beat grid from the log:** the cut reads `audio.jsonl` (`events()`/`first()`/`impacts()`) to anchor segments on `buttonClick`, `castleGateOpen`, `bossRevealSting`, and the music offset is derived from the plan (`OFFSET = DROP - plan_t(REVEAL)`), so the drop lands on the boss name whatever the edit before it. Combat speed in the recorder (`CombatBeats.speed`, a real game option: `0.72` for the deck block, `0.54` for the boss) makes impacts land ~1 beat apart. Note: `speed` MULTIPLIES the holds, so < 1 is faster.
- **One music, no stitch:** T4 plays whole from offset ~18.6 s; its silence covers the door, the drop is the reveal, and its natural end (69.5 s) is the last blow. The owner called the v6 switch to the T1 tail "quebrada".
- **No death:** the boss shot `boss5` records the entrance and two fast turns, never the kill. Jokers are objects (Rune of Power, Sage's Gem, Winter Aegis): the owner rejected the face jokers (Eclipse Halo, Blade Rain, Vampire Lord). The arsenal is six object cards via `TRAILER_INSPECT`; the Seer's Reliquary pack and the collection grid are out.

## Round five (25/Oct, v8): regravacao do jogo atual e corte nos graves medidos

Design em `docs/steam/trailer-v8-design.md`. O que mudou:

- **Grave medido, nao grade.** `tools/trailer_beats.py` roda o detector do salao reativo (`music_cues.py`, banda 20 a 150 Hz) na `trailer_T4.wav` e grava `build/trailer/music/trailer_T4_beats.json`. Os graves da T4 vem em grupos (34,18 / 38,62 / 43,42 / 48,03 / 52,83 e, depois do drop 2, 61,20 / 62,11 / 64,80 / 66,00 / 66,91 / 68,17), com dois drops (33,60 e 59,94). A grade de 0,6 s do v7 era a pulsacao, nao o grave: por isso os saloes cairam "desalinhados". No cut v8 (`tools/trailer_v8_cut.py`) cada corte e `onset(p)` do JSON, o segmento e definido em TEMPO DA FAIXA (`add(src, p_from, p_to)`), e os blocos com acontecimento (entrada, clique, portao, golpe) sao ancorados por quadro do log (`anchored(src, p_from, p_to, f_anchor, p_anchor)`). Conferencia objetiva: rodar o detector no audio do mp4 final e comparar com os inicios dos trechos (todos os cortes secos ficaram a <= 0,02 s de um grave).
- **Musica so depois da TV.** `poweron` 30 a 210 sem musica (som da TV + ambiente); a T4 entra em t = 3,0 no segundo 16,0 da faixa, com fade de 0,6 s, sobre a continuacao do mesmo take. O drop 1 (33,60) e o primeiro corte de entrada, o drop 2 (59,94) e o nome do chefe, o fim (68,2) e o ultimo golpe.
- **Entradas desde o quadro 0.** Take `entrances` (so o mundo, `worldOnly`, marcas `travel/handoff/arrived` no `audio.jsonl` via `logAudio("mark", ...)`; os beats do motor viram sons `entrance_<id>_<beat>` e `sting_elite/miniboss_entrance`). 12 criaturas gravadas; no corte: grifo (relampago no corte, mergulho, pouso), anjo caido (`start` + 2,55 s = pouso no grave 45,74), serpente de gelo (`rise` 0,4 s depois do corte). O dono NAO quer vender "cada inimigo tem entrada" como feature: as entradas aparecem, o texto em cima e outro.
- **Ordem final (revisao do dono, 26/Out):** cartas logo depois do castelo (o bloco `deck8` em 19,5 a 29,17 da faixa comeca na mao sendo dada, JOGAR no grave 23,99; acabar ANTES do quadro 1146, onde um tooltip de carta abre), duas encruzilhadas, o DROP 1 (33,60) cai nos 5 saloes do Higgsfield (um por grave: 33,60 / 34,61 / 35,24 / 36,67 / 38,62, nunca deixar sala de fora), entradas, duas telas pretas com frase entre aspas sem autor (`quote` do editor; frases do proprio jogo, nada de depoimento inventado), porta, nome no drop 2, luta sem corte ate o fim.
- **O som da porta sumia desde o v5:** `sfx_allow` do chefe procurava `gate` minusculo e o codigo e `castleGateOpen`; o filtro de regex e case-sensitive. Conferir som "ausente" sempre por correlacao do arquivo com o mp4 final (script em `docs/steam/trailer-v8-design.md`), nao por leitura do cut.
- **Cartas com o ladino, chefe com o guerreiro** (dono: "nao sei se e bom pegar de mago"). `deck8` grava a VIAGEM (entrada do bruto do fosso) e 2 turnos; o clique cai no grave 48,03 e a velocidade do trecho e derivada do primeiro golpe (`swordSound`/`impact*`/`armorSound` contam como golpe, `HIT_RX`) para 48,57. `boss8` = porta + entrada + 2 turnos a 0,54; a luta do corte e o turno 1 (3 golpes em 66,00 / 66,91 / 68,17).
- **Porta.** `castleGateOpen` no grave 53,91 (+7 dB, `sfx` 1,35), a entrada do rei a 1,247x para o sting cair no drop 2 (7,52 s de jogo em 6,03 s). A musica ja esta no trecho quieto da faixa (54 a 60) e ainda leva -7 dB do portao ao nome.
- **Dica "Skip ENTER" fora do trailer:** `BossCinematic.hideSkipHint` (ligado por `moodOn()` no gravador, como `WorldRoad.hideForkLabels`).
- **Logo com som:** vortex no anel, 8 `joker-tick` com pitch subindo nos raios (1,34 + 0,125k), electric na carga, impacto no flash (2,62), `menu-hover` por letra (3,02 + 0,075i), forge-reveal na varredura (4,15), selo no WISHLIST (4,30), chimes nos brilhos. Tempos vem das constantes `T_*` de `tools/trailer_brand.py`.
- **Pulsos de brilho** (`hits`) so em graves com power >= 0,8 e intervalo >= 0,34 s: no maximo 2 por segundo.
- **Revisao:** `python tools/trailer_review.py <shot:nome|mp4> t0 t1 passo [colunas]` gera folhas de contato com tempo e quadro em `build/trailer/review/`; olhar cada take ANTES de ancorar (o quadro 0 de toda viagem e um clarao branco do converge da encruzilhada; a encruzilhada do ato 4 nasce num clarao, por isso `fork_a4` entra no quadro 150).
