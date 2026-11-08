# Handoff: frente merge-suite (PRONTA, 30/Out/2026)

## Objetivo

Trazer a `main` para a `steam-store-v2` com a suíte completa verde. O merge anterior tinha sido abortado com a suíte em 167 PASS / 4 FAIL / 1 CRASH.

## Resultado

- **`steam-store-v2`:** dois merges normais da `main`, `11b60723` e depois `82aa9be9`. Não houve rebase nem force. Os dois rodaram a suíte completa pelo `suite_lock.sh`, headless, um `lovec` por vez: **172 PASS / 0 FAIL / 0 CRASH**.
- **`main`:** a última suíte deu **172 PASS / 0 FAIL / 0 CRASH**, com a mesma identidade de save que antes falhava.
- **PNGs de prévia:** as suítes reescreveram os de `tools/preview_out/audio_fluxo/`. Foram restaurados nas duas pastas.

## Causas e correções

As correções foram feitas na `main` e entraram na branch por merge. Os defeitos não eram da branch: a `steam-store-v2` só acrescenta material de loja e trailer.

| Suíte | Causa | Correção |
|---|---|---|
| `test_scene_continuity` (CRASH) | A cópia de frente das âncoras que atravessam a estrada (straddle) não tem `name`, e o gancho do teste lia `p.name`. | O nome passa a ser resolvido como no `EE.drawProp` (`p.front and p.ref or p`). |
| `test_scene_continuity` (FAIL intermitente) | O `Rng` da corrida não era semeado, então o lado de entrada do inimigo mudava a cada execução. O detector de salto da âncora usava só o passo anterior e marcava como salto a saída "como árvore", que é aprovada. | O teste semeia o `Rng` com a seed da cena. O detector passa a comparar o passo anterior e o seguinte, igual ao do corpo. |
| Defeito real achado pelo teste | O voador (`dusk_shade`) balança pelo relógio na estrada e pela fase da batida de asa na luta. A troca era instantânea, e a sombra saltava de 6 a 12 px no fim da chegada. | O balanço cruza de um para o outro em 0,6 s (`EnemyRenderer.FLAP_BLEND`). Registrado em `memory/enemy_pose_and_scene_anchor.md`. |
| `test_landmark_fx` (FAIL) | A trava ainda exigia o disco de contato do morro, removido de propósito em `a51ad61f` porque fazia uma faixa escura no fim da estrada. | A trava passa a exigir que ele não exista. Castelo, arte-assinatura e moldura do CRT não mudaram. |
| `test_immunities` (ordem) | O `ResistFx.log` é um anel de 32. Cheio por suítes anteriores, a janela de leitura do teste ficava vazia. O filtro de 0,22 s também podia engolir o IMUNE. | `ResistFx.reset()`, chamado pelo teste antes de medir. |
| `test_enemy_life` (ordem) | A poeira ambiente do inimigo era sorteada dentro do `draw`, com 8% por chamada e o RNG global. Dois desenhos iguais podiam sair diferentes, e a taxa dependia do fps. | O sorteio foi para o `update`, por `dt`, com a mesma taxa média de 60 fps. O `draw` só marca a origem. |
| `test_cheat_mode` (ordem) | O `UnlockShowcase` abria no menu com revelações deixadas na fila por suítes anteriores. O teste começava a corrida por baixo dele, o overlay congelava o combate e a morte ficava presa na fila de beats. O diagnóstico novo do teste mostrou `foco=unlockShowcase`. | O teste esvazia a fila de revelações antes do `love.load`, e a mensagem de falha mostra o estado. |
| `test_no_comments_no_prints` (só na pasta da `main`) | Duas ferramentas soltas da frente `estrada-variantes`, que nunca entraram no git. | Movidas com o mesmo hash para `E:\dev\projects\_parking\card-game\`. Detalhes em `docs/handoff/estrada-variantes.md`. |

## Commits

| Commit | Onde | O quê |
|---|---|---|
| `0fb01cea` | `main` | Suíte sem dependência de ordem: IMUNE, poeira do inimigo, âncora de frente, sombra do voador e trava do castelo |
| `c3df7fa4` | `main` | Handoff das variantes da estrada (ferramentas estacionadas) |
| `36f0fde4` | `main` | `test_cheat_mode`: fila de revelações vazia antes do boot |
| `11b60723` | `steam-store-v2` | Merge da `main` |
| `82aa9be9` | `steam-store-v2` | Merge da `main` (traz `c3df7fa4` e `36f0fde4`) |

Nada foi enviado para o remoto (sem push), e não houve Steam nem depot.

## O que fica para depois

- `test_scene_continuity` ainda lê `love.timer.getTime()` real no balanço dos voadores. Hoje isso só muda a amplitude de um quadro, sem efeito no veredito. Se voltar a variar, o relógio do teste é o próximo suspeito.
- **Próximo passo do projeto:** o Daniel revisa a `steam-store-v2` (página da loja v2 e trailers kinetic) e decide o merge dela na `main`.
