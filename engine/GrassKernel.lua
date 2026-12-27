-- Laços quentes da grama (#2154). Regras para o LuaJIT compilar tudo, sempre:
--  * cada passo é um laço reto (sem laço dentro de laço) sobre números em memória FFI;
--  * nada de função pequena chamada várias vezes por volta: ela esquenta antes do laço, a
--    compilação a partir dela falha e o LuaJIT a bloqueia pelo resto da partida (ver QuadMesh);
--  * poucas locais vivas por volta: os valores vão de um passo ao outro pelas tabelas FFI.
-- Quem é descartado fica na fila com largura 0, e só emit() escreve vértices, na ordem da fila.
-- O desenho tem de sair idêntico ao de antes (tools/perf_visual_diff.lua confere pixel a pixel).
local ffi = require("ffi")
local Kernel = {}

local floor, abs, min, max, sqrt, sin = math.floor, math.abs, math.min, math.max, math.sqrt, math.sin
local dbl = ffi.typeof("double[?]")

local Z_CELL, SLOTS = 0.26, 12
local CELL_H, N_THIN, N_BROAD, N_CLUMP, N_FILLQ = 16, 6, 2, 6, 3
local K_CLUMP, K_CREST, K_BLADE, K_BROAD, K_FLOWER = 0, 1, 2, 3, 4
local FILL = { n = 4, k = 0.66, band = 2.2, edge = 0.85, narrowW = 0.22 }
local FRINGE = { cell = 0.065, slots = 8, perPx = 1.5, out = 4, outP = 14, over = 3.4,
    tuft = 0.76, tuftMin = 0.36, tuftK = 0.8 }
Kernel.Z_CELL, Kernel.FILL, Kernel.FRINGE = Z_CELL, FILL, FRINGE

local function hash(a, b)
    local v = sin(a * 127.1 + b * 311.7) * 43758.5453
    return v - floor(v)
end

local function edgeNoise(z, side)
    local u = z * 1.9 + side * 17.3
    local i = floor(u)
    local f = u - i
    f = f * f * (3 - 2 * f)
    local a, b = hash(i, 61), hash(i + 1, 61)
    return a + (b - a) * f
end

local function c8(c)
    return floor(min(1, max(0, c)) * 255 + 0.5)
end

local function latY(R, crestY, bottomY, dx, t)
    local rr = R - (bottomY - crestY) * t
    local under = rr * rr - dx * dx
    if under <= 0 then return bottomY + 40 end
    return (crestY + R) - sqrt(under)
end

local function tOf(rel, relCrest, tPow, fallback)
    local t = 1 - rel / relCrest
    if t < 0 then return fallback end
    return min(1, t) ^ tPow
end

-- fila de folhas: x, y, sx, sy, meia largura (0 = descartada), u0, u1, cor (3), tipo, w1..w4
local QN = 15
local Q, QCAP = dbl(4096 * QN), 4096
local function room(n)
    if n <= QCAP then return end
    QCAP = max(n, QCAP * 2)
    Q = dbl(QCAP * QN)
end

local function reserve(qm, need)
    while qm.n + need > qm.cap do qm:_grow(qm.cap * 2) end
end

local function emit(qm, count)
    reserve(qm, count)
    local vt, q, n = qm.v, Q, qm.n
    for m = 0, (count - 1) * QN, QN do
        local hw = q[m + 4]
        if hw > 0 then
            local x, y, sx, sy = q[m], q[m + 1], q[m + 2], q[m + 3]
            local xl, xr = x - hw * sx, x + hw * sx
            local ax, ay = sx * -CELL_H, sy * -CELL_H
            local p, r = vt[n * 4], vt[n * 4 + 2]
            p.x, p.y, p.u, p.v = xl, y + ay, q[m + 5], 0
            p.r, p.g, p.b, p.a = q[m + 7], q[m + 8], q[m + 9], 255
            p.ax, p.ay, p.kind = ax, ay, q[m + 10]
            p.w1, p.w2, p.w3, p.w4 = q[m + 11], q[m + 12], q[m + 13], q[m + 14]
            r.x, r.y, r.u, r.v = xr, y + ay, q[m + 6], 0
            r.r, r.g, r.b, r.a = q[m + 7], q[m + 8], q[m + 9], 255
            r.ax, r.ay, r.kind = ax, ay, q[m + 10]
            r.w1, r.w2, r.w3, r.w4 = q[m + 11], q[m + 12], q[m + 13], q[m + 14]
            local p2, r2 = vt[n * 4 + 1], vt[n * 4 + 3]
            p2.x, p2.y, p2.u, p2.v = xl, y, q[m + 5], 1
            p2.r, p2.g, p2.b, p2.a = q[m + 7], q[m + 8], q[m + 9], 255
            p2.ax, p2.ay, p2.kind = 0, 0, q[m + 10]
            p2.w1, p2.w2, p2.w3, p2.w4 = q[m + 11], q[m + 12], q[m + 13], q[m + 14]
            r2.x, r2.y, r2.u, r2.v = xr, y, q[m + 6], 1
            r2.r, r2.g, r2.b, r2.a = q[m + 7], q[m + 8], q[m + 9], 255
            r2.ax, r2.ay, r2.kind = 0, 0, q[m + 10]
            r2.w1, r2.w2, r2.w3, r2.w4 = q[m + 11], q[m + 12], q[m + 13], q[m + 14]
            n = n + 1
        end
    end
    qm.n = n
end

-- clareiras que tocam a faixa [lo, hi]
local CLEAR_CAP = 1024
local cLo, cHi, cX, cHw, cRim = dbl(CLEAR_CAP), dbl(CLEAR_CAP), dbl(CLEAR_CAP), dbl(CLEAR_CAP), dbl(CLEAR_CAP)
local function gather(clears, clearN, lo, hi)
    local n = 0
    for i = 1, clearN do
        local c = clears[i]
        if c.relLo < hi and c.relHi > lo and n < CLEAR_CAP then
            cLo[n], cHi[n], cX[n], cHw[n], cRim[n] = c.relLo, c.relHi, c.x, c.halfW, c.rim
            n = n + 1
        end
    end
    return n
end
Kernel.gather = gather

-- candidatas de um passo: posição, profundidade e distância à estrada
local CAND = 2048
local CX, CR, CD, CON = dbl(CAND), dbl(CAND), dbl(CAND), ffi.new("uint8_t[?]", CAND)

-- apaga as candidatas que caem dentro das clareiras (borda irregular)
local function clearCands(n, clearsN)
    for i = 0, clearsN - 1 do
        local lo, hi, x, hw, rim = cLo[i], cHi[i], cX[i], cHw[i], cRim[i]
        for k = 0, n - 1 do
            local px, rel = CX[k], CR[k]
            if CON[k] ~= 0 and rel > lo and rel < hi and abs(px - x) < hw then
                local u = (rel - lo) / (hi - lo)
                local e = 1 - (1 - u) * (1 - u)
                local v = sin(floor(px / 3) * 12.9898 + floor(rel * 24) * 78.233) * 43758.5453
                if abs(px - x) < hw * sqrt(max(0, e)) * (1 - rim * (v - floor(v))) then CON[k] = 0 end
            end
        end
    end
end

-- braços da estrada (bifurcação ou ponta que ainda se revela): centro e largura
local ARMS = 8
local aC, aW, aL, aR = dbl(ARMS), dbl(ARMS), dbl(ARMS), dbl(ARMS)
local function loadArms(G, z, t, rel)
    if rel <= G.plainRel then return 0 end
    local cs, _, ws = G.roadCenters(z, t)
    if not cs then return 0 end
    local n = min(ARMS, #cs)
    for a = 1, n do aC[a - 1], aW[a - 1] = cs[a], ws and ws[a] or 1 end
    return n
end

-- fileira de touceiras: estática por célula, na ordem de desenho
local ST = 32
local SUB = 4 -- em quantos tufos menores uma touceira larga pode se dividir (GrassField.SPLIT)
Kernel.MAX_SPLIT = SUB
Kernel.ROW_STRIDE = ST
function Kernel.packRow(rc, ci, NK)
    local d = dbl(NK * ST)
    for o = 0, NK - 1 do
        local k = rc.order[o + 1]
        local e, p = rc[k], o * ST
        d[p], d[p + 1], d[p + 2], d[p + 3], d[p + 4], d[p + 5] = e.lf, e.hk, e.hMul, e.dz, e.flip, e.cv
        d[p + 6], d[p + 7], d[p + 8] = e.key, e.q[1], e.q[3]
        for j = 0, 3 do
            local hj = hash(ci * 29 + j * 7, k * 13 + 3)
            d[p + 9 + j * 3] = hj
            d[p + 10 + j * 3] = hash(ci * 31 + j * 5, k * 19 + 7)
            d[p + 11 + j * 3] = (floor(hj * N_FILLQ) + j) % N_FILLQ
        end
        for j = 1, SUB do
            d[p + 19 + j * 2] = hash(ci * 37 + j * 11, k * 17 + 9)
            d[p + 20 + j * 2] = hash(ci * 23 + j * 5, k * 29 + 4)
        end
    end
    return { born = rc.born, d = d }
end

local G = { col = ffi.new("uint8_t[64]"), tone = ffi.new("uint8_t[32]"),
    raw = dbl(16), fu0 = dbl(8), fu1 = dbl(8), qu0 = dbl(16), qu1 = dbl(16), ku0 = dbl(8), ku1 = dbl(8) }
Kernel.G = G
local col, tone, raw, fu0, fu1 = G.col, G.tone, G.raw, G.fu0, G.fu1
local qu0, qu1, ku0, ku1 = G.qu0, G.qu1, G.ku0, G.ku1
-- As constantes do laço ficam nesta estrutura, e não em locais: com muitas locais vivas o
-- LuaJIT desiste de compilar os desvios ("register coalescing too complex").
local S = ffi.new([[struct { double
    FO, FOP, FOV, R, age, bottomY, broadP, camZ, carpet, cell, crestY, cx, dens,
    density, dir, farK, fillBand, fillEdge, fillK, flowerP, halfW, heightK,
    keep, margin, maxX, nF, nSplit, narrowW, nc, nf, nr, plainRel, rel, relCrest,
    relFrom, relTo, spacing, spanW, sxK, t, tPow, tuft, tuftK, tuftMin, vis,
    w, windAmp, windF, windT, wobK, x, z, zJit; }]])
local ROW_CAP = 256
local D, GL, GR, CUT = dbl(ROW_CAP), dbl(ROW_CAP), dbl(ROW_CAP), ffi.new("uint8_t[?]", ROW_CAP)

local function toneCol(i, r, g, b)
    G.tone[i * 3], G.tone[i * 3 + 1], G.tone[i * 3 + 2] = c8(r), c8(g), c8(b)
end

function Kernel.begin(ctx, P, cDark, quads, clumpQuads, fillQuads, debug)
    local g = ctx.geom
    G.cx, G.R, G.crestY, G.bottomY = g.cx, g.R, g.crestApexY, g.bottomY
    G.relCrest, G.tPow = ctx.relCrest, ctx.tPow
    G.x, G.w, G.camZ = ctx.x, ctx.w, ctx.camZ
    G.heightK, G.windAmp, G.dir, G.carpet = P.heightK, P.windAmp, P.dir, P.carpet or 1
    G.density, G.broad, G.flower = P.density, P.broad, P.flower
    G.roadCenters, G.roadEdgeOff, G.edgeParts, G.wobS = ctx.roadCenters, ctx.roadEdgeOff, ctx.roadEdgeParts, ctx.wobbleS
    G.plainRel = ctx.plainRel
    G.arrive, G.farK, G.halfW, G.vis = ctx.arrive, ctx.farK, ctx.halfW, ctx.vis
    local cMid, cLight, cAcc = ctx.colors.mid, ctx.colors.light, ctx.colors.accent
    local dry = P.dry or 1
    for tone = 1, 3 do
        local c = (tone == 3) and cDark or ((tone == 2) and cMid or cLight)
        for dq = 0, 2 do
            local o, dk = (tone * 4 + dq) * 3, dq * 0.15 * dry
            G.col[o] = c8(min(1, c[1] * (1 + dk * 0.30)))
            G.col[o + 1] = c8(c[2] * (1 - dk * 0.06))
            G.col[o + 2] = c8(c[3] * (1 - dk * 0.35))
            if debug then G.col[o], G.col[o + 1], G.col[o + 2] = 255, 0, 255 end
        end
        for i = 1, 3 do G.raw[(tone - 1) * 3 + i - 1] = c[i] end
        toneCol(tone - 1, c[1], c[2], c[3])
    end
    toneCol(3, cAcc[1], cAcc[2], cAcc[3])
    local dirt = ctx.colors.dirt or cMid
    toneCol(4, (cMid[1] + dirt[1]) * 0.5, (cMid[2] + dirt[2]) * 0.5, (cMid[3] + dirt[3]) * 0.5)
    for i = 0, N_FILLQ - 1 do G.fu0[i], G.fu1[i] = fillQuads[i][1], fillQuads[i][3] end
    for i = 0, N_CLUMP - 1 do G.ku0[i], G.ku1[i] = clumpQuads[i][1], clumpQuads[i][3] end
    for i = 0, N_THIN + N_BROAD do G.qu0[i], G.qu1[i] = quads[i][1], quads[i][3] end
    return G
end

-- distância até a borda da estrada, por touceira: um laço por braço
local function rowDist(d, NK, cx, spanW, c, hL, hR)
    for o = 0, NK - 1 do
        local dx = cx + d[o * ST] * spanW - c
        local dd = abs(dx) - (dx < 0 and hL or hR)
        if dd < D[o] then D[o] = dd end
    end
end
local function rowGap(d, NK, cx, spanW, c, hL, hR)
    for o = 0, NK - 1 do
        local dx = cx + d[o * ST] * spanW - c
        if dx > 0 then
            GL[o] = min(GL[o], dx - hR)
        else
            GR[o] = min(GR[o], -dx - hL)
        end
    end
end
local function rowCut(d, NK, cx, spanW, x, hw, rim, hy)
    for o = 0, NK - 1 do
        local px = cx + d[o * ST] * spanW
        local dx = abs(px - x)
        if dx < hw then
            local v = sin(floor(px / 3) * 12.9898 + hy) * 43758.5453
            if dx < hw * (1 - rim * (v - floor(v))) then CUT[o] = 1 end
        end
    end
end

-- distância de cada candidata ao braço de estrada mais próximo
local function armCands(n, nc)
    for k = 0, n - 1 do CD[k] = 1e9 end
    for a = 0, nc - 1 do
        local c, l, r = aC[a], aL[a], aR[a]
        for k = 0, n - 1 do
            local dx = CX[k] - c
            CD[k] = min(CD[k], abs(dx) - (dx < 0 and l or r))
        end
    end
end

-- por touceira: x, crescimento, distância à estrada, escala, t, vento, escala*altura, z, altura na borda,
-- desenha a touceira?, desenha o miolo?
local HN = 11
local H = dbl(ROW_CAP * HN)

local function clumpHeads(d, NK, arms)
    local growing = S.age < 1.4
    for o = 0, NK - 1 do
        local p, h = o * ST, o * HN
        local px = S.cx + d[p] * S.spanW
        local dRaw = D[o]
        H[h], H[h + 1], H[h + 9], H[h + 10] = px, 1, 0, 0
        if abs(px - S.cx) < S.maxX and d[p + 5] < S.carpet and (dRaw - S.margin <= 0 or CUT[o] == 0) then
            if growing then
                local gk = min(1, S.age / (0.6 + d[p + 1] * 0.7))
                H[h + 1] = gk * gk * (3 - 2 * gk)
            end
            if dRaw - S.margin > 0 then H[h + 9] = 1 end
            if dRaw > -S.fillBand and (dRaw < S.fillBand or (arms and GL[o] + GR[o] < S.narrowW)) then
                H[h + 10] = 1
            end
        end
    end
    for o = 0, NK - 1 do
        local p, h = o * ST, o * HN
        if H[h + 9] ~= 0 then
            local dz = d[p + 3]
            local dRoad = D[o] - S.margin
            local zk = S.z + dz * Z_CELL * S.zJit
            local tk = 1 - (zk - S.camZ) / S.relCrest
            if tk < 0 then tk = S.t else tk = min(1, tk) ^ S.tPow end
            local perspK = 0.14 + 0.86 * (tk ^ 1.65)
            local sK = (0.26 + perspK * 1.75) * S.heightK
            H[h + 2], H[h + 3], H[h + 4] = dRoad, sK, tk
            H[h + 5] = (0.14 + abs(dz) * 0.26) * S.windAmp * S.dir * 0.5 * d[p + 4]
            H[h + 6], H[h + 7] = sK * d[p + 2], zk
            H[h + 8] = 0.55 + 0.45 * min(1, dRoad / (6 + 14 * perspK))
        end
    end
end

local function clumpWhole(d, NK, W)
    local q = Q
    for o = 0, NK - 1 do
        local p, h, m = o * ST, o * HN, o * W * QN
        q[m + 4] = 0
        if H[h + 9] ~= 0 then
            local px, c = H[h], d[p + 6] * 3
            local rr = S.R - (S.bottomY - S.crestY) * H[h + 4]
            local under = rr * rr - (px - S.cx) * (px - S.cx)
            local y = S.bottomY + 40
            if under > 0 then y = (S.crestY + S.R) - sqrt(under) end
            q[m], q[m + 1] = floor(px), floor(y + 1)
            q[m + 2], q[m + 3] = H[h + 3] * S.sxK * d[p + 4], H[h + 6] * H[h + 8] * H[h + 1]
            q[m + 4], q[m + 5], q[m + 6] = 8, d[p + 7], d[p + 8]
            q[m + 7], q[m + 8], q[m + 9], q[m + 10] = col[c], col[c + 1], col[c + 2], K_CLUMP
            q[m + 11], q[m + 12], q[m + 13], q[m + 14] = d[p + 1], d[p + 3], H[h + 5], 0
        end
    end
end

local function clumpSplit(d, NK, W)
    local q, nS = Q, S.nSplit
    for i = 0, NK * nS - 1 do
        local o = floor(i / nS)
        local j = i - o * nS
        local h, r = o * HN, o * ST + 21 + j * 2
        CON[i] = H[h + 9]
        CX[i] = H[h] + ((j + 0.5) / nS - 0.5 + (d[r] - 0.5) * 0.35) * S.spacing
        CR[i] = H[h + 7] + (d[r + 1] - 0.5) * Z_CELL * S.zJit * min(1, H[h + 2] / 40) - S.camZ
    end
    armCands(NK * nS, S.nc)
    for f = 0, S.nf - 1 do
        local lo, hi, x, hw = cLo[f], cHi[f], cX[f], cHw[f]
        for i = 0, NK * nS - 1 do
            if max(S.rel, CR[i]) > lo and min(S.rel, CR[i]) < hi and abs(CX[i] - x) < hw then CON[i] = 0 end
        end
    end
    for i = 0, NK * nS - 1 do
        local o = floor(i / nS)
        local h, m = o * HN, (o * W + i - o * nS) * QN
        q[m + 4] = 0
        if CON[i] ~= 0 and (H[h + 2] > S.spacing or CD[i] > S.margin / nS) then
            local p = o * ST
            local r = p + 21 + (i - o * nS) * 2
            local h1, h2, jx = d[r], d[r + 1], CX[i]
            local tj = 1 - CR[i] / S.relCrest
            if tj < 0 then tj = H[h + 4] else tj = min(1, tj) ^ S.tPow end
            local rr = S.R - (S.bottomY - S.crestY) * tj
            local under = rr * rr - (jx - S.cx) * (jx - S.cx)
            local y = S.bottomY + 40
            if under > 0 then y = (S.crestY + S.R) - sqrt(under) end
            local sx = H[h + 3] * max(1, S.sxK / nS)
            if h1 >= 0.5 then sx = -sx end
            local k, c = floor(h2 * N_CLUMP) % N_CLUMP, d[p + 6] * 3
            q[m], q[m + 1], q[m + 2] = floor(jx), floor(y + 1), sx
            q[m + 3] = H[h + 6] * (0.78 + h2 * 0.44) * H[h + 8] * H[h + 1]
            q[m + 4], q[m + 5], q[m + 6] = 8, ku0[k], ku1[k]
            q[m + 7], q[m + 8], q[m + 9], q[m + 10] = col[c], col[c + 1], col[c + 2], K_CLUMP
            q[m + 11], q[m + 12], q[m + 13], q[m + 14] = h1, d[p + 3], H[h + 5], 0
        end
    end
end

-- tufos que fecham o miolo entre a touceira e a beira da estrada
local function clumpFill(d, NK, W, at, M)
    local q, nF = Q, S.nF
    for i = 0, NK * nF - 1 do
        local o = floor(i / nF)
        local j = i - o * nF
        local h, r = o * HN, o * ST + 9 + j * 3
        CON[i] = H[h + 10]
        CX[i] = H[h] + (j + d[r] - nF * 0.5) * S.spacing / nF * 1.2
        CR[i] = S.z + (d[r + 1] - 0.5) * Z_CELL * M - S.camZ
    end
    armCands(NK * nF, S.nc)
    clearCands(NK * nF, S.nf)
    for i = 0, NK * nF - 1 do
        local o = floor(i / nF)
        local m = (o * W + at + i - o * nF) * QN
        q[m + 4] = 0
        if CON[i] ~= 0 and CD[i] > 0 then
            local p = o * ST
            local r = p + 9 + (i - o * nF) * 3
            local hj, hz, fx = d[r], d[r + 1], CX[i]
            local tf = 1 - CR[i] / S.relCrest
            if tf < 0 then tf = S.t else tf = min(1, tf) ^ S.tPow end
            local sF = (0.26 + (0.14 + 0.86 * (tf ^ 1.65)) * 1.75) * S.heightK
                * S.fillK * (0.75 + hj * 0.5)
            if CD[i] > 8 * sF * S.fillEdge and sF * CELL_H >= 1.5 then
                local rr = S.R - (S.bottomY - S.crestY) * tf
                local under = rr * rr - (fx - S.cx) * (fx - S.cx)
                local y = S.bottomY + 40
                if under > 0 then y = (S.crestY + S.R) - sqrt(under) end
                local k, c = d[r + 2], d[p + 6] * 3
                q[m], q[m + 1] = floor(fx), floor(y + 1)
                q[m + 2], q[m + 3] = hz < 0.5 and sF or -sF, sF * (0.85 + hz * 0.4) * H[o * HN + 1]
                q[m + 4], q[m + 5], q[m + 6] = 8, fu0[k], fu1[k]
                q[m + 7], q[m + 8], q[m + 9], q[m + 10] = col[c], col[c + 1], col[c + 2], K_CLUMP
                q[m + 11], q[m + 12], q[m + 13], q[m + 14] = hj, d[p + 3], S.windF, 0
            end
        end
    end
end

-- r: z, rel, t, M, jit (células), age, roadC, clear, offL, offR, spacing, spanW, sxK, margin, nF, nSplit
function Kernel.clumps(qm, rc, NK, r, clears, clearN)
    local d = rc.d
    S.cx, S.R, S.crestY, S.bottomY = G.cx, G.R, G.crestY, G.bottomY
    S.relCrest, S.tPow, S.camZ, S.w = G.relCrest, G.tPow, G.camZ, G.w
    S.z, S.rel, S.t, S.age = r.z, r.rel, r.t, r.age
    S.spanW, S.spacing, S.sxK, S.margin, S.nF = r.spanW, r.spacing, r.sxK, r.margin, r.nF
    S.heightK, S.carpet = G.heightK, G.carpet
    S.windF = 0.10 * G.windAmp * G.dir
    S.windAmp, S.dir = G.windAmp, G.dir

    S.nc = loadArms(G, S.z, S.t, S.rel)
    local arms = S.nc > 0
    if not arms then S.nc, aC[0], aW[0] = 1, r.roadC, 1 end
    for o = 0, NK - 1 do D[o], GL[o], GR[o], CUT[o] = 1e9, 1e9, 1e9, 0 end
    for a = 0, S.nc - 1 do
        aL[a], aR[a] = (r.clear + r.offL) * aW[a], (r.clear + r.offR) * aW[a]
        rowDist(d, NK, S.cx, S.spanW, aC[a], aL[a], aR[a])
        if arms then rowGap(d, NK, S.cx, S.spanW, aC[a], aL[a], aR[a]) end
    end
    local nr = clearN > 0 and gather(clears, clearN, S.rel, S.rel) or 0
    for i = 0, nr - 1 do
        local u = (S.rel - cLo[i]) / (cHi[i] - cLo[i])
        local hw = cHw[i] * sqrt(max(0, 1 - (1 - u) * (1 - u)))
        rowCut(d, NK, S.cx, S.spanW, cX[i], hw, cRim[i], floor(S.rel * 24) * 78.233)
    end
    S.nSplit = r.nSplit
    local reach = Z_CELL * max(r.M * 0.5, r.jit)
    S.nf = clearN > 0 and gather(clears, clearN, S.rel - reach, S.rel + reach) or 0

    S.maxX, S.zJit, S.fillBand, S.narrowW = S.w * 0.53, r.jit, S.margin + S.spacing * FILL.band, S.w * FILL.narrowW
    S.fillK, S.fillEdge = FILL.k, FILL.edge
    local sub = max(1, S.nSplit)
    local W = sub + S.nF
    room(NK * W)
    clumpHeads(d, NK, arms)
    if S.nSplit <= 1 then clumpWhole(d, NK, W) else clumpSplit(d, NK, W) end
    clumpFill(d, NK, W, sub, r.M)
    emit(qm, NK * W)
end

-- linha do horizonte
local CREST_N = 4096
local crestH
function Kernel.crest(qm, roadC, halfC, scaleC, stepC, gapX, gapHalf)
    if not crestH then
        crestH = dbl(CREST_N * 2)
        for k = 0, CREST_N - 1 do
            crestH[k * 2], crestH[k * 2 + 1] = hash(k * 13 + 7, 91), hash(k * 29 + 3, 57)
        end
    end
    local kn = min(CREST_N - 1, floor(G.w / stepC))
    room(kn + 1)
    local q = Q
    local cx, R, crestY, bottomY = G.cx, G.R, G.crestY, G.bottomY
    local x, windAmp, dir = G.x, G.windAmp, G.dir
    local padC = 4 + 8 * scaleC * 1.25
    local nc = loadArms(G, G.camZ + G.relCrest - 0.2, 0.01, G.relCrest - 0.2)
    for k = 0, kn do
        local m = k * QN
        q[m + 4] = 0
        local hk = crestH[k * 2]
        local px = x + k * stepC + (hk - 0.5) * stepC
        local onRoad = abs(px - roadC) <= halfC + padC
        if nc > 0 and not onRoad then
            for a = 0, nc - 1 do
                if aW[a] > 0.05 and abs(px - aC[a]) <= halfC + padC then onRoad = true end
            end
        end
        if not onRoad and abs(px - gapX) > gapHalf then
            local dx = px - cx
            local under = R * R - dx * dx
            local cy = under > 0 and (crestY + R) - sqrt(under) or bottomY
            if cy < bottomY - 6 then
                local ht = crestH[k * 2 + 1]
                local c = (ht < 0.45) and 6 or 3
                local sC = scaleC * (0.75 + hk * 0.5)
                local flipC = (ht < 0.5) and 1 or -1
                local i = floor(hk * N_CLUMP) % N_CLUMP
                q[m], q[m + 1], q[m + 2], q[m + 3] = floor(px), floor(cy + 3), sC * flipC, sC
                q[m + 4], q[m + 5], q[m + 6] = 8, ku0[i], ku1[i]
                q[m + 7], q[m + 8], q[m + 9], q[m + 10] = tone[c], tone[c + 1], tone[c + 2], K_CREST
                q[m + 11], q[m + 12] = hk, 0
                q[m + 13], q[m + 14] = (0.15 + hk * 0.2) * windAmp * dir * 0.5 * flipC, 0
            end
        end
    end
    emit(qm, kn + 1)
end

-- capim em lâminas ao lado da estrada: sorteios fixos por célula, guardados num anel
local BRING, BS = 256, 36
local bTag, bVal = dbl(BRING), dbl(BRING * SLOTS * BS)
for i = 0, BRING - 1 do bTag[i] = -1e300 end
local function bladeCell(ci)
    local r = ci % BRING
    if bTag[r] ~= ci then
        bTag[r] = ci
        for slot = 0, SLOTS - 1 do
            local o = (r * SLOTS + slot) * BS
            local h1 = hash(ci, slot * 7 + 1)
            local z = ci * Z_CELL + h1 * Z_CELL
            bVal[o] = h1
            bVal[o + 1], bVal[o + 2] = hash(ci, slot * 13 + 5), hash(ci, slot * 29 + 11)
            bVal[o + 3], bVal[o + 4] = hash(ci * 47 + 6, slot * 37 + 13), hash(ci * 7, slot * 3 + 9)
            for bi = 0, 7 do
                bVal[o + 5 + bi * 3] = hash(ci * 31 + slot, bi * 17 + 3)
                bVal[o + 6 + bi * 3] = hash(ci * 53 + bi, slot * 19 + 7)
                bVal[o + 7 + bi * 3] = hash(ci * 17 + bi, slot * 23 + 2)
            end
            bVal[o + 29] = G.wobS(z)
            bVal[o + 30], bVal[o + 31], bVal[o + 32] = G.edgeParts(z, (slot % 2 == 0) and -1 or 1)
        end
    end
    return r * SLOTS * BS
end

-- por candidata: índice em bVal, z, t, meia largura até a grama, lado/célula, e o que a lâmina usa
local BN = 12
local B = dbl(CAND * BN)
local cellLim, cellAt = dbl(CAND), dbl(CAND)

local function bladeCands(ci0, cells)
    local n = 0
    for i = 0, cells * SLOTS - 1 do
        local ce = floor(i / SLOTS)
        local slot = i - ce * SLOTS
        local o = cellAt[ce] + slot * BS
        local h1 = bVal[o]
        if h1 < cellLim[ce] then
            local z = (ci0 + ce) * Z_CELL + h1 * Z_CELL
            local rel = z - S.camZ
            local t = 1 - rel / S.relCrest
            if rel > S.relFrom and rel <= S.relTo and t >= 0 then
                t = min(1, t) ^ S.tPow
                if t > 0.18 then
                    local b = n * BN
                    B[b], B[b + 1], B[b + 2] = o, z, t
                    B[b + 3] = (slot % 2 == 0) and -1 or 1
                    CR[n] = rel
                    n = n + 1
                end
            end
        end
    end
    return n
end

local function bladePlace(n)
    for k = 0, n - 1 do
        local b = k * BN
        local o, t = B[b], B[b + 2]
        local half = S.halfW * (S.farK + (1 - S.farK) * (t ^ 1.15)) * S.vis
        local offS = bVal[o + 30] * (5 * (0.30 + 0.70 * t)) + bVal[o + 31] * (0.35 + 0.65 * t) + half * bVal[o + 32]
        local px = S.cx + bVal[o + 29] * S.w * 0.045 * (S.wobK + 0.72 * t) + B[b + 3] * (half + offS + 2
            + S.w * (0.004 + bVal[o + 1] * 0.52) * (0.45 + 0.55 * t))
        B[b + 4] = half + offS + 2
        CX[k] = px
        CON[k] = abs(px - S.cx) < S.w * 0.52 and 1 or 0
    end
end

local function bladeArms(n)
    for k = 0, n - 1 do
        if CR[k] > S.plainRel then
            local b = k * BN
            for a = 0, loadArms(G, B[b + 1], B[b + 2], CR[k]) - 1 do
                if abs(CX[k] - aC[a]) < B[b + 4] * aW[a] then CON[k] = 0 end
            end
        end
    end
end

local function bladeShape(n)
    for k = 0, n - 1 do
        local b = k * BN
        B[b + 5] = 0
        if CON[k] ~= 0 then
            local o, t, px = B[b], B[b + 2], CX[k]
            local h2, h3, hrA = bVal[o + 1], bVal[o + 2], bVal[o + 3]
            local persp = 0.14 + 0.86 * (t ^ 1.65)
            local ramp = min(1, (t - 0.18) / 0.10)
            ramp = ramp * ramp * (3 - 2 * ramp)
            local dfA = min(1, h2 * 1.8)
            local hMulA = 0.82 + h3 * 0.34
            if hrA < 0.62 - 0.47 * dfA then
                hMulA = 0.45 + h3 * 0.2
            elseif hrA > 1 - (0.08 + 0.57 * dfA) then
                hMulA = 1.30 + h3 * 0.5
            end
            local scale = (0.22 + persp * 1.85) * S.heightK * ramp * hMulA
            if scale * CELL_H >= 1.6 then
                local rr = S.R - (S.bottomY - S.crestY) * t
                local under = rr * rr - (px - S.cx) * (px - S.cx)
                local y = S.bottomY + 40
                if under > 0 then y = (S.crestY + S.R) - sqrt(under) end
                B[b + 5] = (t < 0.22) and (2 + floor(h3 * 2)) or (4 + floor(h3 * 4))
                B[b + 6], B[b + 7], B[b + 8] = floor(y + 1), scale, 1.6 + persp * 2.2
                B[b + 9], B[b + 10], B[b + 11] = (px - S.x) / S.w, bVal[o + 4] * 0.30, h3
            end
        end
    end
end

-- até 7 lâminas e uma flor por candidata
local BQ = 8
local function bladeLeaves(n)
    local q = Q
    for i = 0, n * BQ - 1 do
        local k, m = floor(i / BQ), i * QN
        local b, bi = k * BN, i - k * BQ
        q[m + 4] = 0
        if bi < B[b + 5] then
            local v = B[b] + 5 + bi * 3
            local hb, hv, ht, dryK = bVal[v], bVal[v + 1], bVal[v + 2], B[b + 10]
            local s = B[b + 7] * (0.72 + hb * 0.55)
            local c = (ht < 0.25) and 6 or ((ht < 0.55) and 3 or 0)
            local w, kind = floor(hv * N_THIN), K_BLADE
            if hv < S.broadP then w, kind = N_THIN + floor(hb * N_BROAD), K_BROAD end
            q[m] = floor(CX[k] + (bi - B[b + 5] / 2) * B[b + 8] + hb * 3)
            q[m + 1], q[m + 2], q[m + 3], q[m + 4] = B[b + 6], s, s, 4
            q[m + 5], q[m + 6] = qu0[w], qu1[w]
            q[m + 7] = floor(min(1, max(0, raw[c] * (1 + dryK * 0.30))) * 255 + 0.5)
            q[m + 8] = floor(min(1, max(0, raw[c + 1] * (1 - dryK * 0.06))) * 255 + 0.5)
            q[m + 9] = floor(min(1, max(0, raw[c + 2] * (1 - dryK * 0.35))) * 255 + 0.5)
            q[m + 10], q[m + 11], q[m + 12], q[m + 13], q[m + 14] = kind, B[b + 9], B[b + 1], hb, B[b + 11]
        end
    end
    local f = N_THIN + N_BROAD
    for k = 0, n - 1 do
        local b, m = k * BN, (k * BQ + BQ - 1) * QN
        if B[b + 5] > 0 and B[b + 11] > 1 - S.flowerP and B[b + 2] > 0.25 then
            local s = B[b + 7] * 0.9
            q[m], q[m + 1], q[m + 2], q[m + 3] = floor(CX[k] + bVal[B[b] + 1] * 4 - 2), B[b + 6], s, s
            q[m + 4], q[m + 5], q[m + 6] = 4, qu0[f], qu1[f]
            q[m + 7], q[m + 8], q[m + 9], q[m + 10] = tone[9], tone[10], tone[11], K_FLOWER
            q[m + 11], q[m + 12], q[m + 13], q[m + 14] = B[b + 9], B[b + 1], 0, B[b + 11]
        end
    end
end

local B_CHUNK = 128
function Kernel.blades(qm, first, last, relFrom, relTo, clears, clearN)
    S.relFrom, S.relTo = relFrom, relTo
    S.cx, S.R, S.crestY, S.bottomY = G.cx, G.R, G.crestY, G.bottomY
    S.relCrest, S.tPow, S.camZ, S.w, S.x = G.relCrest, G.tPow, G.camZ, G.w, G.x
    S.halfW, S.farK, S.vis, S.wobK = G.halfW, G.farK, G.vis, 0.28 * (1 - G.arrive)
    S.heightK, S.density, S.broadP, S.flowerP = G.heightK, G.density, G.broad, G.flower
    S.plainRel = G.plainRel
    local nr = clearN > 0 and gather(clears, clearN, relFrom, relTo) or 0
    for ci0 = first, last, B_CHUNK do
        local cells = min(B_CHUNK, last - ci0 + 1)
        for i = 0, cells - 1 do
            cellLim[i] = (0.34 + 0.24 * (0.5 + 0.5 * sin((ci0 + i) * 0.31))) * S.density
            cellAt[i] = bladeCell(ci0 + i)
        end
        local n = bladeCands(ci0, cells)
        bladePlace(n)
        if relTo > S.plainRel then bladeArms(n) end
        clearCands(n, nr)
        bladeShape(n)
        room(n * BQ)
        bladeLeaves(n)
        emit(qm, n * BQ)
    end
end

-- franja na beira da estrada
local FSL, FS, FRING = 8, 12, 1024
local fTag, fVal = dbl(FRING), dbl(FRING * FSL * FS)
for i = 0, FRING - 1 do fTag[i] = -1e300 end
local function fringeCell(fi)
    local r = fi % FRING
    if fTag[r] ~= fi then
        fTag[r] = fi
        for slot = 0, FSL - 1 do
            local o = (r * FSL + slot) * FS
            local h1 = hash(fi * 7 + 3, slot * 13 + 1)
            local z = (fi + h1) * FRINGE.cell
            local side = (slot % 2 == 0) and -1 or 1
            fVal[o], fVal[o + 1] = h1, hash(fi * 11 + 5, slot * 17 + 2)
            fVal[o + 2], fVal[o + 3] = hash(fi * 13 + 1, slot * 29 + 7), hash(fi * 19 + 9, slot * 5 + 3)
            fVal[o + 4] = edgeNoise(z, side)
            fVal[o + 5], fVal[o + 6], fVal[o + 7] = G.edgeParts(z, side)
            fVal[o + 8], fVal[o + 9] = hash(fi * 23 + 1, slot * 37 + 11), hash(fi * 31 + 1, slot * 41 + 5)
            fVal[o + 10] = G.wobS(z)
        end
    end
    return r * FSL * FS
end

local function insideOther(na, a, bx, z, t, hA)
    for b = 0, na - 1 do
        if b ~= a then
            local db = bx - aC[b]
            if abs(db) < (hA + G.roadEdgeOff(z, t, db < 0 and -1 or 1, hA)) * aW[b] - 1 then return true end
        end
    end
    return false
end

-- por candidata: índice em fVal, z, t, lado, meia estrada, recuo da borda, recuo do fio, perspectiva, célula, vaga
local FN = 10
local F = dbl(CAND * FN)
-- por fio (uma candidata rende um por braço de estrada): candidata, largura do braço, braço
local XF, XW, XA = dbl(CAND), dbl(CAND), dbl(CAND)

local function fringeCands(fi0, cells)
    local n = 0
    for i = 0, cells * FSL - 1 do
        local ce = floor(i / FSL)
        local slot = i - ce * FSL
        local o = cellAt[ce] + slot * FS
        if fVal[o + 1] < cellLim[ce] then
            local z = (fi0 + ce + fVal[o]) * S.cell
            local rel = z - S.camZ
            local t = 1 - rel / S.relCrest
            if rel > S.relFrom and rel <= S.relTo and t >= 0 then
                t = min(1, t) ^ S.tPow
                if t > 0.004 then
                    local f = n * FN
                    F[f], F[f + 1], F[f + 2] = o, z, t
                    F[f + 3] = (slot % 2 == 0) and -1 or 1
                    F[f + 8], F[f + 9] = fi0 + ce, slot
                    n = n + 1
                end
            end
        end
    end
    return n
end

local function fringeEdge(n)
    for k = 0, n - 1 do
        local f = k * FN
        local o, t = F[f], F[f + 2]
        local half = S.halfW * (S.farK + (1 - S.farK) * (t ^ 1.15)) * S.vis
        local persp = 0.14 + 0.86 * (t ^ 1.65)
        local h2, nz = fVal[o + 2], fVal[o + 4]
        F[f + 4], F[f + 7] = half, persp
        F[f + 5] = fVal[o + 5] * (5 * (0.30 + 0.70 * t)) + fVal[o + 6] * (0.35 + 0.65 * t) + half * fVal[o + 7]
        F[f + 6] = h2 * h2 * (S.FO + S.FOP * persp)
            - S.FOV * (0.6 + persp) * fVal[o + 3] * (0.2 + 1.8 * nz * nz)
    end
end

local function fringePlain(n)
    for k = 0, n - 1 do
        local f = k * FN
        local bx = S.cx + fVal[F[f] + 10] * S.w * 0.045 * (S.wobK + 0.72 * F[f + 2])
            + F[f + 3] * ((F[f + 4] + F[f + 5]) + F[f + 6])
        CX[k], CR[k] = bx, F[f + 1] - S.camZ
        CON[k] = abs(bx - S.cx) < S.w * 0.53 and 1 or 0
        XF[k], XW[k], XA[k] = f, 1, 0
    end
    return n
end

local function fringeArms(n)
    local nx = 0
    for k = 0, n - 1 do
        local f = k * FN
        local z, t, half = F[f + 1], F[f + 2], F[f + 4]
        local rel = z - S.camZ
        local na = loadArms(G, z, t, rel)
        for a = 0, max(na, 1) - 1 do
            local wa, ca = 1, 0
            if na > 0 then wa, ca = aW[a], aC[a]
            else ca = S.cx + fVal[F[f] + 10] * S.w * 0.045 * (S.wobK + 0.72 * t) end
            if wa > 0.04 then
                local bx = ca + F[f + 3] * ((half + F[f + 5]) * wa + F[f + 6] * wa)
                if abs(bx - S.cx) < S.w * 0.53 and not (na > 1 and insideOther(na, a, bx, z, t, half)) then
                    CX[nx], CR[nx], CON[nx] = bx, rel, 1
                    XF[nx], XW[nx], XA[nx] = f, wa, a
                    nx = nx + 1
                end
            end
        end
    end
    return nx
end

local function fringeLeaves(n)
    local q = Q
    for i = 0, n - 1 do
        local m, f = i * QN, XF[i]
        q[m + 4] = 0
        if CON[i] ~= 0 then
            local o, u, persp = F[f], F[f + 6], F[f + 7]
            local h3 = fVal[o + 3]
            local s = (0.22 + persp * 1.30) * S.heightK
                * (0.40 + h3 * 0.45 + max(0, u) / (S.FO + S.FOP * persp) * 0.55) * min(1, XW[i] * 1.5)
            if s * CELL_H >= 1.5 then
                local bx, a = CX[i], XA[i]
                local hv, ht = fVal[o + 8], fVal[o + 9]
                if a > 0 then
                    hv = hash(F[f + 8] * 23 + a + 1, F[f + 9] * 37 + 11)
                    ht = hash(F[f + 8] * 31 + a + 1, F[f + 9] * 41 + 5)
                end
                local rr = S.R - (S.bottomY - S.crestY) * F[f + 2]
                local under = rr * rr - (bx - S.cx) * (bx - S.cx)
                local y = S.bottomY + 40
                if under > 0 then y = (S.crestY + S.R) - sqrt(under) end
                q[m], q[m + 1] = floor(bx), floor(y + 1)
                local c
                if hv > S.tuft and u < S.FO then
                    local sc = max(s, S.tuftMin) * S.tuftK
                    local k = floor(fVal[o + 2] * N_CLUMP) % N_CLUMP
                    c = (ht < 0.5) and 3 or 0
                    q[m + 2], q[m + 3] = sc * 0.45 * ((hv < 0.93) and 1 or -1), sc
                    q[m + 4], q[m + 5], q[m + 6], q[m + 10] = 8, ku0[k], ku1[k], K_CLUMP
                    q[m + 11], q[m + 12], q[m + 13], q[m + 14] = h3, 0, S.windT, 0
                else
                    local k = floor(hv * N_THIN)
                    c = (ht < 0.22) and 6 or ((ht < 0.70) and 3 or 0)
                    if u < 1 and ht > 0.45 and ht < 0.70 then c = 12 end
                    q[m + 2], q[m + 3] = s * ((hv < 0.62) and -F[f + 3] or F[f + 3]), s
                    q[m + 4], q[m + 5], q[m + 6], q[m + 10] = 4, qu0[k], qu1[k], K_BLADE
                    q[m + 11], q[m + 12], q[m + 13], q[m + 14] = (bx - S.x) / S.w, F[f + 1], h3, hv
                end
                q[m + 7], q[m + 8], q[m + 9] = tone[c], tone[c + 1], tone[c + 2]
            end
        end
    end
end

local F_CHUNK = 32
function Kernel.fringe(qm, relFrom, relTo, dens, clears, clearN)
    S.relFrom, S.relTo, S.dens = relFrom, relTo, dens
    S.cell, S.FO, S.FOP, S.FOV = FRINGE.cell, FRINGE.out, FRINGE.outP, FRINGE.over
    S.tuft, S.tuftMin, S.tuftK = FRINGE.tuft, FRINGE.tuftMin, FRINGE.tuftK
    S.cx, S.R, S.crestY, S.bottomY = G.cx, G.R, G.crestY, G.bottomY
    S.relCrest, S.tPow, S.camZ, S.w, S.x = G.relCrest, G.tPow, G.camZ, G.w, G.x
    S.halfW, S.farK, S.vis, S.wobK = G.halfW, G.farK, G.vis, 0.28 * (1 - G.arrive)
    S.heightK, S.windT, S.plainRel = G.heightK, 0.12 * G.windAmp * G.dir, G.plainRel
    local nr = clearN > 0 and gather(clears, clearN, relFrom, relTo) or 0
    local fz0 = floor((S.camZ + max(0.05, relFrom)) / S.cell)
    local fz1 = floor((S.camZ + min(S.relCrest - 0.05, relTo)) / S.cell)
    for fi0 = fz0, fz1, F_CHUNK do
        local cells = min(F_CHUNK, fz1 - fi0 + 1)
        for i = 0, cells - 1 do
            local fi = fi0 + i
            local ta = tOf(fi * S.cell - S.camZ, S.relCrest, S.tPow, -1)
            local tb = tOf((fi + 1) * S.cell - S.camZ, S.relCrest, S.tPow, -1)
            cellLim[i], cellAt[i] = -1, 0
            if ta >= 0 and tb > 0.004 then
                local dyc = abs(latY(S.R, S.crestY, S.bottomY, 0, ta) - latY(S.R, S.crestY, S.bottomY, 0, tb))
                cellLim[i], cellAt[i] = dyc * S.dens * 2 / FSL, fringeCell(fi)
            end
        end
        local n = fringeCands(fi0, cells)
        fringeEdge(n)
        n = relTo > S.plainRel and fringeArms(n) or fringePlain(n)
        clearCands(n, nr)
        room(n)
        fringeLeaves(n)
        emit(qm, n)
    end
end

return Kernel
