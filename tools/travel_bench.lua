local M = {}

local function api() return _G.__cheatApi end
local function state() return api() and api().state() end
local function game() return api() and api().game() end
local function run()
    local g = game()
    return g and g.runManager and g.runManager.currentRun
end

local function step()
    love.timer.step()
    local dt = math.min(love.timer.getDelta(), 1 / 15)
    if love.event then
        love.event.pump()
        for name in love.event.poll() do if name == "quit" then error("quit") end end
    end
    love.update(dt)
    love.graphics.origin()
    love.graphics.clear(0, 0, 0, 1)
    love.draw()
    love.graphics.present()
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

function M.run(mode)
    io.stdout:setvbuf("no")
    mode = mode or "bench"
    local CheatMode = require("src.systems.CheatMode")
    local WorldRoad = require("src.ui.WorldRoad")
    if os.getenv("TRAILER_SIZE") ~= "0" then
        love.window.setMode(1920, 1080, { borderless = true, resizable = false, vsync = tonumber(os.getenv("BENCH_VSYNC") or "0") })
        require("tools.headless_window")._hidden = false
        require("tools.headless_window").hide()
    end
    love.load({})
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
        while love.timer.getTime() - t0 < 60 do
            step()
            local now = love.timer.getTime()
            local ms = (now - last) * 1000
            last = now
            if WorldRoad.isTraveling() then walk[#walk + 1] = ms
            elseif WorldRoad.isEntering() then door[#door + 1] = ms
            elseif #walk > 0 and #door > 0 then break end
        end
        print(("[bench] ato %d caminhada %s"):format(act, stats(walk)))
        print(("[bench] ato %d porta %s"):format(act, stats(door)))
        local ok = wait(40, function() return state() == "playing" and CheatMode.combatReady(true) end)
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
    return true
end

return M
