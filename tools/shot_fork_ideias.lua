local M = {}

M.DT = 1 / 60
M.HOURS = { 0.62, 0.82, 1.0 }

local function api() return _G.__cheatApi end
local function state() return api() and api().state() end

function M.run()
    local Flow = require("tools.estrada_fluxo")
    local W, H = (os.getenv("IDEIA_RES") or "1920x1080"):match("^(%d+)x(%d+)$")
    W, H = tonumber(W), tonumber(H)
    require("src.ui.WorldRoad")
    local GF = require("engine.GrassField")
    if os.getenv("IDEIA_SPLIT") then GF.SPLIT = tonumber(os.getenv("IDEIA_SPLIT")) end
    if os.getenv("IDEIA_SEM_GRAMA") then GF.disabled = true end
    if os.getenv("IDEIA_GAP") then GF.ROW_GAP = tonumber(os.getenv("IDEIA_GAP")) end
    local ok, err = Flow.boot(W, H)
    if not ok then print("[FAIL] boot: " .. tostring(err)) return false end
    local WorldRoad = require("src.ui.WorldRoad")
    if os.getenv("IDEIA_SPREAD") then require("engine.GrassField").ROW_SPREAD = tonumber(os.getenv("IDEIA_SPREAD")) end
    if os.getenv("IDEIA_SEM_PE") then WorldRoad.footTufts = nil end
    if os.getenv("IDEIA_ROAD_OLD") then WorldRoad.ROAD_FAR = 0.30; WorldRoad.FORK_RETURN.k = 0.55 end
    local CheatMode = require("src.systems.CheatMode")
    local MapManager = require("src.systems.MapManager")
    local dir = os.getenv("SHOT_DIR") or "fork_ideias"
    local tag = os.getenv("SHOT_TAG") or "base"
    love.filesystem.createDirectory(dir)
    local cv = love.graphics.newCanvas(W, H)

    if os.getenv("IDEIA_HOURS") then
        M.HOURS = {}
        for v in os.getenv("IDEIA_HOURS"):gmatch("[%d%.]+") do M.HOURS[#M.HOURS + 1] = tonumber(v) end
    end
    local forced
    local realSet = WorldRoad.setTimeOfDay
    WorldRoad.setTimeOfDay = function(t, instant)
        if forced then return realSet(forced, true) end
        return realSet(t, instant)
    end

    local ordem = os.getenv("IDEIA_ORDEM") and { rec = {}, bad = {}, nBad = 0, frames = 0, shot = 0 } or nil
    local TREE = { tree = true, pine = true, deadtree = true, bush = true }
    if ordem then
        WorldRoad._seq = function(tag, p, ci, x, y, w, h, a)
            if type(p) ~= "table" or not p.z or (a or 0) < 0.3 then return end
            local r = ordem.rec
            r[#r + 1] = { tag = tag, kind = (p.kind or tag) .. "#" .. tostring(ci) .. "@" .. debug.getinfo(2, "S").short_src:match("[^/\\]+$") .. ":" .. debug.getinfo(2, "l").currentline .. "/" .. (debug.getinfo(3, "l") or {}).currentline, z = p.z, x0 = x - w / 2, x1 = x + w / 2,
                y0 = y - h, y1 = y, tree = tag == "prop" and TREE[p.kind] and ci == 0, ci = ci }
        end
    end
    local function checkOrder(label)
        local r = ordem.rec
        ordem.frames = ordem.frames + 1
        local found
        for i = 1, #r do
            local A = r[i]
            if A.tree then
                for j = i + 1, #r do
                    local B = r[j]
                    if B.z > A.z + 0.02 and B.x1 > A.x0 + 4 and B.x0 < A.x1 - 4 and B.y1 > A.y0 and B.y1 < A.y1 - 6 then
                        local key = A.kind .. ">" .. B.tag .. ":" .. B.kind
                        ordem.bad[key] = (ordem.bad[key] or 0) + 1
                        ordem.nBad = ordem.nBad + 1
                        found = found or (("%s z%.2f foot%d | %s:%s z%.2f foot%d"):format(A.kind, A.z, A.y1, B.tag, B.kind, B.z, B.y1))
                    end
                end
            end
        end
        for i = #r, 1, -1 do r[i] = nil end
        if found and ordem.shot < 3 then
            ordem.shot = ordem.shot + 1
            print("ordem " .. label .. ": " .. found .. " camZ " .. string.format("%.2f", WorldRoad._camZ or -1))
            return true
        end
    end
    local function tick(n, stop)
        for i = 1, n do
            love.update(M.DT)
            if ordem and i % 12 == 0 then
                for k = #ordem.rec, 1, -1 do ordem.rec[k] = nil end
                love.graphics.setCanvas(cv)
                love.graphics.origin()
                love.draw()
                love.graphics.setCanvas()
                if checkOrder("t" .. i) then
                    local d = cv:newImageData()
                    d:encode("png", dir .. "/ordem_" .. ordem.shot .. ".png")
                    d:release()
                end
            end
            love.graphics.present()
            if stop and stop() then return true end
        end
        return false
    end

    local function settle()
        tick(900, function()
            if state() == "mapSelection" then
                CheatMode.rush = false
                CheatMode.pending().forkPick = nil
            end
            local f = WorldRoad._fork
            return state() == "mapSelection" and f and (f.animIn or 0) >= 1
        end)
        tick(30)
    end

    local function shoot(name)
        if ordem then for k = #ordem.rec, 1, -1 do ordem.rec[k] = nil end end
        for _ = 1, 4 do
            if ordem then for k = #ordem.rec, 1, -1 do ordem.rec[k] = nil end end
            love.graphics.setCanvas(cv)
            love.graphics.clear(0, 0, 0, 1)
            love.graphics.origin()
            love.draw()
        end
        love.graphics.setCanvas()
        if ordem then checkOrder(name) end
        love.graphics.present()
        local d = cv:newImageData()
        d:encode("png", dir .. "/" .. name .. ".png")
        d:release()
        if os.getenv("IDEIA_AUDIT") then
            local SL, out = require("engine.SceneLight"), {}
            for i = 1, SL.count() do
                local l = SL.at(i)
                out[i] = ("%s %.0f %.0f %.0f %.0f"):format(l.name or "?", l.x, l.y, l.g, l.r)
            end
            love.filesystem.write(dir .. "/" .. name .. ".txt", table.concat(out, "\n"))
        end
    end

    local pass = true
    local okRun, errRun = pcall(function()
        CheatMode.rush = false
        local Rng = require("src.systems.Rng")
        Rng.setActive(Rng.new(tonumber(os.getenv("IDEIA_SEED") or "618")))
        love.math.setRandomSeed(tonumber(os.getenv("IDEIA_SEED") or "618"))
        math.randomseed(tonumber(os.getenv("IDEIA_SEED") or "618"))
        local r = api().game().runManager.currentRun
        r.actMap = nil
        CheatMode.goToAct(tonumber(os.getenv("IDEIA_ACT") or "1"), false)
        settle()
        r = api().game().runManager.currentRun
        r.floorInAct = 2
        r.currentFloor = 2
        r.pendingNodes = nil
        local nodes = {}
        for i, ty in ipairs(os.getenv("IDEIA_NOS") == "evento" and { "event", "elite", "shop" } or os.getenv("IDEIA_NOS") == "direita" and { "battle", "shop", "rest" } or { "rest", "battle", "shop" }) do nodes[i] = MapManager._makeNode(ty, 3, 1) end
        require("src.systems.EnemyRoster").assignNodes(r, nodes)
        r.pendingNodes = nodes
        r.floorInAct = 3
        r.currentFloor = 3
        WorldRoad._fork = nil
        WorldRoad._landmark = nil
        api().showMapSelection()
        settle()
        for _, hr in ipairs(M.HOURS) do
            forced = hr
            realSet(hr, true)
            tick(20)
            shoot("aquece")
            tick(220)
            shoot(("%s_hora%03d"):format(tag, math.floor(hr * 100 + 0.5)))
        end
    end)
    if okRun and os.getenv("IDEIA_POSTE_CURVA") then
        okRun, errRun = pcall(function()
            local LE = require("engine.LuminaireEngine")
            local post
            for _, p in ipairs(WorldRoad._props) do
                local d = LE.def(p.bid, p.kind)
                if d and d.roadside then post = p end
            end
            local draw, z = WorldRoad.draw, post.z
            local rel
            WorldRoad.draw = function(...)
                post.z = WorldRoad._camZ + rel
                table.sort(WorldRoad._props, function(m, n) return m.z > n.z end)
                return draw(...)
            end
            for i, r in ipairs({ 31, 28.5, 26.6, 25.4, 24, 20 }) do
                rel = r
                shoot("poste" .. i)
            end
            WorldRoad.draw, post.z = draw, z
        end)
    end
    if okRun and os.getenv("IDEIA_AUDIT") then
        okRun, errRun = pcall(function()
            local r = api().game().runManager.currentRun
            local nodes = {}
            for i, ty in ipairs({ "event", "elite", "shop" }) do nodes[i] = MapManager._makeNode(ty, 3, 1) end
            require("src.systems.EnemyRoster").assignNodes(r, nodes)
            r.pendingNodes = nodes
            WorldRoad._fork, WorldRoad._landmark = nil, nil
            api().showMapSelection()
            settle()
            tick(120)
            shoot(tag .. "_evento")
            WorldRoad.forkChoose(2)
            local n, k = 0, 0
            tick(1200, function()
                n = n + 1
                local every = tonumber(os.getenv("IDEIA_PASSO") or "30")
                if n % every == 0 and k < 12 and (state() ~= "playing" or WorldRoad._travel) then
                    k = k + 1
                    shoot(tag .. "_viagem" .. k)
                elseif n % 6 == 0 then
                    love.graphics.setCanvas(cv)
                    love.graphics.origin()
                    love.draw()
                    love.graphics.setCanvas()
                end
                return state() == "playing" and not WorldRoad._travel and CheatMode.combatReady(true)
            end)
            for q = 1, 4 do
                tick(75)
                shoot(tag .. "_chega" .. q)
            end
            tick(240)
            shoot(tag .. "_batalha")
        end)
    end
    if okRun and os.getenv("IDEIA_INIMIGOS") then
        okRun, errRun = pcall(function()
            local act = tonumber(os.getenv("IDEIA_ACT") or "1")
            local r = api().game().runManager.currentRun
            local BL = require("engine.BodyLight")
            local function par(name)
                BL.on = false
                shoot(name .. "_antes")
                BL.on = true
                shoot(name .. "_depois")
                if os.getenv("IDEIA_CUSTO") then
                    local px = love.graphics.newCanvas(1, 1)
                    local function go(on)
                        BL.on = on
                        local t0 = love.timer.getTime()
                        for _ = 1, 20 do
                            love.graphics.setCanvas({ cv, stencil = true })
                            love.draw()
                            love.graphics.setCanvas()
                        end
                        love.graphics.setCanvas(px)
                        love.graphics.draw(cv)
                        love.graphics.setCanvas()
                        px:newImageData()
                        return (love.timer.getTime() - t0) * 50
                    end
                    go(true) go(false)
                    local on, off = 1e9, 1e9
                    local p0 = BL.stats.props
                    for _ = 1, 12 do on, off = math.min(on, go(true)), math.min(off, go(false)) end
                    love.filesystem.append(dir .. "/custo.txt", ("%s com %.2f ms sem %.2f ms, %.0f objetos por quadro, %d mapas, %.0f MB\n"):format(name, on, off,
                        (BL.stats.props - p0) / 240, BL._S.baked, love.graphics.getStats().texturememory / 1048576))
                    BL.on = true
                end
            end
            for id in os.getenv("IDEIA_INIMIGOS"):gmatch("[%w_]+") do
                CheatMode.leaveCurrent()
                r.floorInAct = 5
                r.currentFloor = (act - 1) * MapManager.FLOORS_PER_ACT + 5
                local nodes = { MapManager._makeNode("battle", 5, act), MapManager._makeNode("rest", 5, act) }
                require("src.systems.EnemyRoster").assignNodes(r, nodes)
                nodes[1].enemyId = id
                r.pendingNodes = nodes
                WorldRoad._fork, WorldRoad._landmark = nil, nil
                api().showMapSelection()
                settle()
                WorldRoad.forkChoose(1)
                local n = 0
                tick(1500, function()
                    n = n + 1
                    if n % 6 == 0 then
                        love.graphics.setCanvas(cv)
                        love.graphics.origin()
                        love.draw()
                        love.graphics.setCanvas()
                    end
                    return n > 110 and state() == "playing" and not WorldRoad._travel and CheatMode.combatReady(true)
                end)
                local ER = require("src.ui.EnemyRenderer")
                local calm = 0
                tick(900, function()
                    n = n + 1
                    if n % 6 == 0 then
                        love.graphics.setCanvas(cv)
                        love.graphics.origin()
                        love.draw()
                        love.graphics.setCanvas()
                    end
                    calm = ER.getLastFoot() and not ER.isArriving() and calm + 1 or 0
                    return calm > 150
                end)
                WorldRoad._landmark = nil
                for h in (os.getenv("IDEIA_LUZ_HORAS") or "0.82"):gmatch("[%d%.]+") do
                    forced = tonumber(h)
                    realSet(forced, true)
                    tick(12)
                    shoot("aquece")
                    par(tag .. "_" .. id .. "_" .. math.floor(forced * 100 + 0.5))
                    if os.getenv("IDEIA_AUDIT_LUZ") then
                        local P, out = BL._S.prev, {}
                        for i = 1, P.n do out[i] = ("%.0f,%.0f r%.0f c%.2f z%s"):format(P[i].x, P[i].y, P[i].r, P[i].c[1], tostring(P[i].z)) end
                        love.filesystem.append(dir .. "/luzes.txt", id .. " " .. h .. " pick" .. #BL._S.pick .. " | " .. table.concat(out, " ; ") .. "\n")
                    end
                end
                local b = ER.getLastFoot()
                love.filesystem.write(dir .. "/" .. tag .. "_" .. id .. ".txt",
                    ("%d %d %d %d"):format(b.drawX, b.drawY, b.iw * b.scale, b.ih * b.scale))
            end
        end)
    end
    if okRun and os.getenv("IDEIA_CHEFE") then
        okRun, errRun = pcall(function()
            local BL, ER, BC = require("engine.BodyLight"), require("src.ui.EnemyRenderer"), require("src.ui.BossCinematic")
            CheatMode.goToAct(tonumber(os.getenv("IDEIA_ACT") or "1"), true)
            settle()
            WorldRoad.forkChoose(1)
            local n, calm = 0, 0
            tick(4200, function()
                n = n + 1
                if n % 6 == 0 then
                    love.graphics.setCanvas(cv)
                    love.graphics.origin()
                    love.draw()
                    love.graphics.setCanvas()
                end
                calm = state() == "playing" and ER.getLastFoot() and CheatMode.combatReady(true) and calm + 1 or 0
                return calm > 90
            end)
            BL.on = false
            shoot(tag .. "_chefe_antes")
            BL.on = true
            shoot(tag .. "_chefe_depois")
        end)
    end
    if okRun and os.getenv("IDEIA_PARADAS") then
        okRun, errRun = pcall(function()
            local act = tonumber(os.getenv("IDEIA_ACT") or "1")
            local r = api().game().runManager.currentRun
            for _, ty in ipairs({ "shop", "rest", "event", "mini_boss" }) do
                CheatMode.leaveCurrent()
                local boss = ty == "mini_boss"
                r.floorInAct = boss and 11 or 5
                r.currentFloor = (act - 1) * MapManager.FLOORS_PER_ACT + r.floorInAct
                local nodes = boss and { MapManager._makeNode(ty, 11, act) }
                    or { MapManager._makeNode("battle", 5, act), MapManager._makeNode(ty, 5, act) }
                require("src.systems.EnemyRoster").assignNodes(r, nodes)
                r.pendingNodes = nodes
                WorldRoad._fork, WorldRoad._landmark = nil, nil
                api().showMapSelection()
                settle()
                if boss then tick(60) shoot(tag .. "_" .. ty .. "_a") end
                WorldRoad.forkChoose(boss and 1 or 2)
                local n = 0
                tick(1500, function()
                    n = n + 1
                    if n == 90 then shoot(tag .. "_" .. ty .. "_b") end
                    if n == 138 then shoot(tag .. "_" .. ty .. "_c") end
                    if n % 6 == 0 then
                        love.graphics.setCanvas(cv)
                        love.graphics.origin()
                        love.draw()
                        love.graphics.setCanvas()
                    end
                    return n > 140 and (not boss or (state() == "playing" and not WorldRoad._travel and CheatMode.combatReady(true)))
                end)
                if boss then tick(120) end
                shoot(tag .. "_" .. ty .. "_d")
            end
            CheatMode.leaveCurrent()
            r.pendingNodes = nil
            api().showMapSelection()
            settle()
            r.actNumber = act % 6 + 1
            for q = 1, 4 do
                tick(45)
                shoot(tag .. "_troca" .. q)
            end
        end)
    end
    if okRun and os.getenv("IDEIA_FLOW") then
        okRun, errRun = pcall(function()
            CheatMode.advanceFloor()
            tick(45)
            shoot(tag .. "_viagem")
            settle()
            CheatMode.jumpTo("battle")
            local seen = 0
            tick(3000, function()
                seen = seen + 1
                if seen % 40 == 0 and state() == "mapSelection" then
                    love.graphics.setCanvas(cv)
                    love.graphics.origin()
                    love.draw()
                    love.graphics.setCanvas()
                end
                return state() == "playing" and not WorldRoad._travel and CheatMode.combatReady(true)
            end)
            local C = require("ffi")
            pcall(C.cdef, "int QueryPerformanceCounter(int64_t*); int QueryPerformanceFrequency(int64_t*);")
            local q, fq = C.new("int64_t[1]"), C.new("int64_t[1]")
            C.C.QueryPerformanceFrequency(fq)
            local function now() C.C.QueryPerformanceCounter(q) return tonumber(q[0]) / tonumber(fq[0]) * 1000 end
            local function cost(label)
                local ms = {}
                if os.getenv("IDEIA_FASES") then WorldRoad._prof = {} end
                for i = 1, 120 do
                    love.update(M.DT)
                    love.graphics.setCanvas(cv)
                    love.graphics.origin()
                    local t0 = now()
                    love.draw()
                    if os.getenv("IDEIA_GPU") then
                        love.graphics.setCanvas()
                        cv:newImageData(1, 1, 0, 0, 1, 1):release()
                    end
                    ms[i] = now() - t0
                    love.graphics.setCanvas()
                    love.graphics.present()
                end
                if WorldRoad._prof then
                    local o = {}
                    for k, v in pairs(WorldRoad._prof) do o[#o + 1] = ("%s=%.2f"):format(k, v / 120) end
                    table.sort(o)
                    print("custo fases " .. label .. ": " .. table.concat(o, " "))
                    WorldRoad._prof = nil
                end
                table.sort(ms)
                print(("custo %s: p10 %.2f ms, mediana %.2f ms"):format(label, ms[12], ms[60]))
            end
            cost("viagem")
            tick(540)
            cost("batalha")
            local seq0 = WorldRoad._seq
            local seen = {}
            if os.getenv("IDEIA_POSTES") then
                WorldRoad._seq = function(tg, p, ci, x, y, w, h, al)
                    if tg == "prop" and (p.kind == "lantern" or p.kind == "brazier" or p.kind == "torch") then
                        seen[#seen + 1] = ("custo poste %s_%s z%.2f x%d pe%d w%.1f h%.1f a%.2f"):format(p.bid, p.kind, p.z, x, y, w, h, al)
                    end
                end
            end
            shoot(tag .. "_batalha")
            WorldRoad._seq = seq0
            for _, l in ipairs(seen) do print(l) end
            local rr = api().game().runManager.currentRun
            if os.getenv("IDEIA_SO_CUSTO") then return end
            for _ = 1, 7 do
                CheatMode.advanceFloor()
                settle()
                if (rr.floorInAct or 0) >= 10 then break end
            end
            forced = nil
            tick(120)
            shoot(tag .. "_fim")
        end)
    end
    if not okRun then print("[FAIL] " .. tostring(errRun)) pass = false end
    WorldRoad.setTimeOfDay = realSet
    cv:release()
    Flow.shutdown()
    print((pass and "[ok] " or "[FAIL] ") .. love.filesystem.getSaveDirectory() .. "/" .. dir)
    return pass
end

return M
