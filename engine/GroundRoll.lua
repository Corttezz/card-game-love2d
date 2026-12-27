-- Chão texturizado da estrada. A forma não muda durante a caminhada, só o desenho rola: a malha
-- fica pronta na placa de vídeo e, a cada quadro, vai só o V de cima e de baixo de cada linha
-- (ROLL: dois V por linha, um vec4 a cada duas linhas). Os números são os mesmos da malha
-- refeita por quadro, então a imagem é a mesma. Sem o shader, a malha é refeita como antes.
local ffi = require("ffi")
local QuadMesh = require("engine.QuadMesh")
local GroundRoll = {}

local floor, ceil, min, max = math.floor, math.ceil, math.min, math.max
local STEP = 3
GroundRoll.ENABLED = true
GroundRoll.builds = 0

local shaders = {}
local function rollShader(rows)
    local n = ceil(rows / 2 / 64) * 64
    local sh = shaders[n]
    if sh == nil then
        local ok, s = pcall(love.graphics.newShader, ([[
            uniform vec4 ROLL[%d];
            vec4 position(mat4 transform_projection, vec4 vertex_position) {
                float k = floor(VertexTexCoord.y * 0.25 + 0.01);
                float c = VertexTexCoord.y - k * 4.0;
                vec4 r = ROLL[int(k + 0.5)];
                VaryingTexCoord = vec4(VertexTexCoord.x,
                    c < 0.5 ? r.x : (c < 1.5 ? r.y : (c < 2.5 ? r.z : r.w)), 0.0, 1.0);
                return transform_projection * vertex_position;
            }
        ]]):format(n), [[
            vec4 effect(vec4 color, Image tex, vec2 uv, vec2 sc) { return Texel(tex, uv) * color; }
        ]])
        sh = false
        if ok then
            local data = love.data.newByteData(n * 16)
            sh = { s = s, data = data, fp = ffi.cast("float*", data:getFFIPointer()) }
        else
            GroundRoll.error = s
        end
        shaders[n] = sh
    end
    return sh or nil
end

function GroundRoll.new()
    return { qm = QuadMesh.new(4096), rel = {}, dv = {} }
end

-- P: relCrest, tPow, density (linhas de textura por unidade), scale, tw, th
local function build(ds, g, x, w, camZ, P, roll)
    GroundRoll.builds = GroundRoll.builds + 1
    local qm = ds.qm
    qm:reset()
    local top, bottom, cx = g.crestApexY, g.bottomY, g.cx
    local H, TW, TH = bottom - top, P.tw, P.th
    local row = 0
    for sy = 0, H - 1, STEP do
        local t = sy / H
        local tn = min(1, (sy + STEP) / H)
        local rel = P.relCrest * (1 - t ^ (1 / P.tPow))
        local relNext = P.relCrest * (1 - tn ^ (1 / P.tPow))
        local dv = min(20, max(0.05, (rel - relNext) * P.density))
        local v = ((camZ + rel) * P.density) % TH
        local v0, v1 = v / TH, (v + dv) / TH
        if roll then v0, v1 = row * 2, row * 2 + 1 end
        ds.rel[row], ds.dv[row] = rel, dv
        row = row + 1
        local hs = P.scale * (0.44 + 1.06 * t)
        local syK = (STEP + 1) / dv
        local seg = (t < 0.3) and 8 or 32
        for segX = x, x + w - 1, seg do
            local segW = min(seg, x + w - segX)
            local segY = g.latY((segX + segW / 2) - cx, t)
            if segY < bottom + 30 then
                local vx, vw = (segX - cx) / hs, segW / hs
                qm:rect(segX, floor(segY), hs * vw, syK * dv,
                    vx / TW, v0, (vx + vw) / TW, v1, 1, 1, 1, 1)
            end
        end
    end
    ds.count, ds.rows = qm.n, row
    qm:upload(0, qm.n)
end

-- Desenha com a cor atual.
function GroundRoll.draw(ds, g, x, w, camZ, img, P)
    local prev = love.graphics.getShader()
    local roll = nil
    if prev == nil and GroundRoll.ENABLED then
        roll = rollShader(ceil((g.bottomY - g.crestApexY) / STEP) + 1)
    end
    if ds.x ~= x or ds.w ~= w or ds.cx ~= g.cx or ds.top ~= g.crestApexY
       or ds.bottom ~= g.bottomY or ds.R ~= g.R or ds.roll ~= roll
       or (not roll and ds.camZ ~= camZ) then
        ds.x, ds.w, ds.cx, ds.R = x, w, g.cx, g.R
        ds.top, ds.bottom, ds.roll = g.crestApexY, g.bottomY, roll
        build(ds, g, x, w, camZ, P, roll)
    end
    ds.camZ = camZ
    if roll then
        local fp, rel, dv = roll.fp, ds.rel, ds.dv
        local density, th = P.density, P.th
        for i = 0, ds.rows - 1 do
            local v = ((camZ + rel[i]) * density) % th
            fp[i * 2], fp[i * 2 + 1] = v / th, (v + dv[i]) / th
        end
        roll.s:send("ROLL", roll.data)
        love.graphics.setShader(roll.s)
    end
    ds.qm:draw(0, ds.count, img)
    if roll then love.graphics.setShader(prev) end
end

return GroundRoll
