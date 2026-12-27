---
name: code_notes/tools/perf_caminhada.lua
description: Decisões e armadilhas de tools/perf_caminhada.lua (o código não leva comentário).
type: reference
---

# Notas de `tools/perf_caminhada.lua`

## 0.9.5 (#2154)

- `local function fullSpeed()`: Sem isto o Windows pode baixar o relógio do processo (janela escondida = "eficiência") e a mesma medição sai até 1,7x mais lenta de uma rodada para outra.

- `local function cpuMs()`: Conta fixa: diz se a CPU estava na mesma velocidade em cada medição.
