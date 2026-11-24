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

local function expectedNext(map, node)
    local row = map.floors[node.mapFloor + 1]
    if not row then return nil end
    local out = {}
    for _, j in ipairs(node.mapNext or {}) do out[#out + 1] = row[j] and row[j].type end
    return #out > 0 and out or nil
end

local function same(a, b)
    if a == nil or b == nil then return a == b end
    if #a ~= #b then return false end
    for i = 1, #a do if a[i] ~= b[i] then return false end end
    return true
end

local function str(list)
    return list and table.concat(list, ",") or "nada"
end

local function armAt(WorldRoad, bio, canvas, i, rel)
    local p = { i = i, rel = rel, n = 0, sum = 0, geo = 0 }
    WorldRoad._armProbe = p
    frame(WorldRoad, bio, canvas)
    WorldRoad._armProbe = nil
    return p
end

local function overlap(a, b)
    return a.x < b.x2 and b.x1 < a.x + a.w and a.y < b.y2 and b.y1 < a.y + a.h
end

local function pickOf(choices)
    for i, n in ipairs(choices) do
        if n.type == "rest" or n.type == "shop" or n.type == "event" then return i end
    end
    return 1
end

local function walkAct(t, WorldRoad, MapManager, act, canvas)
    local map = MapManager.buildActMap(act)
    WorldRoad.setForkMap(map)

    local bad, total = {}, 0
    for r = 1, #map.floors do
        for _, node in ipairs(map.floors[r]) do
            total = total + 1
            local got = WorldRoad.nextTypesOf(MapManager.copyNode(node))
            local want = expectedNext(map, node)
            if not same(got, want) then
                bad[#bad + 1] = ("andar %d: %s~=%s"):format(r, str(got), str(want))
            end
        end
    end
    t:check(("ato %d: placa de cada nó = ligações do mapa (%d nós, %d erradas %s)")
        :format(act, total, #bad, bad[1] or ""), #bad == 0)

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

        for i = 1, f.n do
            local node = f.nodes[i]
            local name = ("%s opção %d (%s)"):format(tag, i, node.type)
            local want = expectedNext(map, node)
            local sg = f._signs and f._signs[i]
            t:check(("%s: placa %s = mapa %s"):format(name, str(sg and sg.types), str(want)),
                sg ~= nil and same(sg.types, want))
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
            if sg then
                local hit
                for j = 1, f.n do
                    local b = f.markBoxes[j]
                    if j ~= i and b and overlap(sg, b) then hit = j end
                end
                t:check(("%s: placa não cobre a opção vizinha %s"):format(name, tostring(hit or "-")), hit == nil)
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
        castleW[fl] = WorldRoad._castleTop and WorldRoad._castleTop.w or 0
        choices = MapManager.choicesFrom(map, fl + 1, chosen or f.nodes[pick])
    end
    for fl = 2, M.FLOORS do
        t:check(("ato %d: castelo cresce do andar %d para o %d (%.1f -> %.1f px)")
            :format(act, fl - 1, fl, castleW[fl - 1], castleW[fl]), castleW[fl] > castleW[fl - 1])
    end
end

function M.run()
    local t = TK.new("encruzilhada: nenhuma opção encerra a estrada, placas batem com o mapa, castelo cresce")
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
        for fl = 1, MapManager.FLOORS_PER_ACT - 1 do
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
    end)
    love.timer.getTime = realTime
    WorldRoad._armProbe = nil
    WorldRoad.setForkMap(nil)
    canvas:release()
    t:truthy("execução sem erro: " .. tostring(err), ok)
    WorldRoad.resetRun()
    WorldRoad.clearCache()
    return t:done()
end

return M
