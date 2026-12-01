local TK = require("tools.testkit")

local M = {}

local W, H = 1920, 1080
local TOP = 80
M.ACTS = { 1, 3 }
M.FLOORS = 3

local function frame(WorldRoad, bio, canvas)
    love.graphics.setCanvas(canvas)
    love.graphics.clear(0, 0, 0, 1)
    WorldRoad.draw(0, TOP, W, H - TOP, bio)
    WorldRoad.drawOverlays(0, TOP, W, H - TOP)
    love.graphics.setCanvas()
end

local function step(WorldRoad, bio, canvas, n, cond)
    local i = 0
    while (n and i < n) or (cond and cond()) do
        i = i + 1
        WorldRoad.update(1 / 30)
        frame(WorldRoad, bio, canvas)
        if i > 900 then break end
    end
end

local function lum(r, g, b) return 0.30 * r + 0.59 * g + 0.11 * b end

local function median(v)
    if #v == 0 then return 0 end
    table.sort(v)
    return v[math.floor((#v + 1) / 2)]
end

local function tipOf(WorldRoad, bio, canvas)
    frame(WorldRoad, bio, canvas)
    local TS = WorldRoad._tipSpans
    local img = canvas:newImageData()
    local tip, ref, n, green = {}, {}, 0, 0
    for i = 1, TS.n do
        local l, r, y = TS.sl[i], TS.sr[i], TS.y[i]
        if TS.a[i] > 0.5 and r - l >= 8 then
            for x = math.floor(l + (r - l) * 0.2), math.floor(r - (r - l) * 0.2), 2 do
                for yy = math.floor(y) + 3, math.floor(y) + 6 do
                    if x >= 0 and x < W and yy >= 0 and yy < H then
                        local pr, pg, pb = img:getPixel(x, yy)
                        n = n + 1
                        tip[#tip + 1] = lum(pr, pg, pb)
                        if pg > pr * 1.08 and pg > pb then green = green + 1 end
                    end
                end
            end
        end
    end
    for x = W / 2 - 20, W / 2 + 20, 2 do
        for yy = H - 70, H - 50, 2 do
            local pr, pg, pb = img:getPixel(x, yy)
            ref[#ref + 1] = lum(pr, pg, pb)
        end
    end
    img:release()
    return n, green / math.max(1, n), median(tip), median(ref)
end

local function tipCheck(t, WorldRoad, bio, canvas, tag)
    local n, green, tl, rl = tipOf(WorldRoad, bio, canvas)
    t:check(("%s: ponta da trilha sem grama por cima (%d px, %.1f%% verde)"):format(tag, n, green * 100),
        n > 0 and green < 0.06)
    t:check(("%s: ponta da trilha escura, sem linha clara (luz %.3f, estrada perto %.3f)"):format(tag, tl, rl),
        n > 0 and tl < rl * 0.8)
end

local function armAt(WorldRoad, bio, canvas, i, rel)
    local p = { i = i, rel = rel, n = 0, sum = 0, geo = 0 }
    WorldRoad._armProbe = p
    frame(WorldRoad, bio, canvas)
    WorldRoad._armProbe = nil
    return p
end

local function pickOf(choices)
    for i, n in ipairs(choices) do
        if n.type == "rest" or n.type == "shop" or n.type == "event" then return i end
    end
    return 1
end

local function walkAct(t, WorldRoad, MapManager, act, canvas)
    local map = MapManager.buildActMap(act)

    WorldRoad.clearCache()
    WorldRoad.restoreProgress(act, 1)
    love.math.setRandomSeed(7)
    math.randomseed(7)
    WorldRoad._rng:setSeed(0xC0FFEE + act)
    WorldRoad._time = 0
    WorldRoad._birds, WorldRoad._critters, WorldRoad._ambient = {}, {}, {}
    WorldRoad.setBiome(act)
    WorldRoad._blend, WorldRoad._prevBiomeIndex, WorldRoad._birdTimer = nil, nil, 1e9
    step(WorldRoad, act, canvas, 20)

    local MARK = WorldRoad.FORK_MARK_REL
    local castleW = {}
    local choices = MapManager.choicesFrom(map, 1, nil)
    for fl = 1, M.FLOORS do
        local tag = ("ato %d andar %d"):format(act, fl)
        WorldRoad.showFork(choices, function() end)
        step(WorldRoad, act, canvas, nil, function() return WorldRoad._fork == nil end)
        local f = WorldRoad._fork
        step(WorldRoad, act, canvas, 45)
        t:check(("%s: encruzilhada abriu com %d opções"):format(tag, #choices), f ~= nil and f.n == #choices)
        if not f then return end
        tipCheck(t, WorldRoad, act, canvas, tag)

        for i = 1, f.n do
            local node = f.nodes[i]
            local name = ("%s opção %d (%s)"):format(tag, i, node.type)
            t:check(("%s: sem placa ao lado da opção"):format(name), f._signs == nil and f.next == nil)
            t:eq(("%s: trilha não some depois do marco"):format(name), WorldRoad.forkFarK(f, i, MARK + 6), 1)
            local far = armAt(WorldRoad, act, canvas, i, MARK + 5)
            t:check(("%s: trilha desenhada adiante do marco (%d linhas)"):format(name, far.n), far.n > 0)
            local geo = f._geo and f._geo[i]
            if geo and not WorldRoad.isWalkType(node.type) then
                local p = armAt(WorldRoad, act, canvas, i, MARK)
                local off = p.n > 0 and ((geo.px < p.xL) or (geo.px > p.xR))
                t:check(("%s: marco na clareira ao lado da trilha (centro %.0f, trilha %.0f..%.0f)")
                    :format(name, geo.px, p.xL or -1, p.xR or -1), geo.clear ~= 0 and off)
            end
        end

        local pick = pickOf(choices)
        local b = f.markBoxes[pick]
        WorldRoad.forkMousePressed((b.x1 + b.x2) / 2, (b.y1 + b.y2) / 2)
        local chosen
        f.onChosen = function(node) chosen = node end
        step(WorldRoad, act, canvas, nil, function() return WorldRoad._fork ~= nil end)
        local s = WorldRoad._stop
        t:check(("%s: depois de escolher %s, a estrada segue (reveal %.2f)")
            :format(tag, tostring(chosen and chosen.type), s and s.reveal or -1), s ~= nil and s.reveal >= 1)
        if chosen and not WorldRoad.isWalkType(chosen.type) then
            local lm = WorldRoad._landmark
            t:check(("%s: %s parado na clareira, fora do meio da estrada"):format(tag, chosen.type),
                lm ~= nil and (lm.clear or 0) ~= 0)
        end
        step(WorldRoad, act, canvas, 45)
        tipCheck(t, WorldRoad, act, canvas, tag .. " estrada seguindo")
        castleW[fl] = WorldRoad._castleTop and WorldRoad._castleTop.w or 0
        choices = MapManager.choicesFrom(map, fl + 1, chosen or f.nodes[pick])
    end
    for fl = 2, M.FLOORS do
        t:check(("ato %d: castelo cresce do andar %d para o %d (%.1f -> %.1f px)")
            :format(act, fl - 1, fl, castleW[fl - 1], castleW[fl]), castleW[fl] > castleW[fl - 1])
    end
end

function M.run()
    local t = TK.new("encruzilhada: nenhuma opção encerra a estrada, sem placas, ponta escura sem grama, castelo cresce")
    _G.EventManager = _G.EventManager or require("engine.EventManager")
    _G.Event = _G.Event or require("engine.Event")
    local Rng = require("src.systems.Rng")
    local MapManager = require("src.systems.MapManager")
    local WorldRoad = require("src.ui.WorldRoad")
    local canvas = love.graphics.newCanvas(W, H)
    local realTime = love.timer.getTime
    love.timer.getTime = function() return 100 end
    local ok, err = pcall(function()
        for _, act in ipairs(M.ACTS) do
            Rng.setActive(Rng.new(617 + act))
            walkAct(t, WorldRoad, MapManager, act, canvas)
            collectgarbage()
        end
        local ws, ps, grow, full = {}, {}, true, nil
        for fl = 1, MapManager.FLOORS_PER_ACT do
            WorldRoad.restoreProgress(2, fl)
            WorldRoad.setBiome(2)
            frame(WorldRoad, 2, canvas)
            local c = WorldRoad._castleTop
            ws[fl], ps[fl] = c and c.w or 0, c and c.progress or 0
            if fl > 1 then
                if ps[fl - 1] < 1 and ws[fl] <= ws[fl - 1] then grow = false end
                if ps[fl - 1] >= 1 and ws[fl] < ws[fl - 1] then grow = false end
            end
            if not full and ps[fl] >= 1 then full = fl end
        end
        t:check(("castelo cresce andar a andar até o tamanho cheio (andar 1 %.1f px, cheio no andar %s, andar %d %.1f px)")
            :format(ws[1], tostring(full or "-"), #ws, ws[#ws]), grow)
        t:eq("castelo só chega ao tamanho cheio no andar do chefe", full, MapManager.FLOORS_PER_ACT)
        t:check(("castelo começa longe: andar 1 tem %.0f%% da largura cheia"):format(ws[1] / ws[#ws] * 100),
            ws[1] < ws[#ws] * 0.22)
        local ratio, rmin, rmax = nil, math.huge, 0
        for fl = 2, #ws do
            ratio = ws[fl] / math.max(1, ws[fl - 1])
            rmin, rmax = math.min(rmin, ratio), math.max(rmax, ratio)
        end
        t:check(("castelo aproxima aos poucos: cada andar cresce entre %.2fx e %.2fx"):format(rmin, rmax),
            rmin > 1.05 and rmax < 1.35)
    end)
    love.timer.getTime = realTime
    WorldRoad._armProbe = nil
    canvas:release()
    t:truthy("execução sem erro: " .. tostring(err), ok)
    WorldRoad.resetRun()
    WorldRoad.clearCache()
    return t:done()
end

return M
