---
name: luz-dos-corpos
description: Relevo e sombra dos inimigos, objetos e chefes conforme a luz de cada lugar, mais a curvatura do chão. Padrão do jogo desde 31/12/2026.
type: project
---

# Luz dos corpos e curvatura

**Estado:** padrão do jogo desde 31/12/2026, pedido do Daniel ("ser parte do jogo real mesmo"). `CORPO_LUZ=0` desliga só isto; `CENA_V2=0` desliga junto com a cena nova.

**Origem:** "o inimigo parece uma colagem". Pedidos seguintes: a luz refletir até na sombra, sombra natural, repassar para os outros elementos, nada de sombra no pé de quem voa, sombra saindo da base, curvatura também no mato.

## Onde mexer
| Assunto | Arquivo |
|---|---|
| Relevo, sombras projetadas, pés, brasa | `engine/BodyLight.lua` |
| Força por ato, por tipo de objeto e por salão | `src/data/body_light.lua` |
| Queda de luz do chão até o horizonte | `engine/Curvature.lua`, valores em `src/data/curvature.lua` |
| Sombra de poste em objeto, reforço dos baixos | `engine/ShadowEngine.lua` (`lamps`, `lowK`) |
| Máscara de objetos para a sombra subir neles, borda sem vazar luz do chão | `engine/SceneLight.lua` (`objects`, `owned`) |
| Entrada do golem em pedras, objetos de entrada | `src/ui/EnemyEntrance.lua` |

## Regras aprendidas
- As lâmpadas do corpo são as do quadro ANTERIOR (`BodyLight.remember`).
- Quem está no ar não tem sombra de contato: `groundY` é o chão de verdade, `touch` cai com a altura. Empoleirado (`perched`) só escurece a pedra.
- Cada pé tem a própria sombra (`feet`): espelhar o corpo pelo pé mais baixo deixa as patas de trás flutuando.
- A máscara de luz de árvore usa o quadro MOSTRADO (`PropCut.shown`), nunca a imagem parada: senão a ponta que balança recebe a luz da estrada.
- Poste atrás da crista não ilumina o chão do lado de cá (`WorldRoad.CREST_REL` em `scene_v2.lua`).
- Sombra de pedra e tufo fica presa à pegada (`test_world_shadows`); só os objetos de entrada são alongados.
- `test_perf_budget`: 592 a 599 de 600 chamadas de desenho (o número oscila). Árvore só ganha relevo a partir de 300 px por isso; efeito novo exige cortar outro.
- Marco (loja, descanso) é desenhado por DOIS caminhos: encruzilhada e estrada. O relevo tem que estar nos dois, senão a casa muda de cor de uma vez na troca (`test_fork_sequence`).
- Teste que compara luz ligada e desligada precisa de 2 quadros por medida (lâmpadas do quadro anterior).
- `GrassField.draw` está no teto de 60 upvalues: ligar coisa nova por campo de `GrassField`.

## Comandos
- `python tools/inimigos_luz.py [ato|chefe|giro] [1..6]` gera as folhas em `tools/preview_out/inimigos_luz/` (fora do git, pesam 78 MB).
- `lovec . test_one shot_entrada_perto id1,id2` com `PERTO_DE`, `PERTO_ATE`, `PERTO_ALTO=1`.
- `IDEIA_POSTE_CURVA=1 lovec . test_one shot_fork_ideias` leva um poste através da curva.

## Não conferido
Sombra dos pés durante ataque e morte; veneno e queimadura; PC fraco.

## Falhas que já existiam no `main` (31/12/2026)
`test_sky_strip`, `test_bestiary_lore`, `test_cheat_mode`, `test_scene_continuity` (a6), `test_loja_base`, `test_fork_sequence` (ato 6), `test_no_comments_no_prints`.
