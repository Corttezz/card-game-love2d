local M = {}

-- Tempo de quadro da estrada em 1920x1080, parado e viajando, por ato, com perfil de CPU (jit.profile).
-- PERF_ACTS filtra os atos; PERF_PROF=0 desliga o perfil. Mede CPU do quadro (flushBatch), sem esperar a GPU.
local W, H, TOP = 1920, 1080, 52

local function patchDims(w, h)
    local o = { love.graphics.getWidth, love.graphics.getHeight, love.graphics.getDimensions }
    love.graphics.getWidth = function() return w end
    love.graphics.getHeight = function() return h end
    love.graphics.getDimensions = function() return w, h end
    return function()
        love.graphics.getWidth, love.graphics.getHeight, love.graphics.getDimensions = o[1], o[2], o[3]
    end
end

local function pct(s, p)
    if #s == 0 then return 0 end
    return s[math.max(1, math.min(#s, math.ceil(#s * p)))]
end

function M.run(arg)
    local label = tostring(arg or "perf")
    -- "rotulo+grass+weather+contact": desliga camadas para medir quanto cada uma custa
    local off = {}
    for part in label:gmatch("%+(%a+)") do off[part] = true end
    require("src.ui.PixelCanvas").enableNearest()
    _G.EventManager = _G.EventManager or require("engine.EventManager")
    _G.Event = _G.Event or require("engine.Event")
    local WorldRoad = require("src.ui.WorldRoad")
    local undo = {}
    local function stub(mod, name)
        local M = require(mod)
        undo[#undo + 1] = { M, name, M[name] }
        M[name] = function() end
    end
    if off.grass then require("engine.GrassField").disabled = true end
    _G.gameSettings = _G.gameSettings or {}
    local prevLite = _G.gameSettings.lightMode
    _G.gameSettings.lightMode = off.lite or nil
    -- tempo de CPU dentro da grama, por quadro
    local GF = require("engine.GrassField")
    local gfDraw, gfMs = GF.draw, 0
    GF.draw = function(ctx)
        local t0 = love.timer.getTime()
        gfDraw(ctx)
        gfMs = gfMs + (love.timer.getTime() - t0) * 1000
    end
    undo[#undo + 1] = { GF, "draw", gfDraw }
    if off.weather then require("engine.WeatherEngine").disabled = true end
    if off.contact then
        stub("engine.ContactShadow", "queue")
        stub("engine.ContactShadow", "queueDisc")
        stub("engine.ContactShadow", "flush")
        stub("engine.ContactShadow", "drawAcc")
    end
    local restore = patchDims(W, H)
    local cv = love.graphics.newCanvas(W, H)
    local only = os.getenv("PERF_ACTS")
    local useProf = os.getenv("PERF_PROF") ~= "0"
    local okp, prof = pcall(require, "jit.profile")
    if not okp then useProf = false end
    local counts, total = {}, 0
    local aborts
    if os.getenv("PERF_JITV") == "1" then
        local jutil = require("jit.util")
        aborts = {}
        jit.attach(function(what, tr, func, pc, otr, oex)
            if what == "abort" then
                local fi = jutil.funcinfo(func, pc)
                local okv, vmdef = pcall(require, "jit.vmdef")
                local msg = okv and vmdef.traceerr and vmdef.traceerr[otr] or tostring(otr)
                if type(msg) == "string" and oex then msg = msg:gsub("%%d", tostring(oex)) end
                local key = string.format("%s: %s", tostring(fi.loc), tostring(msg))
                aborts[key] = (aborts[key] or 0) + 1
            elseif what == "flush" then
                aborts["<FLUSH>"] = (aborts["<FLUSH>"] or 0) + 1
            end
        end, "trace")
    end
    local depth = tonumber(os.getenv("PERF_DEPTH") or "") or 1
    local rows = {}

    local function frame(act)
        WorldRoad.update(1 / 60)
        love.graphics.setCanvas(cv)
        love.graphics.clear(0, 0, 0, 1)
        WorldRoad.draw(0, TOP, W, H - TOP, act)
        WorldRoad.drawOverlays(0, TOP, W, H - TOP)
        love.graphics.setCanvas()
        love.graphics.flushBatch()
    end

    local function measure(act, n, tag)
        local s = {}
        if useProf then
            prof.start("fi1", function(th, samples)
                local where = prof.dumpstack(th, "pl < ", depth)
                counts[where] = (counts[where] or 0) + samples
                total = total + samples
            end)
        end
        collectgarbage("collect")
        gfMs = 0
        GF.resetStats()
        for _ = 1, n do
            local t0 = love.timer.getTime()
            frame(act)
            s[#s + 1] = (love.timer.getTime() - t0) * 1000
        end
        if useProf then prof.stop() end
        table.sort(s)
        local st = GF.stats
        local line = string.format("ato%d %-9s med %6.2f ms  p95 %6.2f ms  max %6.2f ms  grama %5.2f ms/q  %d quads/q  builds %d replays %d",
            act, tag, pct(s, 0.5), pct(s, 0.95), s[#s], gfMs / n, math.floor(st.sprites / n), st.builds, st.replays)
        rows[#rows + 1] = line
        print("[perfv] " .. line)
    end

    for act = 1, 6 do
        if not only or only:find(tostring(act), 1, true) then
            love.math.setRandomSeed(42)
            math.randomseed(42)
            WorldRoad.clearCache()
            WorldRoad.resetRun()
            WorldRoad._birdTimer = 1e9
            WorldRoad.restoreProgress(act, 1)
            WorldRoad._blend, WorldRoad._prevBiomeIndex = nil, nil
            for _ = 1, 4000 do
                if WorldRoad.isPrewarmed(act) then break end
                WorldRoad.prewarmTick(0.05)
            end
            for _ = 1, 60 do frame(act) end
            measure(act, 120, "parado")
            WorldRoad.travel({ distance = 40, duration = 30 })
            for _ = 1, 20 do frame(act) end
            measure(act, 180, "viajando")
            WorldRoad._travel = nil
        end
    end
    if useProf and total > 0 then
        local list = {}
        for k, v in pairs(counts) do list[#list + 1] = { k, v } end
        table.sort(list, function(a, b) return a[2] > b[2] end)
        for i = 1, math.min(30, #list) do
            local l = string.format("%5.1f%%  %s", list[i][2] * 100 / total, list[i][1])
            rows[#rows + 1] = l
            print("[perfp] " .. l)
        end
    end
    if aborts then
        jit.attach(function() end)
        local list = {}
        for k, v in pairs(aborts) do list[#list + 1] = { k, v } end
        table.sort(list, function(a, b) return a[2] > b[2] end)
        for i = 1, math.min(40, #list) do
            local l = string.format("%6d  %s", list[i][2], list[i][1])
            rows[#rows + 1] = l
            print("[jitv] " .. l)
        end
    end
    love.filesystem.createDirectory("perf_viagem")
    love.filesystem.write("perf_viagem/" .. label:gsub("%+", "_") .. ".txt", table.concat(rows, "\n"))
    cv:release()
    restore()
    require("engine.GrassField").disabled = nil
    _G.gameSettings.lightMode = prevLite
    require("engine.WeatherEngine").disabled = nil
    for i = #undo, 1, -1 do undo[i][1][undo[i][2]] = undo[i][3] end
    return true
end

return M
