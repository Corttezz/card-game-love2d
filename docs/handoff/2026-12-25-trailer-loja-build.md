# Tarefa: trailer, prints da loja e build da Steam com a cena nova (25/12/2026)

Pedido do Daniel: a cena nova dos 6 atos está pronta e na `main`. Agora o trailer, os prints da loja, as artes da loja e o build precisam mostrar o jogo novo.

## 1. Ler primeiro (caminhos completos)
1. `E:\dev\projects\card-game-steam1899\docs\handoff\2026-12-25-cena-nova.md`: o que mudou na cena
2. `E:\dev\projects\card-game-steam1899\memory\cena_v2_revisao.md`: o que já foi conferido em cada ato
3. `E:\dev\projects\card-game-steam1899\steam\store\README.md`: tamanhos e campos do Steamworks
4. `E:\dev\projects\card-game-steam1899\memory\release_pipeline.md`: como o build funciona
5. `E:\dev\projects\card-game-steam1899\steam\store\trailer-loja-e-clipes-plano.md`: plano de um trailer de loja de 40 s e 12 clipes
6. `git show origin/runemoire-trailer:memory/trailer_capture.md`: como gravar o jogo e os erros já cometidos (só existe nas branches de trailer)

## 2. Onde está cada coisa
| O quê | Caminho |
|---|---|
| Repositório, branch `main` | `E:\dev\projects\card-game-love2d` |
| Worktree onde a cena foi feita, branch `steam-1899` | `E:\dev\projects\card-game-steam1899` |
| Jogar com atalhos (F10 chefe, Ctrl+1..6 ato) | `E:\dev\projects\card-game-steam1899\jogar_cena_nova.bat` |
| Prints da loja em inglês | `E:\dev\projects\card-game-steam1899\steam\store\screenshots\en` |
| Prints da loja em português | `E:\dev\projects\card-game-steam1899\steam\store\screenshots\pt_BR` |
| Capas, hero, logo e ícone | `E:\dev\projects\card-game-steam1899\steam\store` |
| Script dos prints e das capas | `E:\dev\projects\card-game-steam1899\tools\store_art.py` |
| Script do build | `E:\dev\projects\card-game-steam1899\tools\build_release.py` |
| Build antigo (0.9.3, 20/12, sem a cena nova) | `E:\dev\projects\card-game-steam1899\build\release\0.9.3` |
| Conteúdo que vai para a Steam | `E:\dev\projects\card-game-steam1899\build\steam\windows\content` |
| Script de envio (app 5930360, depot 5930361) | `E:\dev\projects\card-game-steam1899\steam\app_build_5930360.vdf` |
| DLLs da Steam (fora do git) | `E:\dev\projects\card-game-steam1899\vendor\steam` |
| rcedit, ícone do .exe (fora do git) | `E:\dev\projects\card-game-love2d\tools\vendor\rcedit-x64.exe` |
| Último trailer achado em vídeo (c14 v8, 1280x720, 60 fps, 85,6 s) | `E:\dev\projects\runemoire-site\public\media\runemoire-trailer-c14v8.mp4` |
| Site, que também usa o trailer | `E:\dev\projects\runemoire-site` (`tools\build.mjs`, `tools\page.mjs`, `tools\transcode.sh`) |

## 3. Preparar
- Crie uma branch e um worktree próprios a partir de `origin/main`. Não trabalhe na pasta da `main`: ela tem arquivos não commitados de outra frente.
- Os prints regravam arquivos rastreados e o build exige a árvore limpa: faça commit antes do build.
- `vendor\steam` não vem com o worktree: copie de `E:\dev\projects\card-game-steam1899\vendor\steam`.

## 4. Trailer
O corte mais recente é o **c14 v9b** (16:9) e o **v9c** (vertical), de 29 e 30/11/2026. Ele está dividido em duas branches:

| Branch | O que tem |
|---|---|
| `origin/trailer-c14` | o **gravador completo** (`tools/trailer_record.lua` com as cenas `c14_*` e `gp_*`) |
| `origin/runemoire-trailer` | a **montagem**: `tools/trailer_c14v9b_cut.py`, `tools/trailer_v3.py`, `tools/render_c14.py`, `tools/trailer_c14_vertical.py`, `tools/check_vertical.py`, `tools/trailer_beats.py`, `tools/trailer_brand.py` |

O gravador da `runemoire-trailer` é mais antigo e **não** tem as cenas do c14.

Cenas que a montagem usa: `c14_intro_a1`, `c14_intro_a2`, `c14_intro_a4`, `c14_intro_a6`, `c14_carrion`, `c14_lich`, `c14_maiden`, `gp_ram_cultist`, `gp_monarch` e as entradas `spore_mother`, `ice_wyrm`, `storm_griffin`, `fallen_angel`. Confira a lista no próprio `trailer_c14v9b_cut.py`.

**Não achei neste PC** (procurei em pastas de projeto, backups e downloads, sem varrer o disco inteiro):
- as gravações `%APPDATA%\LOVE\card-game-trailer-c14`;
- a pasta `E:\dev\projects\card-game-trailer`, com `build\trailer` (masters, marca e batidas medidas).

Então é preciso regravar tudo, o que a cena nova já exigia, e refazer os insumos:
- **Música:** `audio\music\boss-eclipse_queen.mp3` está no repositório. Copie para `build\trailer\music\` e gere as batidas com `tools/trailer_beats.py`. Confira que os tempos batem com os cortes do `trailer_c14v9b_cut.py`.
- **Marca e logo** (`build\trailer\brand` e `build\trailer\brand_runemoire`): `tools/trailer_brand.py`. Se algum arquivo não puder ser refeito, pergunte ao Daniel se há cópia em outra máquina.

Passos:
1. Leve o gravador e as ferramentas de montagem para a sua branch. As duas branches estão bem atrás da `main` e mexem em arquivos do jogo: em `src/` e `engine/` a versão da `main` vale, e só entram os ganchos de que o gravador precisa. Um merge sem conflito não prova que ficou certo.
2. Grave uma cena curta e confira que é a cena nova antes de gravar o resto. Grave em 1920x1080, nunca em 4K (a grama sai rala e o efeito de TV some).
3. Regrave tudo, monte, renderize com `tools/render_c14.py` e faça a versão vertical.
4. Compare com o c14 v8 lado a lado: ritmo e cortes ficam; muda o cenário. A v9 e a v9b só mudaram o áudio em relação à v8.
5. Atualize o site só depois de o Daniel aprovar o vídeo.

Regras já dadas pelo Daniel para o trailer: a Rainha do Eclipse nunca aparece; a moldura de TV do jogo fica; menos gameplay parado e mais animação; sem cara de IA; nada de cenário que não existe mais no jogo. O áudio está licenciado (10/11/2026): ignore os avisos antigos de "não publicável".

## 5. Prints e artes da loja
```
python tools/store_art.py capture   # fundos das capas, com o mundo do jogo
python tools/store_art.py build     # capas, hero, logo e ícone
python tools/store_art.py shots     # 9 prints em inglês e 9 em português
python tools/store_art.py sheet     # folha de conferência: steam\store\_contact_sheet.png
```
- O cenário novo deve aparecer em `03_road_battle`, `06_road_fork` e nas capas: confira. Refaça também os demais prints, para tudo sair da mesma versão.
- Hoje só há um print de batalha na estrada e um de encruzilhada. Vale propor mais atos e a chegada ao castelo, que é onde a cena nova mais aparece. Use só imagem real do jogo.
- Confira cada imagem em tamanho real. Compare as capas novas com as atuais antes de trocar.

## 6. Build
O build 0.9.3 é anterior à cena nova. Suba a versão em `src/core/Config.lua` (`Config.VERSION`, por exemplo 0.9.4) e em `Desc` no `steam/app_build_5930360.vdf`. Depois, no PowerShell:
```
$env:RCEDIT = "E:\dev\projects\card-game-love2d\tools\vendor\rcedit-x64.exe"
python tools/build_release.py --bytecode --known-fail "test_bestiary_lore,test_fork_flow,test_loja_base,test_no_comments_no_prints,test_scene_continuity,test_sky_strip,test_castle_light,test_perf_budget"
```
- As seis primeiras falhas da lista já eram toleradas no build 0.9.3. `test_castle_light` e `test_perf_budget` entram porque falham só dentro da suíte: rode cada uma sozinha (`love . test_one test_castle_light`) e exija que passe.
- `test_enemy_stage` falha às vezes, conforme a carta sorteada (explicação no documento da cena). Se cair nela, rode de novo.
- Qualquer outra falha é nova e precisa ser corrigida, não acrescentada à lista.
- Não rode o build junto com gravação ou outra suíte: o PC fica sem folga.
- Abra o `Runemoire.exe` gerado e jogue os 6 atos, incluindo a caminhada até o castelo e a porta abrindo.
- Meça os quadros por segundo na viagem com o PC livre. **Os 60 fps ainda não foram confirmados** e convém saber disso antes de publicar.

## 7. Envio para a Steam: só o Daniel
Deixe tudo pronto e pare aqui. Login, envio e publicação são do Daniel.
```
steamcmd +login <conta> +run_app_build "<seu worktree>\steam\app_build_5930360.vdf" +quit
```
- O arquivo está com `"Preview" "1"`: só simula. Para enviar de verdade, trocar para `"0"`.
- `"SetLive" ""` significa que o build sobe sem publicar; a publicação é na página de Builds.
- `steamcmd` não estava no PATH deste PC.
- Trailer, prints e capas são enviados à mão na página da loja no Steamworks.

## 8. Regras
- Commits em nome de Daniel Cortez, sem `Co-Authored-By` e sem menção a IA.
- Nada publicado sem o OK dele: Steam, site e redes.
- Nada de gasto com serviço pago sem perguntar.
- Uma captura do jogo por vez, sem janela visível (`CARDGAME_HEADLESS=1`) e com `CARDGAME_IDENTITY` próprio, para não tocar no save dele.
- Não recolocar postes na caminhada final até a porta do castelo.

## 9. Pronto quando
- [ ] trailer 16:9 em 1080p e versão vertical, todos os planos com a cena nova
- [ ] 9 prints em inglês e 9 em português, mais a proposta de prints extras
- [ ] capas e hero refeitos e comparados com os atuais
- [ ] build novo com teste do executável ok, jogado nos 6 atos, com fps medido
- [ ] resumo ao Daniel com caminhos completos dos arquivos e o que falta ele fazer na Steam
