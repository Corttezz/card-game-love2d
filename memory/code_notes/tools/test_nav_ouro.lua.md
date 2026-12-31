---
name: code_notes/tools/test_nav_ouro.lua
description: Decisões e armadilhas de tools/test_nav_ouro.lua (o código não leva comentário).
type: reference
---

# Notas de `tools/test_nav_ouro.lua`

## 0.9.5 (#2154)

- `local M = {}`: #2154: balão do ouro sem o jogador focar o ouro. Fluxo real (viagem, porta, chefe, luta) com teclado e pad. NAVG_ACTS filtra os atos; NAVG_TRACE=1 imprime cada troca de foco.
