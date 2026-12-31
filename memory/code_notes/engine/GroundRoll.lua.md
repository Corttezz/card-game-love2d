---
name: code_notes/engine/GroundRoll.lua
description: Decisões e armadilhas de engine/GroundRoll.lua (o código não leva comentário).
type: reference
---

# Notas de `engine/GroundRoll.lua`

## 0.9.5 (#2154)

- `local ffi = require("ffi")`: Chão texturizado da estrada. A forma não muda durante a caminhada, só o desenho rola: a malha fica pronta na placa de vídeo e, a cada quadro, vai só o V de cima e de baixo de cada linha (ROLL: dois V por linha, um vec4 a cada duas linhas). Os números são os mesmos da malha refeita por quadro, então a imagem é a mesma. Sem o shader, a malha é refeita como antes.

- `local function build(ds, g, x, w, camZ, P, roll)`: P: relCrest, tPow, density (linhas de textura por unidade), scale, tw, th

- `function GroundRoll.draw(ds, g, x, w, camZ, img, P)`: Desenha com a cor atual.

- 0.9.6: o shader da rolagem inclui `Curvature.GLSL`. Antes, com a luz do horizonte ligada, `drawDome` já chegava com um shader ativo e a rolagem se desligava sozinha: a malha era refeita todo quadro. Trava: `test_dome_roll` (mesma imagem, luz presente, malha não refeita ao andar).
