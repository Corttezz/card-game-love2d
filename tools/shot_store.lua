local M = {}

M.DT = 1 / 60
M.WARMUP = 8

local W, H = 1920, 1080
local mx, my = 2, 2

local function api() return _G.__cheatApi end
local function state() return api().state() end
local function game() return api().game() end
local function run() return game().runManager.currentRun end

local ticks = 0
local function tick()
    love.update(M.DT)
    ticks = ticks + 1
    if ticks % 6 == 0 then
        love.graphics.setCanvas()
        love.graphics.origin()
        love.draw()
        love.graphics.setCanvas()
        love.graphics.present()
    end
end

local function step(n)
    for _ = 1, n or 1 do tick() end
end

local function waitFor(pred, maxN, what)
    for _ = 1, maxN do
        tick()
        if pred() then return end
    end
    error("tempo esgotado: " .. what .. " (estado " .. tostring(state()) .. ")")
end

local function waitCombat(what)
    local CheatMode = require("src.systems.CheatMode")
    local calm = 0
    waitFor(function()
        calm = CheatMode.combatReady(true) and calm + 1 or 0
        return calm >= 90
    end, 9000, what)
end

local function probe()
    local SE = require("engine.ShadowEngine")
    local realSet, realSil, realDraw = SE.setFrame, SE.silhouette, love.draw
    local n, t0 = 0, 0
    SE.setFrame = function(...)
        realSet(...)
        t0 = love.timer.getTime()
    end
    SE.silhouette = function(...)
        print(("[sombra] quadro=%d ms_desde_o_inicio=%.1f ativa=%s"):format(n,
            (love.timer.getTime() - t0) * 1000, tostring(SE.isActive())))
        return realSil(...)
    end
    love.draw = function(...)
        n = n + 1
        local a = love.timer.getTime()
        realDraw(...)
        if n < 4 or n % 50 == 0 then
            print(("[quadro] %d %.1f ms"):format(n, (love.timer.getTime() - a) * 1000))
        end
    end
end

local function tube()
    local CRT = require("src.ui.CRTShader")
    CRT.useVariant("atual")
    CRT.setLevel("normal")
    CRT.setPower(1)
    CRT.setDegrade(0)
    CRT.update = function() end
    return CRT
end

local function shoot(name)
    local CRT = tube()
    local cv = love.graphics.newCanvas(W, H)
    local CheatMode = require("src.systems.CheatMode")
    local realEnd = CRT.endScene
    local Cursor = require("src.ui.CursorManager")
    local realCursor = Cursor.draw
    CheatMode.active = false
    Cursor.draw = function() end
    CRT.endScene = function() return realEnd(cv) end
    for _ = 1, M.WARMUP do
        require("src.ui.AchievementToast").clear()
        require("src.ui.NavCursor").deactivate()
        love.graphics.setCanvas()
        love.graphics.origin()
        love.draw()
        love.graphics.setCanvas()
        love.graphics.present()
        love.update(M.DT)
    end
    CRT.endScene, Cursor.draw = realEnd, realCursor
    CheatMode.active = true
    local SE = require("engine.ShadowEngine")
    local d = cv:newImageData()
    love.filesystem.createDirectory("shot_store")
    d:encode("png", "shot_store/" .. name .. ".png")
    d:release()
    cv:release()
    print(("[shot_store] %s crt=%s estado=%s sombras=%s"):format(name, CRT.getLevel(), state(),
        tostring(SE.stats.queued)))
end

local function toFork(types, enemyId)
    local CheatMode = require("src.systems.CheatMode")
    local WorldRoad = require("src.ui.WorldRoad")
    local MapManager = require("src.systems.MapManager")
    CheatMode.rush = false
    CheatMode.goToAct(1, false)
    CheatMode.pending().forkPick = nil
    local function open()
        CheatMode.pending().forkPick = nil
        local f = WorldRoad._fork
        return state() == "mapSelection" and f and (f.animIn or 0) >= 1
    end
    waitFor(open, 1500, "bifurcacao")
    if types then
        local r, nodes = run(), {}
        for i, ty in ipairs(types) do nodes[i] = MapManager._makeNode(ty, r.floorInAct, r.actNumber) end
        for _, n in ipairs(nodes) do
            if n.type == "battle" then n.enemyId = enemyId end
        end
        require("src.systems.EnemyRoster").assignNodes(r, nodes)
        r.pendingNodes = nodes
        WorldRoad._fork, WorldRoad._landmark = nil, nil
        api().showMapSelection()
        waitFor(open, 1500, "bifurcacao montada")
    end
    step(30)
end

local SCENES = {}

SCENES["01_menu"] = function()
    api().returnToMenu()
    step(240)
    local b = api().screens().menu.buttons.play
    mx, my = b.x + b.width * 0.5, b.y + b.height * 0.5
    step(30)
end

SCENES["02_class_select"] = function()
    api().returnToMenu()
    step(120)
    api().screens().menu.onPlayCallback()
    waitFor(function() return state() == "classSelection" end, 60, "selecao de classe")
    local s = api().screens().classSelect
    step(30)
    s:focusClass("mage")
    step(90)
end

SCENES["03_road_battle"] = function()
    toFork({ "battle", "rest", "shop" }, "cursed_scarecrow")
    require("src.systems.CheatMode").pending().forkPick = 1
    waitCombat("batalha")
    local g = game()
    assert(g.enemy.spriteId == "cursed_scarecrow", tostring(g.enemy.spriteId))
    require("tools.store_deck").deal(g, 1)
    step(90)
    g.player.mana, g.player.maxMana = 10, 10
    g.enemy.maxHealth, g.enemy.health = 120, 120
    local picks = { g.hand[1], g.hand[2], g.hand[5] }
    for _, c in ipairs(picks) do g:selectCard(c) end
    g.messageSystem.messages = {}
    step(60)
end

SCENES["04_boss_room"] = function()
    local CheatMode = require("src.systems.CheatMode")
    CheatMode.goToAct(3, true)
    waitCombat("chefe")
    assert(run().currentNode.type == "boss", tostring(run().currentNode.type))
    local g = game()
    require("tools.store_deck").deal(g, 3)
    step(300)
    local mist = require("src.ui.BossCinematic")._debug().mist
    if mist then mist.target, mist.a = 0, 0 end
    require("src.systems.SmokeSystem").draw = function() end
    g.player.mana, g.player.maxMana = 10, 10
    g.enemy:forceIntent("hellfire", g.player)
    g.messageSystem.messages = {}
    step(60)
end

SCENES["05_shop"] = function()
    toFork({ "battle", "rest", "shop" })
    local g = game()
    require("tools.store_deck").deal(g, 1)
    g.economySystem.currentGold = 30
    local Rng = require("src.systems.Rng")
    Rng.setActive(Rng.new(4242))
    require("src.systems.CheatMode").pending().forkPick = 3
    waitFor(function() return state() == "cardReward" end, 3000, "loja")
    step(180)
end

SCENES["06_road_fork"] = function()
    toFork({ "battle", "rest", "shop" })
    require("tools.store_deck").deal(game(), 1)
    local f = require("src.ui.WorldRoad")._fork
    step(10)
    local b = f.markBoxes and f.markBoxes[3]
    if b then mx, my = (b.x1 + b.x2) * 0.5, (b.y1 + b.y2) * 0.5 end
    step(60)
end

SCENES["07_act_map"] = function()
    toFork()
    require("tools.store_deck").deal(game(), 1)
    _G.toggleActMap()
    step(60)
end

SCENES["08_collection"] = function()
    require("src.systems.UnlockSystem").setRevealAll(true)
    api().returnToMenu()
    step(120)
    api().screens().menu.onCollectionCallback()
    waitFor(function() return state() == "collection" end, 60, "colecao")
    local s = api().screens().collection
    waitFor(function() return s._buildDone end, 2000, "cartas da colecao")
    s:_applyFilter()
    step(60)
end

function M.run(name)
    if not SCENES[name or ""] then print("[FAIL] cena desconhecida: " .. tostring(name)) return false end
    if os.getenv("TOOL_LOCALE") then _G.TOOL_FORCE_LOCALE = os.getenv("TOOL_LOCALE") end
    require("tools.testkit").seedRng(777)
    local Flow = require("tools.estrada_fluxo")
    local ok, err = Flow.boot(W, H)
    if not ok then print("[FAIL] boot: " .. tostring(err)) return false end
    love.mouse.getPosition = function() return mx, my end
    love.mouse.getX = function() return mx end
    love.mouse.getY = function() return my end
    require("engine.WeatherEngine").disabled = true
    require("src.systems.Tutorial").enabled = function() return false end
    _G.gameSettings = _G.gameSettings or {}
    _G.gameSettings.previewDetails = false
    if os.getenv("SHOT_PROBE") == "1" then probe() end
    local okRun, errRun = xpcall(function()
        SCENES[name]()
        shoot(name)
    end, debug.traceback)
    if not okRun then print("[FAIL] " .. tostring(errRun)) end
    pcall(Flow.shutdown)
    return okRun
end

return M
