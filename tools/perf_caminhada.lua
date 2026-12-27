local M = {}

local function api() return _G.__cheatApi end
local function state() return api() and api().state() end
local function game() return api() and api().game() end
local function run()
    local g = game()
    return g and g.runManager and g.runManager.currentRun
end

local acc, on = {}, false
local now_ = love.timer.getTime
local function wrap(tbl, name, label)
    local f = tbl[name]
    tbl[name] = function(...)
        if not on then return f(...) end
        local t0 = now_()
        local a, b, c, d, e = f(...)
        acc[label] = (acc[label] or 0) + (now_() - t0) * 1000
        return a, b, c, d, e
    end
end
local function timed(label, f, ...)
    if not on then return f(...) end
    local t0 = now_()
    f(...)
    acc[label] = (acc[label] or 0) + (now_() - t0) * 1000
end

local function step()
    love.timer.step()
    local dt = math.min(love.timer.getDelta(), 1 / 15)
    if love.event then
        love.event.pump()
        for name in love.event.poll() do if name == "quit" then error("quit") end end
    end
    timed("A update", love.update, dt)
    love.graphics.origin()
    love.graphics.clear(0, 0, 0, 1)
    timed("A draw", love.draw)
    timed("A present", love.graphics.present)
end

local function wait(secs, pred)
    local t0 = love.timer.getTime()
    while love.timer.getTime() - t0 < secs do
        step()
        if pred and pred() then return true end
    end
    return pred and pred() or false
end

local function stats(list)
    table.sort(list)
    local n, sum = #list, 0
    for _, v in ipairs(list) do sum = sum + v end
    if n == 0 then return "sem quadros" end
    local worst, k = 0, math.max(1, math.floor(n * 0.01))
    for i = n - k + 1, n do worst = worst + list[i] end
    return ("n=%d media_ms=%.2f fps=%.1f p95_ms=%.2f low1_fps=%.1f max_ms=%.1f"):format(
        n, sum / n, 1000 * n / sum, list[math.max(1, math.floor(n * 0.95))], 1000 / (worst / k), list[n])
end

-- Sem isto o Windows pode baixar o relógio do processo (janela escondida = "eficiência") e a
-- mesma medição sai até 1,7x mais lenta de uma rodada para outra.
local function fullSpeed()
    if love.system.getOS() ~= "Windows" then return end
    local ffi = require("ffi")
    pcall(ffi.cdef, [[
        typedef struct { unsigned long version, control, state; } bench_throttle_t;
        void* GetCurrentProcess(void);
        int SetProcessInformation(void* h, int cls, void* info, unsigned long size);
    ]])
    local ok, r = pcall(function()
        local i = ffi.new("bench_throttle_t", 1, 1, 0)
        return ffi.C.SetProcessInformation(ffi.C.GetCurrentProcess(), 4, i, ffi.sizeof(i))
    end)
    print("[bench] relogio cheio: " .. tostring(ok and r))
end
-- Conta fixa: diz se a CPU estava na mesma velocidade em cada medição.
local function cpuMs()
    local best = 1e9
    for _ = 1, 5 do
        local t0, x = love.timer.getTime(), 0
        for i = 1, 3000000 do x = (x * 1.0000001 + i) % 1000003 end
        best = math.min(best, (love.timer.getTime() - t0) * 1000 + (x < 0 and 1 or 0))
    end
    return best
end

function M.run(mode)
    fullSpeed()
    io.stdout:setvbuf("no")
    if os.getenv("JOPT") then local o = {} for k in os.getenv("JOPT"):gmatch("[^,]+") do o[#o + 1] = k end jit.opt.start(unpack(o)) end
    mode = mode or "bench"
    local CheatMode = require("src.systems.CheatMode")
    local WorldRoad = require("src.ui.WorldRoad")
    if os.getenv("TRAILER_SIZE") ~= "0" then
        love.window.setMode(1920, 1080, { borderless = true, resizable = false, vsync = tonumber(os.getenv("BENCH_VSYNC") or "0") })
        require("tools.headless_window")._hidden = false
        require("tools.headless_window").hide()
    end
    love.load({})
    wrap(WorldRoad, "draw", "B WorldRoad.draw")
    wrap(WorldRoad, "drawOverlays", "B overlays")
    wrap(WorldRoad, "drawLightComposite", "B luz")
    wrap(WorldRoad, "update", "B WorldRoad.update")
    wrap(require("src.ui.CRTShader"), "endScene", "B crt")
    wrap(require("engine.GrassField"), "draw", "C grama")
    wrap(require("engine.ShadowEngine"), "sprite", "C sombra.sprite")
    wrap(require("engine.ShadowEngine"), "mask", "C sombra.mask")
    wrap(require("engine.ShadowEngine"), "endFrame", "C sombra.endFrame")
    wrap(require("engine.WeatherEngine"), "flushTo", "C clima.flushTo")
    wrap(require("engine.LightEngine"), "composite", "C luz.composite")
    print("[jit] " .. table.concat({ tostring(jit.status()) }, " "), jit.version)
    CheatMode.activate({ isolate = false })
    CheatMode.panelOpen = false
    CheatMode.toggleGod()
    if _G.audioSystem then _G.audioSystem:setMasterVolume(0) end
    wait(6, function() return state() ~= "boot" end)
    love.keypressed("return", "return", false)
    wait(8, function() return state() == "menu" end)
    if mode == "saves" then
        love.filesystem.createDirectory("act_saves")
        for act = 1, 6 do
            if run() then api().returnToMenu() wait(0.5) end
            api().startGame("warrior", 0)
            wait(1.0)
            local r, g = run(), game()
            r.actNumber, r.floorInAct = act, 11
            r.currentFloor = (act - 1) * 12 + 11
            r.pendingNodes = nil
            g.player.maxHealth, g.player.health = 900, 900
            CheatMode.leaveCurrent()
            require("src.scenes.GameplayScene").resumeWorld(g)
            _G.ACT_INTRO_FORCE = false
            api().showMapSelection()
            wait(20, function() return state() == "mapSelection" and r.pendingNodes ~= nil end)
            wait(1.0)
            r.currentNode = nil
            g:checkpointRun()
            local raw = love.filesystem.read("run.tool.lua")
            assert(raw, "sem save")
            love.filesystem.write("act_saves/a" .. act .. ".lua", raw)
            print(("[save] ato %d estado=%s nos=%d tipo=%s"):format(act, tostring(state()), #r.pendingNodes, tostring(r.pendingNodes[1].type)))
        end
        return true
    end
    local w, h = love.graphics.getPixelDimensions()
    print(("[bench] %dx%d cena_v2=%s %s"):format(w, h, tostring(os.getenv("CENA_V2")), select(4, love.graphics.getRendererInfo())))
    for act in (os.getenv("BENCH_ACTS") or "1,2,3,4,5,6"):gmatch("%d") do
        act = tonumber(act)
        if run() then api().returnToMenu() wait(0.5) end
        api().startGame("warrior", 0)
        wait(1.0)
        if run().actNumber ~= act then CheatMode.goToAct(act, false) end
        local pw = wait(40, function() return WorldRoad.isPrewarmed(act) end)
        wait(3)
        local still, ls = {}, love.timer.getTime()
        wait(2, function()
            local now = love.timer.getTime()
            still[#still + 1] = (now - ls) * 1000
            ls = now
        end)
        print(("[bench] ato %d parado prewarm=%s %s"):format(act, tostring(pw), stats(still)))
        CheatMode.goToAct(act, true)
        wait(40, function() return WorldRoad.isTraveling() end)
        local walk, door, draws = {}, {}, 0
        local last, t0 = love.timer.getTime(), love.timer.getTime()
        acc, on = {}, true
        if os.getenv("STAGES") == "1" then WorldRoad._prof = {} end
        local prof, counts, total = require("jit.profile"), {}, 0
        local vm = {}
        if os.getenv("PROF") then
            local depth = tonumber(os.getenv("PROF"))
            prof.start((os.getenv("PMODE") or "f") .. "i1", function(th, n, v)
                if not WorldRoad.isTraveling() then return end
                local k = prof.dumpstack(th, os.getenv("PFMT") or "pl < ", depth)
                counts[k] = (counts[k] or 0) + n
                vm[v] = (vm[v] or 0) + n
                total = total + n
            end)
        end
        local ab = {}
        if os.getenv("JITV") then
            local ju = require("jit.util")
            local okv, vmdef = pcall(require, "jit.vmdef")
            _G._abh = function(what, tr, func, pc, otr, oex)
                local k = what
                if what == "abort" then
                    local fi = ju.funcinfo(func, pc)
                    local m = okv and vmdef.traceerr[otr] or tostring(otr)
                    k = "abort " .. tostring(fi.loc) .. " " .. tostring(m) .. " " .. tostring(oex)
                end
                ab[k] = (ab[k] or 0) + 1
            end
            jit.attach(_G._abh, "trace")
        end
        while love.timer.getTime() - t0 < 60 do
            step()
            local now = love.timer.getTime()
            local ms = (now - last) * 1000
            last = now
            if on and #walk > 0 and not WorldRoad.isTraveling() then
                on = false
                if os.getenv("PROF") then prof.stop() end
                if _G._abh then jit.attach(_G._abh) end
                local n = #walk
                local function dump(tag, tb, div, top)
                    local l = {}
                    for k, v in pairs(tb) do l[#l + 1] = { k, v } end
                    table.sort(l, function(a, b) return a[2] > b[2] end)
                    for i = 1, math.min(top, #l) do print(("[%s] %8.2f  %s"):format(tag, l[i][2] / div, l[i][1])) end
                end
                dump("etapa", acc, n, 30)
                if WorldRoad._prof then dump("estrada", WorldRoad._prof, n, 60); WorldRoad._prof = nil end
                if total > 0 then dump("perfil%", counts, total / 100, 45); dump("vm%", vm, total / 100, 9) end
                dump("jit", ab, 1, 40)
            end
            if WorldRoad.isTraveling() then walk[#walk + 1] = ms
            elseif WorldRoad.isEntering() then door[#door + 1] = ms
            elseif #walk > 0 and #door > 0 then break end
        end
        if os.getenv("SERIE") then
            local l = {}
            for i = 1, #walk, 12 do
                local m = 0
                for j = i, math.min(#walk, i + 11) do m = m + walk[j] end
                l[#l + 1] = ("%.0f"):format(m / math.min(12, #walk - i + 1))
            end
            local nt, ju = 0, require("jit.util")
            for i = 1, 8000 do if ju.traceinfo(i) then nt = nt + 1 end end
            print("[serie] " .. table.concat(l, " ") .. " | traces " .. nt .. " kb " .. math.floor(collectgarbage("count")))
        end
        print(("[bench] ato %d caminhada %s cpu_ms=%.1f"):format(act, stats(walk), cpuMs()))
        print(("[bench] ato %d porta %s"):format(act, stats(door)))
        if true then goto prox end
        do local ok = wait(40, function() return state() == "playing" and CheatMode.combatReady(true) end)
        print(("[bench] ato %d sala_do_chefe=%s"):format(act, tostring(ok)))
        local fight = {}
        last = love.timer.getTime()
        wait(3, function()
            local now = love.timer.getTime()
            fight[#fight + 1] = (now - last) * 1000
            last = now
        end)
        print(("[bench] ato %d luta %s"):format(act, stats(fight)))
        end
        ::prox::
    end
    return true
end

return M
