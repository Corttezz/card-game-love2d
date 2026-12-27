---
name: code_notes/engine/GrassKernel.lua
description: Decisões e armadilhas de engine/GrassKernel.lua (o código não leva comentário).
type: reference
---

# Notas de `engine/GrassKernel.lua`

## 0.9.5 (#2154)

- `local ffi = require("ffi")`: Laços quentes da grama (#2154). Regras para o LuaJIT compilar tudo, sempre: * cada passo é um laço reto (sem laço dentro de laço) sobre números em memória FFI; * nada de função pequena chamada várias vezes por volta: ela esquenta antes do laço, a compilação a partir dela falha e o LuaJIT a bloqueia pelo resto da partida (ver QuadMesh); * poucas locais vivas por volta: os valores vão de um passo ao outro pelas tabelas FFI. Quem é descartado fica na fila com largura 0, e só emit() escreve vértices, na ordem da fila. O desenho tem de sair idêntico ao de antes (tools/perf_visual_diff.lua confere pixel a pixel).

- `local QN = 15`: fila de folhas: x, y, sx, sy, meia largura (0 = descartada), u0, u1, cor (3), tipo, w1..w4

- `local CLEAR_CAP = 1024`: clareiras que tocam a faixa [lo, hi]

- `local CAND = 2048`: candidatas de um passo: posição, profundidade e distância à estrada

- `local function clearCands(n, clearsN)`: apaga as candidatas que caem dentro das clareiras (borda irregular)

- `local ARMS = 8`: braços da estrada (bifurcação ou ponta que ainda se revela): centro e largura

- `local ST = 32`: fileira de touceiras: estática por célula, na ordem de desenho

- `local SUB = 4`: em quantos tufos menores uma touceira larga pode se dividir (GrassField.SPLIT)

- `local S = ffi.new([[struct { double`: As constantes do laço ficam nesta estrutura, e não em locais: com muitas locais vivas o LuaJIT desiste de compilar os desvios ("register coalescing too complex").

- `local function rowDist(d, NK, cx, spanW, c, hL, hR)`: distância até a borda da estrada, por touceira: um laço por braço

- `local function armCands(n, nc)`: distância de cada candidata ao braço de estrada mais próximo

- `local HN = 11`: por touceira: x, crescimento, distância à estrada, escala, t, vento, escala*altura, z, altura na borda, desenha a touceira?, desenha o miolo?

- `local function clumpFill(d, NK, W, at, M)`: tufos que fecham o miolo entre a touceira e a beira da estrada

- `function Kernel.clumps(qm, rc, NK, r, clears, clearN)`: r: z, rel, t, M, jit (células), age, roadC, clear, offL, offR, spacing, spanW, sxK, margin, nF, nSplit

- `local CREST_N = 4096`: linha do horizonte

- `local BRING, BS = 256, 36`: capim em lâminas ao lado da estrada: sorteios fixos por célula, guardados num anel

- `local BN = 12`: por candidata: índice em bVal, z, t, meia largura até a grama, lado/célula, e o que a lâmina usa

- `local BQ = 8`: até 7 lâminas e uma flor por candidata

- `local FSL, FS, FRING = 8, 12, 1024`: franja na beira da estrada

- `local FN = 10`: por candidata: índice em fVal, z, t, lado, meia estrada, recuo da borda, recuo do fio, perspectiva, célula, vaga

- `local XF, XW, XA = dbl(CAND), dbl(CAND), dbl(CAND)`: por fio (uma candidata rende um por braço de estrada): candidata, largura do braço, braço
