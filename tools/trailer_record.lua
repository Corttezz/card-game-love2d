local M = {}

local FPS = tonumber(os.getenv("TRAILER_FPS") or "") or 30
local DT = 1 / FPS
local PIPE = os.getenv("TRAILER_PIPE") == "1"
local OUT = os.getenv("TRAILER_OUT") or "trailer"

local S = {
    t = 0, frame = 0, rec = false, shot = nil, shotFrame = 0,
    mx = 960, my = 540, audio = {}, log = {}, forceEnemy = nil,
}

local function api() return _G.__cheatApi end
local function state() return api() and api().state() end
local function game() return api() and api().game() end
local function run()
    local g = game()
    return g and g.runManager and g.runManager.currentRun
end

local function writeLine(path, line)
    love.filesystem.append(path, line .. "\n")
end

local function jsonStr(s)
    s = tostring(s)
    s = s:gsub("\\", "\\\\"):gsub('"', '\\"')
    return '"' .. s .. '"'
end

local function logAudio(kind, code, extra)
    if not S.shot then return end
    local am = _G.audioSystem
    local e = am and am.sources and am.sources[code]
    local parts = {
        '"shot":' .. jsonStr(S.shot), '"f":' .. S.shotFrame, '"rec":' .. tostring(S.rec),
        '"kind":' .. jsonStr(kind), '"code":' .. jsonStr(code),
        '"path":' .. jsonStr(e and e.path or ""),
        '"group":' .. jsonStr(e and e.group or ""),
        '"base":' .. tostring(e and e.baseVolume or 1),
    }
    for k, v in pairs(extra or {}) do
        parts[#parts + 1] = jsonStr(k) .. ":" .. (type(v) == "string" and jsonStr(v) or tostring(v))
    end
    writeLine(OUT .. "/audio.jsonl", "{" .. table.concat(parts, ",") .. "}")
end

local function hookAudio()
    local am = _G.audioSystem
    if not am or am._trailerHooked then return end
    am._trailerHooked = true
    local play, music, fade, stop = am.play, am.playMusic, am.fadeOutMusic, am.stopMusic
    am.play = function(self, code, opts)
        opts = opts or {}
        logAudio("sfx", code, {
            volume = opts.volume or -1, gain = opts.gain or 1,
            pitch = opts.pitch or -1, loop = opts.loop and 1 or 0,
        })
        return play(self, code, opts)
    end
    am.playMusic = function(self, code, opts)
        logAudio("music", code, { fade = (opts and opts.fadeDuration) or -1 })
        return music(self, code, opts)
    end
    am.fadeOutMusic = function(self, d)
        logAudio("music_fade", "", { dur = d or -1 })
        return fade(self, d)
    end
    am.stopMusic = function(self)
        logAudio("music_stop", "", {})
        return stop(self)
    end
    am:setMasterVolume(0)
end

local function installClock()
    love.timer.getTime = function() return S.t end
    love.timer.getDelta = function() return DT end
    love.timer.getFPS = function() return FPS end
    love.mouse.getPosition = function() return S.mx, S.my end
    love.mouse.getX = function() return S.mx end
    love.mouse.getY = function() return S.my end
    love.mouse.isDown = function(b) return S.down and b == 1 or false end
end

local function capture()
    if S.pipe then
        local pipe = S.pipe
        love.graphics.captureScreenshot(function(img) pipe:write(img:getString()) end)
        return
    end
    local name = (OUT .. "/%s/%05d.tga"):format(S.shot, S.shotFrame)
    love.graphics.captureScreenshot(function(img) img:encode("tga", name) end)
end

local function openPipe(name)
    local w, h = love.graphics.getPixelDimensions()
    local dir = love.filesystem.getSaveDirectory() .. "/" .. OUT
    local out = dir .. "/" .. name .. ".mkv"
    local cmd = ('ffmpeg -y -v error -f rawvideo -pix_fmt rgba -s %dx%d -r %d -i - '
        .. '-c:v libx264 -preset veryfast -crf 8 -pix_fmt yuv444p "%s"'):format(w, h, FPS, out)
    return io.popen(cmd, "wb")
end

local function applyMood()
    if not S.night then return end
    local WorldRoad = require("src.ui.WorldRoad")
    WorldRoad._timeOfDay, WorldRoad._timeOfDayTarget = S.night, S.night
    local WE = require("engine.WeatherEngine")
    WE.setProgressOverride(S.weather or 0.9)
end

local function step()
    applyMood()
    love.update(DT)
    S.t = S.t + DT
    S.frame = S.frame + 1
    love.graphics.origin()
    love.graphics.clear(0, 0, 0, 1)
    love.draw()
    if S.rec and S.shot then
        S.shotFrame = S.shotFrame + 1
        capture()
    end
    love.graphics.present()
end

local function wait(secs, pred)
    local n = math.max(1, math.floor(secs * FPS + 0.5))
    for _ = 1, n do
        step()
        if pred and pred() then return true end
    end
    return pred and pred() or false
end

local function shotBegin(name)
    S.shot = name
    S.shotFrame = 0
    if PIPE then
        S.pipe = openPipe(name)
    else
        love.filesystem.createDirectory(OUT .. "/" .. name)
    end
    S.rec = true
    writeLine(OUT .. "/shots.txt", name .. " start")
end

local function shotEnd()
    if S.shot then
        if S.pipe then
            love.graphics.present()
            S.pipe:close()
            S.pipe = nil
        end
        writeLine(OUT .. "/shots.txt", S.shot .. " frames=" .. S.shotFrame)
        print(("[ok] shot %s: %d quadros"):format(S.shot, S.shotFrame))
    end
    S.rec = false
    S.shot = nil
end

local function ease(a)
    return a < 0.5 and 4 * a * a * a or 1 - ((-2 * a + 2) ^ 3) / 2
end

local function moveTo(x, y, secs)
    local x0, y0 = S.mx, S.my
    local n = math.max(1, math.floor((secs or 0.5) * FPS))
    for i = 1, n do
        local a = ease(i / n)
        local nx, ny = x0 + (x - x0) * a, y0 + (y - y0) * a
        local dx, dy = nx - S.mx, ny - S.my
        S.mx, S.my = nx, ny
        if love.mousemoved then love.mousemoved(nx, ny, dx, dy, false) end
        step()
    end
end

local function click(holdSecs)
    S.down = true
    if love.mousepressed then love.mousepressed(S.mx, S.my, 1, false, 1) end
    wait(holdSecs or 0.08)
    S.down = false
    if love.mousereleased then love.mousereleased(S.mx, S.my, 1, false, 1) end
    step()
end

local function key(k)
    if love.keypressed then love.keypressed(k, k, false) end
    step()
    if love.keyreleased then love.keyreleased(k, k) end
end

local function cardCenter(card)
    local sc = card.targetScale or card.currentScale or card.baseScale or 1
    local w = card.image and card.image:getWidth() * sc or 120
    local h = card.image and card.image:getHeight() * sc or 180
    local x = card.layoutX or card.x or 0
    local y = card.layoutY or card.y or 0
    return x + w / 2, y + h * 0.45
end

local function toScreen(x, y)
    local ok, CRT = pcall(require, "src.ui.CRTShader")
    if not ok or not CRT.screenToContent then return x, y end
    local px, py = x, y
    for _ = 1, 30 do
        local cx, cy = CRT.screenToContent(px, py)
        local ex, ey = x - cx, y - cy
        px, py = px + ex, py + ey
        if math.abs(ex) + math.abs(ey) < 0.25 then break end
    end
    return px, py
end

local function moveToContent(x, y, secs)
    local k = require("src.ui.UiScale").k()
    local px, py = toScreen(x * k, y * k)
    moveTo(px, py, secs)
end

local function hand()
    local g = game()
    return g and g.hand or {}
end

local function selectCard(card, secs)
    local cx, cy = cardCenter(card)
    moveToContent(cx, cy, secs or 0.45)
    wait(0.25)
    if not card.isHovered then
        wait(0.2)
    end
    click()
    wait(0.15)
end

local function playable(card)
    local g = game()
    if not g then return false end
    if g.canPlayCard then
        local ok, res = pcall(g.canPlayCard, g, card)
        if ok then return res end
    end
    return (card.cost or 0) <= (g.player and g.player.mana or 0)
end

local function pickPlay(prefer)
    local g = game()
    local picked = {}
    local mana = g.player and g.player.mana or 0
    local list = {}
    for i, c in ipairs(hand()) do list[#list + 1] = { i = i, c = c } end
    table.sort(list, function(a, b)
        local pa = prefer and prefer(a.c) or 0
        local pb = prefer and prefer(b.c) or 0
        if pa ~= pb then return pa > pb end
        return a.i < b.i
    end)
    for _, it in ipairs(list) do
        local cost = it.c.cost or 0
        if cost <= mana and #picked < 4 then
            picked[#picked + 1] = it.c
            mana = mana - cost
        end
    end
    return picked
end

local function pressPlay()
    local pb = _G.__trailerPlayButton
    if pb then
        moveToContent(pb.x + pb.width / 2, pb.y + pb.height / 2, 0.45)
        wait(0.2)
        click()
    else
        local g = game()
        if g and g.playSelectedCards then g:playSelectedCards() end
        step()
    end
end

local function waitPlayerTurn(maxSecs)
    local CheatMode = require("src.systems.CheatMode")
    return wait(maxSecs or 20, function()
        local st = state()
        if st ~= "playing" then return true end
        return CheatMode.combatReady(true)
    end)
end

local function playTurn(prefer)
    local cards = pickPlay(prefer)
    if #cards == 0 then return false end
    for _, c in ipairs(cards) do
        if c.isSelected then
        else
            selectCard(c)
        end
    end
    wait(0.35)
    pressPlay()
    wait(0.5)
    waitPlayerTurn(25)
    return true
end

local function attackFirst(c)
    if c.type == "attack" then return 2 end
    if c.type == "effect" then return 1 end
    return 0
end

local function forceEnemy(id)
    S.forceEnemy = id
end

local function hookRoster()
    local ER = require("src.systems.EnemyRoster")
    if ER._trailerHooked then return end
    ER._trailerHooked = true
    local pick = ER.pick
    ER.pick = function(act, nodeType, recent)
        if S.forceEnemy then return S.forceEnemy end
        return pick(act, nodeType, recent)
    end
end

local function hideCheat()
    local ok, Panel = pcall(require, "components.CheatPanel")
    local CheatMode = require("src.systems.CheatMode")
    CheatMode.draw = function() end
    if ok and Panel then Panel.draw = function() end end
    if os.getenv("TRAILER_TOASTS") ~= "1" then
        local AT = require("src.ui.AchievementToast")
        AT.push = function() end
        local okS, Showcase = pcall(require, "components.UnlockShowcase")
        if okS and Showcase then Showcase.show = function() end end
    end
end

local function jumpBattle(nodeType, enemyId)
    local CheatMode = require("src.systems.CheatMode")
    forceEnemy(enemyId)
    CheatMode.jumpTo(nodeType)
    local ok = wait(40, function()
        local r = run()
        return state() == "playing" and r and r.currentNode and r.currentNode.type == nodeType
    end)
    return ok
end

local function giveDeck(ids)
    local r = run()
    if not r then return end
    local deck = {}
    for _, id in ipairs(ids) do deck[#deck + 1] = { id = id } end
    r.currentDeck = deck
end

local toMenu
local dropRun
local moveToReal
local moodOn, moodOff
local SHOTS = {}

local BUILDS = {
    mage = {
        deck = { "mage_fireball", "mage_meteor_strike", "mage_ball_lightning", "mage_lightning",
                 "mage_twin_bolts", "mage_blizzard", "mage_fireball", "mage_frost_nova",
                 "mage_zap", "mage_magic_barrier", "mage_flame_tongue", "mage_arcane_torrent" },
        jokers = { "mage_rune_of_power", "mage_sages_gem", "joker_boss_winter" },
    },
    warrior = {
        deck = { "warrior_immolate", "warrior_colossus_blow", "warrior_twin_strike",
                 "warrior_heavy_blade", "warrior_flame_barrier", "warrior_iron_wave",
                 "warrior_bash", "warrior_twin_strike", "warrior_ghostly_armor", "warrior_demon_form" },
        jokers = { "joker_boss_tyrant", "joker_combo_volley", "joker_001" },
    },
    rogue = {
        deck = { "rogue_storm_of_steel", "rogue_twin_fangs", "rogue_backstab", "rogue_poison_dart",
                 "rogue_shadow_dance", "rogue_executioner", "rogue_venom_fang", "rogue_blur",
                 "rogue_leech_blade", "rogue_dirty_blade" },
        jokers = { "joker_boss_lich", "joker_combo_pair", "joker_002" },
    },
}

local function applyBuild(class)
    local b = BUILDS[class]
    local g, r = game(), run()
    if not (b and g and r) then return end
    local deck = {}
    for _, id in ipairs(b.deck) do deck[#deck + 1] = { id = id } end
    r.currentDeck = deck
    r.jokers, r.jokerActive = {}, {}
    for _, id in ipairs(b.jokers) do pcall(g.addJokerToRun, g, id) end
    if g.player then
        g.player.baseMaxMana = 5
        g.player.maxMana = 5
        g.player.mana = 5
    end
end

local function newRun(class)
    local Config = require("src.core.Config")
    Config.Game.PLAYER_MAX_MANA = 5
    api().startGame(class, 0)
    wait(0.2)
    applyBuild(class)
    local CheatMode = require("src.systems.CheatMode")
    if not CheatMode.god then CheatMode.toggleGod() end
end

local function fight(turns, prefer)
    local CheatMode = require("src.systems.CheatMode")
    for _ = 1, turns or 2 do
        if state() ~= "playing" then return end
        local g = game()
        if not g or not g.enemy or g.enemy.health <= 0 then return end
        if not CheatMode.combatReady(true) then waitPlayerTurn(20) end
        if g.player then g.player.mana = math.max(g.player.mana or 0, 5) end
        if not playTurn(prefer or attackFirst) then break end
    end
end

local function killNow()
    local CheatMode = require("src.systems.CheatMode")
    CheatMode.kill()
    return wait(40, function() return state() == "roundEval" end)
end

local function closeBattle()
    local CheatMode = require("src.systems.CheatMode")
    if state() == "playing" and game() and game().enemy and game().enemy.health > 0 then
        waitPlayerTurn(20)
        CheatMode.winInstant()
    end
    wait(30, function() return state() ~= "playing" end)
    wait(0.5)
end

local function battleShot(name, act, nodeType, enemyId, turns, opts)
    opts = opts or {}
    local CheatMode = require("src.systems.CheatMode")
    if act and act ~= (run() and run().actNumber) then
        CheatMode.goToAct(act, false)
        wait(1)
    end
    forceEnemy(enemyId)
    CheatMode.jumpTo(nodeType)
    if opts.recordTravel then shotBegin(name) end
    wait(45, function()
        local r = run()
        return state() == "playing" and r and r.currentNode and r.currentNode.type == nodeType
            and CheatMode.combatReady(true)
    end)
    if not opts.recordTravel then shotBegin(name) end
    wait(opts.lead or 1.0)
    fight(turns or 2)
    if opts.kill then
        killNow()
        wait(opts.tail or 2.5)
    else
        wait(opts.tail or 1.0)
    end
    shotEnd()
    forceEnemy(nil)
    closeBattle()
end

local function bossShot(name, act, turns, opts)
    opts = opts or {}
    local CheatMode = require("src.systems.CheatMode")
    CheatMode.goToAct(act, true)
    shotBegin(name)
    wait(60, function()
        local r = run()
        return state() == "playing" and r and r.currentNode and r.currentNode.type == "boss"
            and CheatMode.combatReady(true)
    end)
    wait(0.8)
    fight(turns or 1)
    if opts.kill then
        CheatMode.kill()
        wait(40, function() return state() == "roundEval" end)
        wait(opts.tail or 2.0)
    else
        wait(opts.tail or 1.0)
    end
    shotEnd()
    closeBattle()
end

function SHOTS.intro()
    shotBegin("intro")
    wait(4.5)
    key("return")
    wait(14, function() return state() == "menu" end)
    wait(3.5)
    shotEnd()
end

function SHOTS.menu()
    if state() ~= "menu" then toMenu() end
    shotBegin("menu")
    S.mx, S.my = 1500, 800
    wait(2.5)
    local sc = api().screens().menu
    local b = sc and sc.buttons and sc.buttons[1]
    if b and b.x then
        moveToContent(b.x + (b.width or 100) / 2, b.y + (b.height or 30) / 2, 0.9)
    end
    wait(1.5)
    shotEnd()
end

function SHOTS.act1_mage()
    if state() ~= "menu" then toMenu() end
    newRun("mage")
    battleShot("act1_mage", 1, "battle", "cursed_scarecrow", 2, { kill = true, recordTravel = true, tail = 3 })
end

function SHOTS.reward()
    local CheatMode = require("src.systems.CheatMode")
    if not run() then toMenu() newRun("mage") end
    CheatMode.forceRareJoker()
    forceEnemy("harvest_reaper")
    CheatMode.jumpTo("elite")
    wait(45, function() return state() == "playing" and CheatMode.combatReady(true) end)
    killNow()
    shotBegin("reward")
    wait(1.5)
    local re = api().screens().roundEval
    wait(8, function() return re.cashOutReady end)
    wait(1.0)
    re:_onCashOutClick()
    wait(7)
    shotEnd()
    forceEnemy(nil)
end

function SHOTS.montage()
    if not run() then toMenu() newRun("mage") end
    battleShot("act2_griffin", 2, "mini_boss", "storm_griffin", 1, { tail = 1.5 })
    battleShot("act3_hellhound", 3, "battle", "hellhound", 1, { tail = 1.5 })
    battleShot("act4_wyrm", 4, "mini_boss", "ice_wyrm", 1, { tail = 1.5 })
    battleShot("act5_spore", 5, "mini_boss", "spore_mother", 1, { tail = 1.5 })
    battleShot("act6_dullahan", 6, "elite", "dullahan", 1, { tail = 1.5 })
end

function SHOTS.boss_carrion()
    if not run() then toMenu() newRun("mage") end
    bossShot("boss_carrion", 1, 2, { kill = true, tail = 4 })
end

function SHOTS.bosses()
    if not run() then toMenu() newRun("mage") end
    bossShot("boss_lich", 2, 1, {})
    bossShot("boss_tyrant", 3, 1, {})
    bossShot("boss_monarch", 4, 1, {})
    bossShot("boss_eclipse", 6, 1, { kill = true, tail = 4 })
end

function SHOTS.eclipse()
    if not run() then toMenu() newRun("mage") end
    bossShot("boss_eclipse", 6, 2, { kill = true, tail = 4 })
end

function SHOTS.shop()
    local CheatMode = require("src.systems.CheatMode")
    if not run() or run().campaignWon or state() == "victory" then
        dropRun()
        newRun("mage")
        wait(3)
    end
    CheatMode.addGold()
    CheatMode.addGold()
    CheatMode.jumpTo("shop")
    shotBegin("shop")
    wait(25, function()
        local sc = api().screens().reward
        return state() == "cardReward" and sc:isVisible() and sc.mode == "shop"
    end)
    wait(1.5)
    local sc = api().screens().reward
    local offers = sc.shopOffers or {}
    for i = 1, math.min(4, #offers) do
        local o = offers[i]
        local inst = o.instance or o.card or o.inst
        if inst and inst.x then
            local cx, cy = cardCenter(inst)
            moveToContent(cx, cy, 0.5)
            wait(0.9)
        end
    end
    wait(1)
    shotEnd()
end

moveToReal = function(x, y, secs)
    local px, py = toScreen(x, y)
    moveTo(px, py, secs)
end

local function rectCenter(r)
    if not r then return nil end
    local x, y = r.x or r[1], r.y or r[2]
    local w, h = r.w or r.width or r[3] or 0, r.h or r.height or r[4] or 0
    if not x then return nil end
    return x + w / 2, y + h / 2
end

dropRun = function()
    local g = game()
    local rm = g and g.runManager
    if rm then
        pcall(rm.deleteSave, rm)
        rm.currentRun = nil
    end
    pcall(api().returnToMenu)
    wait(2)
    if state() ~= "menu" then toMenu() end
end

function SHOTS.classsel()
    dropRun()
    local menu = api().screens().menu
    local b = menu and menu.buttons and menu.buttons.play
    shotBegin("classsel")
    S.mx, S.my = 1300, 700
    wait(0.6)
    if b then
        moveToContent(b.x + b.width / 2, b.y + b.height / 2, 0.7)
        wait(0.3)
        click()
    end
    wait(4, function() return state() == "classSelection" end)
    wait(1.0)
    local cs = api().screens().classSelect
    for _, id in ipairs({ "warrior", "rogue", "mage" }) do
        local p = cs and cs:_panelOf(id)
        local cx, cy = rectCenter(p and p.medallion)
        if cx then
            moveToContent(cx, cy, 0.6)
            wait(0.4)
            click()
            wait(1.4)
        end
    end
    wait(1.0)
    shotEnd()
end

function SHOTS.hand_hover()
    local CheatMode = require("src.systems.CheatMode")
    if not run() then toMenu() newRun("mage") end
    forceEnemy("moon_gargoyle")
    CheatMode.goToAct(2, false)
    wait(1)
    CheatMode.jumpTo("battle")
    wait(45, function() return state() == "playing" and CheatMode.combatReady(true) end)
    shotBegin("hand_hover")
    wait(0.6)
    for _, c in ipairs(hand()) do
        local cx, cy = cardCenter(c)
        moveToContent(cx, cy - 10, 0.55)
        wait(0.9)
    end
    wait(0.5)
    fight(2)
    wait(1.5)
    shotEnd()
    forceEnemy(nil)
    closeBattle()
end

function SHOTS.fork()
    local CheatMode = require("src.systems.CheatMode")
    if not run() then toMenu() newRun("mage") end
    if state() == "roundEval" or state() == "cardReward" then
        CheatMode.advanceFloor()
    else
        CheatMode.advanceFloor()
    end
    wait(10, function()
        local f = require("src.ui.WorldRoad")._fork
        return f and (f.animIn or 0) >= 1 and f.markBoxes and f.markBoxes[1] ~= nil
    end)
    shotBegin("fork")
    wait(0.8)
    local f = require("src.ui.WorldRoad")._fork
    local n = f and f.n or 0
    for i = 1, n do
        local bx = f.markBoxes[i]
        if bx then
            moveToReal((bx.x1 + bx.x2) / 2, (bx.y1 + bx.y2) / 2, 0.6)
            wait(0.8)
        end
    end
    local pickIdx = 1
    for i = 1, n do
        local node = run().pendingNodes and run().pendingNodes[i]
        if node and node.type == "battle" then pickIdx = i end
    end
    local bx = f and f.markBoxes[pickIdx]
    if bx then
        moveToReal((bx.x1 + bx.x2) / 2, (bx.y1 + bx.y2) / 2, 0.5)
        wait(0.3)
        click()
    end
    wait(9, function() return state() == "playing" and CheatMode.combatReady(true) end)
    wait(0.8)
    shotEnd()
    closeBattle()
end

function SHOTS.journal()
    local CheatMode = require("src.systems.CheatMode")
    if not run() then toMenu() newRun("mage") end
    if state() ~= "mapSelection" then CheatMode.advanceFloor() wait(3) end
    shotBegin("journal")
    wait(0.5)
    key("m")
    wait(4.5)
    key("m")
    wait(0.8)
    shotEnd()
end

function SHOTS.collection()
    dropRun()
    local menu = api().screens().menu
    local b = menu and menu.buttons and menu.buttons.collection
    shotBegin("collection")
    if b then
        moveToContent(b.x + b.width / 2, b.y + b.height / 2, 0.6)
        click()
    end
    wait(2.5)
    for i = 1, 6 do
        moveTo(500 + i * 160, 450 + (i % 2) * 220, 0.5)
        wait(0.5)
    end
    if love.wheelmoved then
        for _ = 1, 6 do love.wheelmoved(0, -1) wait(0.25) end
    end
    wait(1.5)
    shotEnd()
end

function SHOTS.export_cards()
    local DB = require("src.systems.CardDatabase")
    local CardFrame = require("src.ui.CardFrame")
    love.filesystem.createDirectory(OUT .. "/cards")
    local ids = os.getenv("TRAILER_CARDS") or table.concat({
        "joker_boss_eclipse", "joker_boss_carrion", "joker_boss_lich", "joker_boss_tyrant",
        "joker_boss_winter", "joker_boss_colossus", "mage_meteor_strike", "mage_fireball",
        "mage_ball_lightning", "mage_primordial_storm", "warrior_immolate", "warrior_demon_form",
        "rogue_storm_of_steel", "rogue_a_thousand_cuts", "joker_combo_volley", "joker_003",
    }, ",")
    for id in ids:gmatch("[^,]+") do
        local cd = DB:getCard(id)
        if cd then
            local inst = DB:createCardInstance(cd)
            local frames = 1
            for f = 1, 24 do
                S.t = S.t + 1 / 12
                if CardFrame.update then pcall(CardFrame.update, 1 / 12) end
                local img = CardFrame.displayImage(inst) or inst.image
                if img and img.newImageData then
                    local ok = pcall(function()
                        img:newImageData():encode("png", (OUT .. "/cards/%s_%02d.png"):format(id, f))
                    end)
                    if ok then frames = f end
                end
                step()
            end
            print(("[ok] carta %s: %d quadros"):format(id, frames))
        end
    end
end

function SHOTS.quality()
    local CheatMode = require("src.systems.CheatMode")
    if not run() then toMenu() newRun("mage") end
    CheatMode.goToAct(5, false)
    wait(1)
    forceEnemy("spore_mother")
    CheatMode.jumpTo("mini_boss")
    wait(45, function() return state() == "playing" and CheatMode.combatReady(true) end)
    shotBegin("quality")
    local h = hand()
    if h[3] then
        local cx, cy = cardCenter(h[3])
        moveToContent(cx, cy - 10, 0.6)
    end
    wait(2.2)
    shotEnd()
    forceEnemy(nil)
end

local function worldOnly(on)
    require("src.scenes.GameplayScene").WORLD_ONLY = on and true or false
    if on then S.mx, S.my = -200, -200 end
end

function SHOTS.intro2()
    shotBegin("intro2")
    wait(9)
    key("return")
    wait(6)
    if state() == "boot" then key("return") end
    wait(30, function() return state() == "menu" end)
    wait(3)
    shotEnd()
end

local JOURNEY = {
    { 1, "cursed_scarecrow" }, { 2, "moon_gargoyle" }, { 3, "hellhound" },
    { 4, "frost_wolf" }, { 5, "plague_toad" }, { 6, "dusk_shade" },
}

function SHOTS.journey()
    local CheatMode = require("src.systems.CheatMode")
    if not run() then toMenu() newRun("mage") end
    for _, j in ipairs(JOURNEY) do
        local act, eid = j[1], j[2]
        CheatMode.goToAct(act, false)
        wait(1.5)
        worldOnly(true)
        forceEnemy(eid)
        CheatMode.jumpTo("battle")
        shotBegin("journey_a" .. act)
        wait(40, function()
            return state() == "playing" and CheatMode.combatReady(true)
        end)
        wait(3.5)
        shotEnd()
        worldOnly(false)
        forceEnemy(nil)
        closeBattle()
    end
end

local BEASTS = {
    { 1, "elite", "harvest_reaper" }, { 2, "elite", "spectral_knight" },
    { 2, "mini_boss", "storm_griffin" }, { 3, "mini_boss", "abyss_watcher" },
    { 3, "elite", "obsidian_sentinel" }, { 4, "mini_boss", "ice_wyrm" },
    { 4, "elite", "glacier_knight" }, { 5, "mini_boss", "spore_mother" },
    { 5, "elite", "mire_hag" }, { 6, "elite", "dullahan" },
    { 6, "mini_boss", "fallen_angel" }, { 6, "elite", "blood_duke" },
}

function SHOTS.bestiary()
    local CheatMode = require("src.systems.CheatMode")
    if not run() then toMenu() newRun("mage") end
    for _, b in ipairs(BEASTS) do
        local act, nt, eid = b[1], b[2], b[3]
        if run().actNumber ~= act then CheatMode.goToAct(act, false) wait(1.5) end
        forceEnemy(eid)
        CheatMode.jumpTo(nt)
        wait(45, function() return state() == "playing" and CheatMode.combatReady(true) end)
        worldOnly(true)
        shotBegin("beast_" .. eid)
        wait(3.0)
        worldOnly(false)
        S.mx, S.my = 960, 900
        wait(0.6)
        fight(1)
        wait(1.0)
        shotEnd()
        forceEnemy(nil)
        closeBattle()
    end
end

function SHOTS.cards()
    local CheatMode = require("src.systems.CheatMode")
    if not run() then toMenu() newRun("mage") end
    CheatMode.goToAct(5, false)
    wait(1.5)
    forceEnemy("croc_warrior")
    CheatMode.jumpTo("elite")
    wait(45, function() return state() == "playing" and CheatMode.combatReady(true) end)
    shotBegin("cards_close")
    wait(0.5)
    for _, c in ipairs(hand()) do
        local cx, cy = cardCenter(c)
        moveToContent(cx, cy - 10, 0.7)
        wait(1.2)
    end
    fight(3)
    wait(1.5)
    shotEnd()
    forceEnemy(nil)
    closeBattle()
end

function SHOTS.pack()
    local CheatMode = require("src.systems.CheatMode")
    if not run() then toMenu() newRun("mage") end
    CheatMode.jumpTo("shop")
    wait(25, function()
        local sc = api().screens().reward
        return state() == "cardReward" and sc:isVisible() and sc.mode == "shop"
    end)
    wait(1.0)
    local BPS = require("src.systems.BoosterPackSystem")
    local r = run()
    for _, kind in ipairs({ "Arcana", "Buffoon" }) do
        local pack = BPS.expandPackRecord({ id = "trailer_" .. kind, kind = kind, size = 4, choose = 1 },
            r.classId, { runManager = game().runManager, actNumber = r.actNumber or 1 })
        shotBegin("pack_" .. kind:lower())
        S.mx, S.my = 1920 * 0.8, 1080 * 0.85
        _G.openBoosterPack(pack, function() end)
        wait(5.5)
        local po = api().screens().packOpen
        local fp = po and po._finalCardPositions
        local pos = fp and (fp[2] or fp[1])
        if pos then
            local z = po:_computeZones()
            moveToContent(pos.x + z.cardW / 2, pos.y + z.cardH / 2, 0.6)
            wait(0.9)
            click()
        end
        wait(3.5)
        shotEnd()
        wait(1.5)
    end
end

local BOSSES = { { 1, "boss_carrion2" }, { 2, "boss_lich2" }, { 3, "boss_tyrant2" },
                 { 4, "boss_monarch2" }, { 5, "boss_colossus2" } }

function SHOTS.bosses2()
    if not run() then toMenu() newRun("mage") end
    for _, b in ipairs(BOSSES) do
        bossShot(b[2], b[1], 3, {})
    end
end

function SHOTS.finale()
    local CheatMode = require("src.systems.CheatMode")
    if not run() then toMenu() newRun("mage") end
    CheatMode.goToAct(6, true)
    shotBegin("finale")
    wait(60, function()
        local rr = run()
        return state() == "playing" and rr and rr.currentNode and rr.currentNode.type == "boss"
            and CheatMode.combatReady(true)
    end)
    wait(1.0)
    local g = game()
    g.enemy.health = math.min(g.enemy.health, 60)
    g.enemy.armor = 0
    g.player.mana = 5
    local picks = pickPlay(attackFirst)
    for _, c in ipairs(picks) do selectCard(c, 0.5) end
    wait(2.5)
    pressPlay()
    wait(40, function() return state() == "roundEval" or state() == "victory" end)
    wait(1.0)
    shotEnd()
end

local WALK = {}
for a in (os.getenv("TRAILER_WALK") or "1,2,3,4,5,6"):gmatch("%d") do WALK[#WALK + 1] = tonumber(a) end

function SHOTS.walk()
    local CheatMode = require("src.systems.CheatMode")
    local ER = require("src.ui.EnemyRenderer")
    if not run() then toMenu() newRun("mage") end
    for _, act in ipairs(WALK) do
        CheatMode.goToAct(act, false)
        wait(2.0)
        local WorldRoad = require("src.ui.WorldRoad")
        local realDraw, realBill = ER.draw, ER.getEncounterBillboard
        ER.draw = function() return nil end
        ER.getEncounterBillboard = function() return nil end
        CheatMode.jumpTo("battle")
        wait(15, function() return WorldRoad.isTraveling() end)
        worldOnly(true)
        wait(0.05)
        shotBegin("walk_a" .. act)
        wait(20, function() return not WorldRoad.isTraveling() end)
        wait(1.5)
        shotEnd()
        worldOnly(false)
        ER.draw, ER.getEncounterBillboard = realDraw, realBill
        closeBattle()
    end
end

function SHOTS.inspect()
    dropRun()
    require("src.systems.UnlockSystem").setRevealAll(true)
    local menu = api().screens().menu
    local b = menu and menu.buttons and menu.buttons.collection
    if b then
        moveToContent(b.x + b.width / 2, b.y + b.height / 2, 0.3)
        click()
    end
    wait(4)
    local sc = api().screens().collection
    for _ = 1, 400 do
        if sc._buildDone then break end
        sc:_buildInstances(1)
    end
    sc:_applyFilter()
    local want = {}
    for id in (os.getenv("TRAILER_INSPECT") or "mage_meteor_strike,rogue_storm_of_steel,joker_003"):gmatch("[^,]+") do
        want[#want + 1] = id
    end
    for k, id in ipairs(want) do
        local target
        for _, inst in ipairs(sc.filtered or {}) do
            if inst.id == id then target = inst end
        end
        if not target then
            for _, f in ipairs({ "all", "jokers", "mage", "warrior", "rogue" }) do
                sc.filter = f
                sc:_applyFilter()
                for _, inst in ipairs(sc.filtered or {}) do
                    if inst.id == id then target = inst end
                end
                if target then break end
            end
        end
        if target then
            sc.inspectedCard = target
            sc.inspectAnim = 0
            local kx = love.graphics.getWidth() / 1920
            S.mx, S.my = 700 * kx, 540 * kx
            wait(0.6)
            if k == 1 then shotBegin("inspect") end
            local cx, cy = 640, 540
            local pts = { { cx - 160, cy - 200 }, { cx + 170, cy - 140 }, { cx + 150, cy + 200 },
                          { cx - 170, cy + 160 }, { cx, cy } }
            for _, pt in ipairs(pts) do moveTo(pt[1] * kx, pt[2] * kx, 0.55) end
            wait(0.5)
        end
    end
    shotEnd()
    sc.inspectedCard = nil
end

function SHOTS.boss_carrion3()
    if not run() then toMenu() newRun("mage") end
    bossShot("boss_carrion3", 1, 2, { kill = true, tail = 5 })
end

function SHOTS.poweron()
    moodOn()
    local CheatMode = require("src.systems.CheatMode")
    local ER = require("src.ui.EnemyRenderer")
    local CRT = require("src.ui.CRTShader")
    local WorldRoad = require("src.ui.WorldRoad")
    if not run() then toMenu() newRun("mage") end
    CheatMode.goToAct(1, false)
    wait(2.0)
    local realDraw, realBill = ER.draw, ER.getEncounterBillboard
    ER.draw = function() return nil end
    ER.getEncounterBillboard = function() return nil end
    CheatMode.jumpTo("battle")
    wait(15, function() return WorldRoad.isTraveling() end)
    worldOnly(true)
    CRT.setPower(0, 1)
    wait(0.3)
    shotBegin("poweron")
    wait(1.0)
    CRT.powerOn(1.8)
    require("src.systems.Sfx").play("bootTvPowerOn")
    wait(20, function() return not WorldRoad.isTraveling() end)
    wait(1.0)
    shotEnd()
    worldOnly(false)
    ER.draw, ER.getEncounterBillboard = realDraw, realBill
    closeBattle()
end

moodOn = function()
    S.night = tonumber(os.getenv("TRAILER_NIGHT") or "1") or 1
    S.weather = tonumber(os.getenv("TRAILER_WEATHER") or "0.92") or 0.92
    require("src.ui.WorldRoad").hideForkLabels = true
    require("src.ui.BossCinematic").hideSkipHint = true
end

moodOff = function()
    S.night = nil
    require("src.ui.BossCinematic").hideSkipHint = nil
    require("engine.WeatherEngine").setProgressOverride(nil)
end

local NIGHT_ACTS = {}
for a in (os.getenv("TRAILER_ACTS") or "1,2,3,4,5,6"):gmatch("%d") do NIGHT_ACTS[#NIGHT_ACTS + 1] = tonumber(a) end

function SHOTS.night()
    local CheatMode = require("src.systems.CheatMode")
    local ER = require("src.ui.EnemyRenderer")
    local WorldRoad = require("src.ui.WorldRoad")
    if not run() then toMenu() newRun("mage") end
    moodOn()
    for _, act in ipairs(NIGHT_ACTS) do
        CheatMode.goToAct(act, false)
        wait(1.0)
        wait(15, function() return WorldRoad.isPrewarmed(WorldRoad._biomeIndex) end)
        wait(0.5)
        CheatMode.advanceFloor()
        wait(10, function()
            local f = WorldRoad._fork
            return f and (f.animIn or 0) >= 1 and f.markBoxes and f.markBoxes[1] ~= nil
        end)
        wait(0.3)
        S.mx, S.my = -300, -300
        shotBegin("fork_a" .. act)
        wait(1.4)
        local f = WorldRoad._fork
        for i = 1, (f and f.n or 0) do
            local bx = f.markBoxes[i]
            if bx then
                moveToReal((bx.x1 + bx.x2) / 2, (bx.y1 + bx.y2) / 2, 0.7)
                wait(1.0)
            end
        end
        moveTo(-300, S.my, 0.6)
        wait(0.6)
        shotEnd()
        local realDraw, realBill = ER.draw, ER.getEncounterBillboard
        ER.draw = function() return nil end
        ER.getEncounterBillboard = function() return nil end
        CheatMode.jumpTo("battle")
        wait(15, function() return WorldRoad.isTraveling() end)
        worldOnly(true)
        wait(0.05)
        shotBegin("night_a" .. act)
        wait(20, function() return not WorldRoad.isTraveling() end)
        wait(1.5)
        shotEnd()
        worldOnly(false)
        ER.draw, ER.getEncounterBillboard = realDraw, realBill
        closeBattle()
    end
    moodOff()
end

local function boostGold(n)
    local g = game()
    if g and g.economy and g.economy.addGold then pcall(g.economy.addGold, g.economy, n)
    elseif g and g.player then g.player.gold = (g.player.gold or 0) + n end
    local CheatMode = require("src.systems.CheatMode")
    for _ = 1, 3 do CheatMode.addGold() end
end

function SHOTS.shop_arrive()
    local CheatMode = require("src.systems.CheatMode")
    local WorldRoad = require("src.ui.WorldRoad")
    if not run() then toMenu() newRun("mage") end
    moodOn()
    CheatMode.goToAct(1, false)
    wait(1.0)
    boostGold(400)
    CheatMode.jumpTo("shop")
    shotBegin("shop_arrive")
    wait(15, function() return WorldRoad.isTraveling() end)
    worldOnly(true)
    wait(25, function()
        local sc = api().screens().reward
        return state() == "cardReward" and sc:isVisible() and sc.mode == "shop"
    end)
    worldOnly(false)
    wait(2.0)
    local sc = api().screens().reward
    local offers = sc.shopOffers or {}
    for i = 1, math.min(3, #offers) do
        local inst = offers[i].instance or offers[i].card or offers[i].inst
        if inst and inst.x then
            local cx, cy = cardCenter(inst)
            moveToContent(cx, cy, 0.45)
            wait(0.7)
        end
    end
    local pack
    for i, o in ipairs(offers) do
        if o.type == "booster_pack" then pack = { o = o, i = i } end
    end
    if pack then
        sc:purchaseOffer(pack.o, pack.i)
        wait(5.5)
        local po = api().screens().packOpen
        local fp = po and po._finalCardPositions
        local pos = fp and (fp[2] or fp[1])
        if pos then
            local z = po:_computeZones()
            moveToContent(pos.x + z.cardW / 2, pos.y + z.cardH / 2, 0.5)
            wait(0.7)
            click()
        end
        wait(3.0)
    end
    shotEnd()
    moodOff()
end

function SHOTS.cards_fast()
    local CheatMode = require("src.systems.CheatMode")
    if not run() then toMenu() newRun("mage") end
    moodOn()
    CheatMode.goToAct(2, false)
    wait(1.5)
    forceEnemy("spectral_knight")
    CheatMode.jumpTo("elite")
    wait(45, function() return state() == "playing" and CheatMode.combatReady(true) end)
    shotBegin("cards_fast")
    wait(0.4)
    for _ = 1, 3 do
        if state() ~= "playing" then break end
        local g = game()
        if not g or not g.enemy or g.enemy.health <= 0 then break end
        if not CheatMode.combatReady(true) then waitPlayerTurn(20) end
        g.player.mana = 5
        local cards = pickPlay(attackFirst)
        for _, c in ipairs(cards) do selectCard(c, 0.22) end
        wait(0.15)
        pressPlay()
        wait(0.4)
        waitPlayerTurn(25)
    end
    wait(0.5)
    shotEnd()
    forceEnemy(nil)
    closeBattle()
    moodOff()
end

local function fastTurns(turns, speed, selectSecs)
    local CheatMode = require("src.systems.CheatMode")
    local CB = require("src.systems.CombatBeats")
    local old = CB.speed
    CB.speed = speed or 1
    for _ = 1, turns do
        if state() ~= "playing" then break end
        local g = game()
        if not g or not g.enemy or g.enemy.health <= 0 then break end
        if not CheatMode.combatReady(true) then waitPlayerTurn(20) end
        g.player.mana = 5
        local cards = pickPlay(attackFirst)
        for _, c in ipairs(cards) do selectCard(c, selectSecs or 0.22) end
        wait(0.15)
        pressPlay()
        wait(0.4)
        waitPlayerTurn(25)
    end
    CB.speed = old
end

function SHOTS.deck()
    local CheatMode = require("src.systems.CheatMode")
    if not run() then toMenu() newRun("mage") end
    moodOn()
    CheatMode.goToAct(2, false)
    wait(1.5)
    forceEnemy(os.getenv("TRAILER_DECK_ENEMY") or "spectral_knight")
    CheatMode.jumpTo("elite")
    wait(45, function() return state() == "playing" and CheatMode.combatReady(true) end)
    shotBegin("deck")
    wait(0.4)
    fastTurns(3, tonumber(os.getenv("TRAILER_DECK_SPEED") or "0.72"), 0.2)
    wait(0.8)
    shotEnd()
    forceEnemy(nil)
    closeBattle()
    moodOff()
end

function SHOTS.boss5()
    local CheatMode = require("src.systems.CheatMode")
    if not run() then toMenu() newRun("mage") end
    moodOn()
    CheatMode.goToAct(1, true)
    shotBegin("boss5")
    wait(60, function()
        local r = run()
        return state() == "playing" and r and r.currentNode and r.currentNode.type == "boss"
            and CheatMode.combatReady(true)
    end)
    wait(0.6)
    fastTurns(tonumber(os.getenv("TRAILER_BOSS_TURNS") or "2"), tonumber(os.getenv("TRAILER_BOSS_SPEED") or "0.54"), 0.22)
    wait(2.5)
    shotEnd()
    closeBattle()
    moodOff()
end

function SHOTS.boss_carrion4()
    local CheatMode = require("src.systems.CheatMode")
    local CRT = require("src.ui.CRTShader")
    if not run() then toMenu() newRun("mage") end
    moodOn()
    CheatMode.goToAct(1, true)
    shotBegin("boss_carrion4")
    wait(60, function()
        local r = run()
        return state() == "playing" and r and r.currentNode and r.currentNode.type == "boss"
            and CheatMode.combatReady(true)
    end)
    wait(0.6)
    for _ = 1, 2 do
        local g = game()
        if not g or g.enemy.health <= 0 then break end
        if not CheatMode.combatReady(true) then waitPlayerTurn(20) end
        g.player.mana = 5
        local cards = pickPlay(attackFirst)
        for _, c in ipairs(cards) do selectCard(c, 0.25) end
        wait(0.15)
        pressPlay()
        wait(0.4)
        waitPlayerTurn(25)
    end
    CheatMode.kill()
    wait(12, function()
        local BC = require("src.ui.BossCinematic")
        return BC.phase and BC.phase() == "death"
    end)
    wait(4.5)
    CRT.powerOff(0.7)
    require("src.systems.Sfx").play("bootTvPowerOn", { pitch = 0.8 })
    wait(1.6)
    shotEnd()
    CRT.setPower(1, 1)
    moodOff()
end

function SHOTS.collection2()
    dropRun()
    require("src.systems.UnlockSystem").setRevealAll(true)
    local menu = api().screens().menu
    local b = menu and menu.buttons and menu.buttons.collection
    if b then
        moveToContent(b.x + b.width / 2, b.y + b.height / 2, 0.3)
        click()
    end
    wait(3)
    local sc = api().screens().collection
    for _ = 1, 400 do
        if sc._buildDone then break end
        sc:_buildInstances(1)
    end
    sc:_applyFilter()
    wait(1.0)
    local kx = love.graphics.getWidth() / 1920
    S.mx, S.my = 500 * kx, 420 * kx
    shotBegin("collection2")
    for i = 1, 8 do
        moveTo((420 + (i % 4) * 300) * kx, (380 + math.floor(i / 4) * 230) * kx, 0.35)
        wait(0.25)
    end
    for _ = 1, 10 do
        if love.wheelmoved then love.wheelmoved(0, -1) end
        wait(0.18)
    end
    wait(0.8)
    shotEnd()
    local want = {}
    for id in (os.getenv("TRAILER_INSPECT") or "warrior_bloodletting,attack_002,rogue_blur,warrior_helm_of_valor,effect_healing_potion"):gmatch("[^,]+") do
        want[#want + 1] = id
    end
    for k, id in ipairs(want) do
        local target
        for _, f in ipairs({ sc.filter or "all", "all", "warrior", "mage", "rogue", "jokers" }) do
            sc.filter = f
            sc:_applyFilter()
            for _, inst in ipairs(sc.filtered or {}) do
                if inst.id == id then target = inst end
            end
            if target then break end
        end
        if target then
            sc.inspectedCard = target
            sc.inspectAnim = 0
            S.mx, S.my = 700 * kx, 540 * kx
            wait(0.5)
            shotBegin("card_" .. k)
            local cx, cy = 640, 540
            local pts = { { cx - 150, cy - 190 }, { cx + 160, cy - 130 }, { cx + 140, cy + 190 }, { cx, cy } }
            for _, pt in ipairs(pts) do moveTo(pt[1] * kx, pt[2] * kx, 0.5) end
            wait(0.4)
            shotEnd()
        end
    end
    sc.inspectedCard = nil
end

function SHOTS.victory()
    local CheatMode = require("src.systems.CheatMode")
    if not run() then toMenu() newRun("mage") end
    CheatMode.winCampaign()
    wait(120, function() return state() == "victory" end)
    shotBegin("victory")
    wait(6)
    shotEnd()
end

function SHOTS.spike()
    local CheatMode = require("src.systems.CheatMode")
    toMenu()
    api().startGame("warrior", 0)
    shotBegin("spike_arrival")
    wait(30, function() return CheatMode.combatReady(true) end)
    wait(0.5)
    playTurn(attackFirst)
    wait(1)
    shotEnd()
end

local function boot()
    local HW = require("tools.headless_window")
    local w, h = 1920, 1080
    local sz = os.getenv("TRAILER_SIZE")
    if sz then
        local a, b = sz:match("^(%d+)x(%d+)$")
        if a then w, h = tonumber(a), tonumber(b) end
    end
    love.window.setMode(w, h, {
        borderless = true, resizable = false, vsync = false,
        x = HW.active() and -32000 or nil, y = HW.active() and -32000 or nil,
    })
    HW._hidden = false
    HW.hide()
    installClock()
    if os.getenv("TRAILER_NOBEZEL") == "1" then
        local newShader = love.graphics.newShader
        love.graphics.newShader = function(a, ...)
            if a == "shaders/crt.glsl" then
                local src = love.filesystem.read(a)
                src = src:gsub("const float BEZEL_PX = 20%.0;", "const float BEZEL_PX = 0.0;")
                src = src:gsub("if %(dTube > 0%.0%) {", "if (dTube > 1e9) {")
                return newShader(src, ...)
            end
            return newShader(a, ...)
        end
    end
    if os.getenv("TRAILER_INTRO") == "1" then
        local BS = require("src.scenes.BootScene")
        local bsInit = BS.init
        BS.init = function(cb)
            cb = cb or {}
            if cb.intro == nil then cb.intro = true end
            return bsInit(cb)
        end
    end
    local GS = require("src.scenes.GameplayScene")
    local gsInit = GS.init
    GS.init = function(deps)
        _G.__trailerPlayButton = deps and deps.playButton
        _G.__trailerEndButton = deps and deps.endTurnButton
        return gsInit(deps)
    end
    local ok, err = pcall(love.load, {})
    if not ok then error("boot: " .. tostring(err)) end
    hookAudio()
    hookRoster()
    pcall(function() require("src.i18n.I18n").setLocale(os.getenv("TRAILER_LOCALE") or "en") end)
    if os.getenv("TRAILER_NOTOPBAR") == "1" and _G.topBar then
        _G.topBar.height = 0
        _G.topBar.draw = function() end
    end
    if os.getenv("TRAILER_CRT") == "0" then
        local CRT = require("src.ui.CRTShader")
        CRT.setEnabled(false)
        local setE = CRT.setEnabled
        CRT.setEnabled = function() return setE(false) end
    end
    local cardPx = tonumber(os.getenv("TRAILER_CARD_PX") or "")
    if cardPx then
        local Config = require("src.core.Config")
        local k = require("src.ui.UiScale").k()
        local GS = require("src.scenes.GameplayScene")
        Config.Cards.BASE_SCALE = cardPx / (1 + math.max(0, k - 1) * GS.HAND_GROWTH)
        Config.Cards.HOVER_SCALE_MULT = 1
        local Card = require("src.cards.base.Card")
        local tilt = Card.hoverTilt
        Card.hoverTilt = function(...)
            local t = tilt(...)
            t.tiltX, t.tiltY, t.uvX, t.uvY, t.rot, t.offsetX, t.offsetY = 0, 0, 0, 0, 0, 0, 0
            return t
        end
    end
    if os.getenv("TRAILER_TOOLTIP") == "0" then
        require("src.ui.CardInfoDisplay").draw = function() end
    end
    local CheatMode = require("src.systems.CheatMode")
    CheatMode.activate({ isolate = false })
    hideCheat()
end

toMenu = function()
    wait(2, function() return state() ~= "boot" end)
    key("return")
    wait(8, function() return state() == "menu" end)
end

local function logMark(code, extra)
    logAudio("mark", code, extra)
end

local function tierOf(id)
    local R = require("src.data.enemies").ROSTER
    for act = 1, 6 do
        for _, nt in ipairs({ "battle", "elite", "mini_boss" }) do
            for _, eid in ipairs(R[act][nt] or {}) do
                if eid == id then return act, nt end
            end
        end
    end
end

local function freshRun(class)
    if run() then dropRun() end
    if state() ~= "menu" then toMenu() end
    newRun(class)
end

local function settleAct(act)
    local CheatMode = require("src.systems.CheatMode")
    local WorldRoad = require("src.ui.WorldRoad")
    if run().actNumber ~= act then
        CheatMode.goToAct(act, false)
        wait(1.0)
    end
    wait(15, function() return WorldRoad.isPrewarmed(WorldRoad._biomeIndex) end)
    wait(0.5)
end

function SHOTS.entrances()
    local CheatMode = require("src.systems.CheatMode")
    local WorldRoad = require("src.ui.WorldRoad")
    local ER = require("src.ui.EnemyRenderer")
    freshRun(os.getenv("TRAILER_CLASS") or "warrior")
    moodOn()
    local ids = os.getenv("TRAILER_ENTRANCES")
        or "cursed_scarecrow,harvest_reaper,rune_golem,storm_griffin,hellhound,obsidian_sentinel,ice_wyrm,frost_troll,mire_hag,spore_mother,blood_duke,fallen_angel"
    for id in ids:gmatch("[^,]+") do
        local act, nt = tierOf(id)
        if act then
            settleAct(act)
            forceEnemy(id)
            CheatMode.jumpTo(nt)
            wait(15, function() return WorldRoad.isTraveling() end)
            worldOnly(true)
            wait(0.05)
            shotBegin("entr_" .. id)
            logMark("travel", { act = act, node = nt })
            wait(30, function() return not WorldRoad.isTraveling() end)
            logMark("handoff")
            wait(10, function() return not ER.isArriving() end)
            logMark("arrived")
            wait(1.5)
            shotEnd()
            worldOnly(false)
            forceEnemy(nil)
            closeBattle()
        end
    end
    moodOff()
end

function SHOTS.deck8()
    local CheatMode = require("src.systems.CheatMode")
    local WorldRoad = require("src.ui.WorldRoad")
    freshRun(os.getenv("TRAILER_DECK_CLASS") or "rogue")
    moodOn()
    local id = os.getenv("TRAILER_DECK_ENEMY") or "pit_brute"
    local act, nt = tierOf(id)
    settleAct(act or 3)
    forceEnemy(id)
    CheatMode.jumpTo(nt or "elite")
    wait(15, function() return WorldRoad.isTraveling() end)
    wait(0.05)
    shotBegin("deck8")
    logMark("travel")
    wait(30, function() return not WorldRoad.isTraveling() end)
    logMark("handoff")
    wait(45, function() return state() == "playing" and CheatMode.combatReady(true) end)
    logMark("ready")
    wait(0.4)
    fastTurns(tonumber(os.getenv("TRAILER_DECK_TURNS") or "2"), tonumber(os.getenv("TRAILER_DECK_SPEED") or "0.72"), 0.2)
    wait(1.5)
    shotEnd()
    forceEnemy(nil)
    closeBattle()
    moodOff()
end

function SHOTS.boss8()
    local CheatMode = require("src.systems.CheatMode")
    freshRun(os.getenv("TRAILER_BOSS_CLASS") or "warrior")
    moodOn()
    CheatMode.goToAct(tonumber(os.getenv("TRAILER_BOSS_ACT") or "1"), true)
    shotBegin("boss8")
    wait(60, function()
        local r = run()
        return state() == "playing" and r and r.currentNode and r.currentNode.type == "boss"
            and CheatMode.combatReady(true)
    end)
    logMark("ready")
    wait(0.6)
    fastTurns(tonumber(os.getenv("TRAILER_BOSS_TURNS") or "2"), tonumber(os.getenv("TRAILER_BOSS_SPEED") or "0.54"), 0.22)
    wait(2.5)
    shotEnd()
    closeBattle()
    moodOff()
end

local function pressEnd()
    local eb = _G.__trailerEndButton
    if eb then
        moveToContent(eb.x + eb.width / 2, eb.y + eb.height / 2, 0.45)
        wait(0.2)
        click()
    else
        local g = game()
        if g and g.endTurn then g:endTurn() end
        step()
    end
end

local function waitBossReady(secs)
    local CheatMode = require("src.systems.CheatMode")
    return wait(secs or 60, function()
        local r = run()
        return state() == "playing" and r and r.currentNode and r.currentNode.type == "boss"
            and CheatMode.combatReady(true)
    end)
end

local function stageLethal(playerHp)
    local CheatMode = require("src.systems.CheatMode")
    local g = game()
    local DP = require("src.systems.DamagePreview")
    wait(20, function() return CheatMode.combatReady(true) and #hand() >= 4 end)
    wait(1.0)
    g = game()
    g.player.mana = 5
    local cards = pickPlay(attackFirst)
    logMark("lethal_pick", { n = #cards, hand = #hand() })
    local sim = DP.simulate(g, cards)
    local dmg = math.floor(sim.damage or 0)
    if dmg > 4 then g.enemy.health = math.max(1, dmg - 3) end
    if playerHp then g.player.health = playerHp end
    wait(1.2)
    for _, c in ipairs(cards) do selectCard(c, 0.4) end
    wait(1.4)
    logMark("lethal_ready", { dmg = dmg })
    pressPlay()
end

function SHOTS.zero_hand()
    local CheatMode = require("src.systems.CheatMode")
    local WorldRoad = require("src.ui.WorldRoad")
    freshRun(os.getenv("TRAILER_DECK_CLASS") or "rogue")
    moodOn()
    local id = os.getenv("TRAILER_DECK_ENEMY") or "cursed_scarecrow"
    local act, nt = tierOf(id)
    settleAct(act or 1)
    forceEnemy(id)
    CheatMode.forceRareJoker()
    CheatMode.jumpTo(nt or "battle")
    wait(15, function() return WorldRoad.isTraveling() end)
    wait(0.05)
    shotBegin("zero_hand")
    logMark("travel")
    wait(30, function() return not WorldRoad.isTraveling() end)
    wait(45, function() return state() == "playing" and CheatMode.combatReady(true) end)
    logMark("ready")
    wait(0.6)
    fastTurns(tonumber(os.getenv("TRAILER_DECK_TURNS") or "2"), tonumber(os.getenv("TRAILER_DECK_SPEED") or "0.8"), 0.3)
    if state() == "playing" and game().enemy and game().enemy.health > 0 then
        logMark("kill")
        CheatMode.kill()
    end
    wait(40, function() return state() == "roundEval" end)
    logMark("cashout")
    local re = api().screens().roundEval
    wait(8, function() return re.cashOutReady end)
    wait(1.0)
    re:_onCashOutClick()
    logMark("reward")
    wait(8)
    shotEnd()
    forceEnemy(nil)
    moodOff()
end

function SHOTS.zero_carrion()
    local CheatMode = require("src.systems.CheatMode")
    freshRun(os.getenv("TRAILER_BOSS_CLASS") or "warrior")
    moodOn()
    CheatMode.goToAct(1, true)
    shotBegin("zero_carrion")
    waitBossReady(60)
    logMark("ready")
    wait(0.8)
    fastTurns(tonumber(os.getenv("TRAILER_BOSS_TURNS") or "2"), tonumber(os.getenv("TRAILER_BOSS_SPEED") or "0.8"), 0.3)
    local swarmDone = false
    for _ = 1, tonumber(os.getenv("TRAILER_BOSS_PASS") or "0") do
        if state() ~= "playing" or not game().enemy or game().enemy.health <= 0 then break end
        waitPlayerTurn(25)
        wait(0.8)
        local g = game()
        local it = g.enemy.intent
        if os.getenv("TRAILER_SWARM_HP") and it and it.swarm and (it.hits or 0) > 1 and not swarmDone then
            local CM = require("src.systems.CheatMode")
            if CM.god then CM.toggleGod() end
            local dmg = (it.perHit or 0) * (it.hits or 1)
            g.player.armor = 0
            g.player.health = math.min(g.player.maxHealth, dmg + 9)
            logMark("swarm_staged", { dmg = dmg, hp = g.player.health })
            swarmDone = true
        end
        logMark("pass")
        pressEnd()
        wait(0.5)
        if swarmDone then
            waitPlayerTurn(25)
            local CM = require("src.systems.CheatMode")
            if not CM.god then CM.toggleGod() end
            logMark("swarm_hp", { hp = game().player.health })
            break
        end
    end
    waitPlayerTurn(25)
    wait(0.8)
    stageLethal(tonumber(os.getenv("TRAILER_LOW_HP") or "9"))
    wait(40, function() return state() == "roundEval" end)
    logMark("dead")
    wait(tonumber(os.getenv("TRAILER_TAIL") or "4"))
    shotEnd()
    moodOff()
end

local function attacksOnly()
    local g = game()
    local mana = g.player and g.player.mana or 0
    local list = {}
    for i, c in ipairs(hand()) do
        if c.type == "attack" then list[#list + 1] = { i = i, c = c } end
    end
    table.sort(list, function(a, b)
        local da, db = (a.c.attack or 0), (b.c.attack or 0)
        if da ~= db then return da > db end
        return a.i < b.i
    end)
    local picked = {}
    for _, it in ipairs(list) do
        local cost = it.c.cost or 0
        if cost <= mana and #picked < 4 then
            picked[#picked + 1] = it.c
            mana = mana - cost
        end
    end
    return picked
end

function SHOTS.zero_carrion_c10c()
    local CheatMode = require("src.systems.CheatMode")
    local CB = require("src.systems.CombatBeats")
    local DP = require("src.systems.DamagePreview")
    freshRun(os.getenv("TRAILER_BOSS_CLASS") or "warrior")
    moodOn()
    CheatMode.goToAct(1, true)
    shotBegin("zero_carrion_c10c")
    waitBossReady(60)
    logMark("ready")
    wait(0.8)
    local g = game()
    if CheatMode.god then CheatMode.toggleGod() end
    local crows = tonumber(os.getenv("TRAILER_CROWS") or "6")
    local cur = g.enemy:getStatusStacks("swarm")
    if crows > cur then g.enemy:addStatusEffect({ name = "swarm", stacks = crows - cur, duration = 999 }) end
    g.enemy._forcedNext = "murder_of_crows"
    g.enemy:rollIntent(g.player)
    g.player.health = tonumber(os.getenv("TRAILER_HERO_HP") or "41")
    g.player.armor = 0
    local cards = attacksOnly()
    local d1 = math.floor(DP.simulate(g, cards).damage or 0)
    local h1 = tonumber(os.getenv("TRAILER_REI_LEFT") or "30")
    g.enemy.health = math.min(g.enemy.maxHealth, d1 + h1)
    logMark("staged", { d1 = d1, rei = g.enemy.health, hero = g.player.health,
        hits = g.enemy.intent.hits or 0, perHit = g.enemy.intent.perHit or 0 })
    wait(2.0)
    local old = CB.speed
    CB.speed = tonumber(os.getenv("TRAILER_BOSS_SPEED") or "0.8")
    logMark("t1_pick", { n = #cards })
    for _, c in ipairs(cards) do selectCard(c, 0.3) end
    wait(0.3)
    logMark("t1_play")
    pressPlay()
    wait(0.5)
    waitPlayerTurn(40)
    wait(0.6)
    logMark("pass", { rei = game().enemy.health, hero = game().player.health })
    pressEnd()
    wait(0.5)
    waitPlayerTurn(40)
    CB.speed = old
    g = game()
    logMark("t2_turn", { rei = g.enemy.health, hero = g.player.health })
    wait(1.0)
    cards = attacksOnly()
    local sim = DP.simulate(g, cards)
    logMark("lethal_pick", { n = #cards, dmg = math.floor(sim.damage or 0), rei = g.enemy.health })
    wait(0.6)
    for _, c in ipairs(cards) do selectCard(c, 0.4) end
    wait(1.4)
    logMark("lethal_ready", { dmg = math.floor(sim.damage or 0), rei = game().enemy.health })
    pressPlay()
    wait(40, function() return state() == "roundEval" end)
    logMark("dead")
    wait(tonumber(os.getenv("TRAILER_TAIL") or "4"))
    shotEnd()
    if not CheatMode.god then CheatMode.toggleGod() end
    moodOff()
end

function SHOTS.cards_c11f()
    local CheatMode = require("src.systems.CheatMode")
    local WorldRoad = require("src.ui.WorldRoad")
    local DP = require("src.systems.DamagePreview")
    freshRun(os.getenv("TRAILER_DECK_CLASS") or "rogue")
    moodOn()
    local id = os.getenv("TRAILER_DECK_ENEMY") or "pit_brute"
    local act, nt = tierOf(id)
    settleAct(act or 3)
    forceEnemy(id)
    CheatMode.jumpTo(nt or "elite")
    wait(15, function() return WorldRoad.isTraveling() end)
    wait(0.05)
    shotBegin("cards_c11f")
    logMark("travel")
    wait(30, function() return not WorldRoad.isTraveling() end)
    logMark("handoff")
    wait(45, function() return state() == "playing" and CheatMode.combatReady(true) end)
    local g = game()
    g.player.mana = 5
    local d1 = math.floor(DP.simulate(g, pickPlay(attackFirst)).damage or 0)
    local hp = math.max(20, math.floor(d1 * tonumber(os.getenv("TRAILER_HP_MULT") or "1.6")))
    g.enemy.maxHealth = hp
    g.enemy.health = hp
    logMark("ready", { d1 = d1, hp = hp })
    wait(0.4)
    fastTurns(tonumber(os.getenv("TRAILER_DECK_TURNS") or "2"), tonumber(os.getenv("TRAILER_DECK_SPEED") or "0.72"), 0.2)
    logMark("after", { hp = game().enemy and game().enemy.health or -1 })
    wait(3.0)
    shotEnd()
    forceEnemy(nil)
    if state() == "playing" then closeBattle() end
    moodOff()
end

function SHOTS.zero_monarch()
    local CheatMode = require("src.systems.CheatMode")
    freshRun(os.getenv("TRAILER_BOSS_CLASS") or "warrior")
    moodOn()
    CheatMode.goToAct(4, true)
    waitBossReady(60)
    wait(0.5)
    shotBegin("zero_monarch")
    local g = game()
    local spec = require("src.systems.BossMechanics").frostSpec(g)
    g.player.frost = (spec and spec.threshold) or 4
    logMark("frost_set")
    wait(1.0)
    pressEnd()
    waitPlayerTurn(25)
    logMark("frozen")
    wait(1.5)
    g = game()
    g.player.mana = 5
    local cards = {}
    for _, c in ipairs(hand()) do
        if not c.frozen and c.type == "attack" and #cards < 1 then cards[#cards + 1] = c end
    end
    for _, c in ipairs(cards) do selectCard(c, 0.4) end
    wait(0.5)
    pressPlay()
    wait(0.5)
    waitPlayerTurn(25)
    wait(1.5)
    shotEnd()
    closeBattle()
    moodOff()
end

function SHOTS.zero_tyrant()
    local CheatMode = require("src.systems.CheatMode")
    freshRun(os.getenv("TRAILER_BOSS_CLASS") or "warrior")
    moodOn()
    CheatMode.goToAct(3, true)
    waitBossReady(60)
    wait(0.5)
    shotBegin("zero_tyrant")
    local g = game()
    g.enemy.health = math.ceil(g.enemy.maxHealth * 0.76)
    logMark("hp_set")
    wait(1.5)
    fastTurns(1, 0.8, 0.35)
    wait(2.0)
    shotEnd()
    closeBattle()
    moodOff()
end

local function gpLog(tag, extra)
    local r = run()
    local g = game()
    print(("[gp] %s f=%d state=%s node=%s act=%s hp=%s mana=%s hand=%d"):format(tag, S.shotFrame, tostring(state()),
        tostring(r and r.currentNode and r.currentNode.type), tostring(r and r.actNumber),
        tostring(g and g.enemy and g.enemy.health), tostring(g and g.player and g.player.mana), #hand()))
    logMark(tag, extra)
end

local function gpRun(class)
    if run() then dropRun() end
    if state() ~= "menu" then toMenu() end
    api().startGame(class, 0)
    wait(0.3)
end

local function hoverHand(secs)
    for _, c in ipairs(hand()) do
        local cx, cy = cardCenter(c)
        moveToContent(cx, cy - 10, 0.45)
        wait(secs or 0.9)
    end
end

function SHOTS.gp_probe()
    local CheatMode = require("src.systems.CheatMode")
    local WorldRoad = require("src.ui.WorldRoad")
    gpRun(os.getenv("TRAILER_GP_CLASS") or "warrior")
    shotBegin("gp_probe")
    for i = 1, 8 do wait(1.0) gpLog("t" .. i) end
    if not (WorldRoad._fork and WorldRoad._fork.markBoxes and WorldRoad._fork.markBoxes[1]) then
        CheatMode.advanceFloor()
        wait(10, function()
            local f = WorldRoad._fork
            return f and (f.animIn or 0) >= 1 and f.markBoxes and f.markBoxes[1] ~= nil
        end)
    end
    gpLog("fork")
    local f = WorldRoad._fork
    local n = f and f.n or 0
    for i = 1, n do
        local bx = f.markBoxes[i]
        if bx then
            moveToReal((bx.x1 + bx.x2) / 2, (bx.y1 + bx.y2) / 2, 0.6)
            wait(0.8)
        end
    end
    local pickIdx = 1
    for i = 1, n do
        local node = run().pendingNodes and run().pendingNodes[i]
        if node and node.type == "battle" then pickIdx = i end
    end
    local bx = f and f.markBoxes and f.markBoxes[pickIdx]
    if bx then
        moveToReal((bx.x1 + bx.x2) / 2, (bx.y1 + bx.y2) / 2, 0.5)
        wait(0.3)
        click()
    end
    gpLog("picked")
    wait(45, function() return state() == "playing" and CheatMode.combatReady(true) end)
    gpLog("ready")
    hoverHand(0.8)
    local picks = pickPlay(attackFirst)
    for _, c in ipairs(picks) do selectCard(c, 0.4) end
    gpLog("selected", { n = #picks })
    wait(0.6)
    pressPlay()
    wait(0.8)
    waitPlayerTurn(25)
    gpLog("after_play")
    wait(1.0)
    pressEnd()
    gpLog("end_turn")
    wait(0.5)
    waitPlayerTurn(30)
    gpLog("turn2")
    wait(1.0)
    key("d")
    wait(3.0)
    gpLog("deck")
    key("d")
    wait(0.8)
    key("m")
    wait(3.5)
    gpLog("journal")
    key("m")
    wait(1.0)
    shotEnd()
    closeBattle()
end

local function gpBuild(class)
    local b = BUILDS[class]
    local g, r = game(), run()
    if not (b and g and r) then return end
    local deck = {}
    for _, id in ipairs(b.deck) do deck[#deck + 1] = { id = id } end
    r.currentDeck = deck
    r.jokers, r.jokerActive = {}, {}
    for _, id in ipairs(b.jokers) do pcall(g.addJokerToRun, g, id) end
end

local function gpReady(secs)
    local CheatMode = require("src.systems.CheatMode")
    return wait(secs or 45, function() return state() == "playing" and CheatMode.combatReady(true) end)
end

local function gpTurn(prefer, hoverSecs, selSecs)
    local g = game()
    if not g or not g.enemy or g.enemy.health <= 0 then return false end
    if hoverSecs then hoverHand(hoverSecs) end
    local picks = pickPlay(prefer or attackFirst)
    for _, c in ipairs(picks) do selectCard(c, selSecs or 0.4) end
    gpLog("selected", { n = #picks })
    wait(0.5)
    pressPlay()
    gpLog("play")
    wait(0.6)
    waitPlayerTurn(30)
    gpLog("resolved")
    return true
end

local function gpTakeReward(prefer)
    local sc = api().screens().reward
    wait(30, function() return state() == "cardReward" and sc:isVisible() end)
    wait(1.4)
    gpLog("reward")
    local insts = sc.cardInstances or {}
    for _, inst in ipairs(insts) do
        local cx, cy = cardCenter(inst)
        moveToContent(cx, cy, 0.45)
        wait(0.7)
    end
    local pick, pidx, best = nil, nil, -1
    for i, o in ipairs(sc.shopOffers or {}) do
        local inst = o.cardInstance
        if o.type == "card" and inst then
            local score = (inst.type == "attack" and 1000 or 0) + (inst.attack or 0)
            if prefer and o.id == prefer then score = 1e9 end
            if score > best then pick, pidx, best = o, i, score end
        end
    end
    if pick then
        local cx, cy = cardCenter(pick.cardInstance)
        moveToContent(cx, cy, 0.4)
        wait(0.3)
        click()
        wait(0.9)
        gpLog("pick", { id = pick.id })
        sc:purchaseOffer(pick, pidx)
    end
    wait(3.0)
end

function SHOTS.gp_class()
    dropRun()
    local menu = api().screens().menu
    local b = menu and menu.buttons and menu.buttons.play
    S.mx, S.my = 1300, 700
    wait(3.5)
    shotBegin("gp_class")
    wait(0.8)
    if b then
        moveToContent(b.x + b.width / 2, b.y + b.height / 2, 0.7)
        wait(0.3)
        click()
    end
    if not wait(1.5, function() return state() == "classSelection" end) then
        gpLog("play_fallback")
        menu:onPlayClick()
    end
    wait(4, function() return state() == "classSelection" end)
    wait(1.0)
    local cs = api().screens().classSelect
    for _, id in ipairs({ "rogue", "mage", "warrior" }) do
        local p = cs and cs:_panelOf(id)
        local cx, cy = rectCenter(p and p.medallion)
        if cx then
            moveToContent(cx, cy, 0.6)
            wait(0.3)
            click()
            wait(1.3)
        end
    end
    gpLog("chosen")
    cs:selectClass("warrior")
    wait(10, function() return state() ~= "classSelection" end)
    gpLog("started")
    wait(2.0)
    shotEnd()
end

function SHOTS.gp_first()
    local CheatMode = require("src.systems.CheatMode")
    if not run() then gpRun("warrior") end
    shotBegin("gp_first")
    gpLog("road")
    local staged = false
    wait(45, function()
        local g = game()
        if not staged and g and g.enemy and g.enemy.maxHealth then
            g.enemy.maxHealth = 16
            g.enemy.health = 16
            staged = true
        end
        return state() == "playing" and CheatMode.combatReady(true)
    end)
    gpLog("ready")
    wait(0.8)
    gpTurn(attackFirst, 1.1, 0.5)
    wait(0.8)
    gpLog("end_turn")
    pressEnd()
    wait(0.5)
    waitPlayerTurn(30)
    gpLog("turn2")
    wait(0.8)
    gpTurn(attackFirst, nil, 0.5)
    wait(40, function() return state() == "roundEval" end)
    gpLog("won")
    local re = api().screens().roundEval
    wait(8, function() return re.cashOutReady end)
    wait(1.0)
    re:_onCashOutClick()
    gpTakeReward()
    gpLog("deck_open")
    key("d")
    wait(3.0)
    key("d")
    wait(0.8)
    shotEnd()
end

function SHOTS.gp_fork()
    local CheatMode = require("src.systems.CheatMode")
    local WorldRoad = require("src.ui.WorldRoad")
    if not run() then gpRun("warrior") end
    if state() ~= "mapSelection" then CheatMode.advanceFloor() end
    wait(12, function()
        local f = WorldRoad._fork
        return f and (f.animIn or 0) >= 1 and f.markBoxes and f.markBoxes[1] ~= nil
    end)
    S.mx, S.my = 1500, 900
    shotBegin("gp_fork")
    wait(0.8)
    local f = WorldRoad._fork
    local n = f and f.n or 0
    for i = 1, n do
        local bx = f.markBoxes[i]
        if bx then
            moveToReal((bx.x1 + bx.x2) / 2, (bx.y1 + bx.y2) / 2, 0.6)
            wait(0.9)
        end
    end
    local pickIdx = 1
    for i = 1, n do
        local node = run().pendingNodes and run().pendingNodes[i]
        if node and node.type == "battle" then pickIdx = i end
    end
    local bx = f and f.markBoxes and f.markBoxes[pickIdx]
    if bx then
        moveToReal((bx.x1 + bx.x2) / 2, (bx.y1 + bx.y2) / 2, 0.5)
        wait(0.3)
        click()
    end
    gpLog("picked")
    gpReady(45)
    wait(1.0)
    shotEnd()
    closeBattle()
end

-- Mesmas cartas do trailer publicado: ordena o monte na primeira compra do turno (reshuffle = compra com monte vazio).
local function c14Deal(ids, drop, reshuffle)
    local g = game()
    local cls = getmetatable(g).__index
    local draw = type(cls) == "table" and cls.drawCard or g.drawCard
    local function order()
        local pool = {}
        for _, pile in ipairs({ g.deck, g.discard }) do
            for i = #pile, 1, -1 do
                local c = table.remove(pile, i)
                if c.id ~= drop then pool[#pool + 1] = c end
            end
        end
        local top = {}
        for _, id in ipairs(ids) do
            for i, c in ipairs(pool) do
                if c.id == id then top[#top + 1] = table.remove(pool, i) break end
            end
        end
        assert(#top == #ids, "c14Deal: carta ausente")
        for _, c in ipairs(pool) do top[#top + 1] = c end
        return top
    end
    g.drawCard = function(self, delay)
        self.drawCard = nil
        local cards = order()
        if reshuffle then
            self.discard = cards
            self.shuffleDeck = function(me) me.shuffleDeck = nil me.deck = cards end
        else
            self.deck = cards
        end
        gpLog("deal", { n = #cards })
        return draw(self, delay)
    end
end

-- O trailer publicado foi gravado com 5 de mana e o jogador sem perder vida nas lutas de chefe.
local function c14BossSetup()
    local CheatMode = require("src.systems.CheatMode")
    require("src.core.Config").Game.PLAYER_MAX_MANA = 5
    if not CheatMode.god then CheatMode.toggleGod() end
end

-- Mao inicial fixa: a luta refaz a mao mais de uma vez antes de comecar, entao ordena sempre que ela esta vazia.
-- Desfeito por S.undoDeal() quando a luta abre.
local function c14FirstHand(want)
    local Game = require("src.core.Game")
    local draw, n = Game.drawCard, 0
    Game.drawCard = function(self, delay)
        if #self.hand == 0 then n = 0 end
        n = n + 1
        for i, c in ipairs(self.deck) do
            if c.id == want[n] then table.insert(self.deck, 1, table.remove(self.deck, i)) break end
        end
        return draw(self, delay)
    end
    S.undoDeal = function() Game.drawCard = draw S.undoDeal = nil end
end

function SHOTS.gp_mid()
    local CheatMode = require("src.systems.CheatMode")
    local WorldRoad = require("src.ui.WorldRoad")
    gpRun(os.getenv("TRAILER_GP_CLASS") or "warrior")
    wait(0.5)
    gpBuild(os.getenv("TRAILER_GP_CLASS") or "warrior")
    settleAct(tonumber(os.getenv("TRAILER_GP_ACT") or "2"))
    gpBuild(os.getenv("TRAILER_GP_CLASS") or "warrior")
    local id = os.getenv("TRAILER_GP_ENEMY") or "spectral_knight"
    local act, nt = tierOf(id)
    forceEnemy(id)
    if id == "ram_cultist" then
        c14FirstHand({ "warrior_iron_wave", "warrior_immolate", "warrior_ghostly_armor", "warrior_bash", "warrior_twin_strike" })
    end
    CheatMode.jumpTo(nt or "elite")
    wait(15, function() return WorldRoad.isTraveling() end)
    wait(0.05)
    S.mx, S.my = 1500, 900
    local shotName = os.getenv("TRAILER_GP_SHOT") or "gp_mid"
    shotBegin(shotName)
    gpLog("travel")
    gpReady(60)
    if S.undoDeal then S.undoDeal() end
    gpLog("ready")
    wait(0.8)
    gpTurn(attackFirst, 0.9, 0.45)
    wait(0.6)
    gpLog("end_turn")
    pressEnd()
    wait(0.5)
    waitPlayerTurn(30)
    gpLog("turn2")
    wait(0.6)
    gpTurn(attackFirst, nil, 0.4)
    wait(1.5)
    shotEnd()
    forceEnemy(nil)
    closeBattle()
    -- c14 v5: a named take (TRAILER_GP_SHOT) records only the fight, no spoils
    if shotName ~= "gp_mid" then return end
    wait(30, function() return state() == "roundEval" or state() == "cardReward" or state() == "mapSelection" end)
    if state() == "roundEval" then
        local re = api().screens().roundEval
        wait(8, function() return re.cashOutReady end)
        re:_onCashOutClick()
    end
    local sc = api().screens().reward
    wait(20, function() return state() == "cardReward" and sc:isVisible() end)
    wait(1.0)
    S.mx, S.my = 1500, 900
    shotBegin("gp_spoils")
    gpTakeReward()
    gpLog("deck_open")
    key("d")
    wait(3.5)
    key("d")
    wait(0.6)
    key("m")
    wait(3.5)
    key("m")
    wait(0.6)
    shotEnd()
end

function SHOTS.gp_class_fight()
    local CheatMode = require("src.systems.CheatMode")
    local WorldRoad = require("src.ui.WorldRoad")
    local class = os.getenv("TRAILER_GP_CLASS") or "mage"
    gpRun(class)
    wait(0.5)
    local id = os.getenv("TRAILER_GP_ENEMY") or "hellhound"
    local act, nt = tierOf(id)
    settleAct(act or 3)
    gpBuild(class)
    forceEnemy(id)
    CheatMode.jumpTo(nt or "battle")
    wait(15, function() return WorldRoad.isTraveling() end)
    wait(0.05)
    S.mx, S.my = 1500, 900
    local name = "gp_" .. class .. "_a" .. tostring(act)
    shotBegin(name)
    gpLog("travel")
    gpReady(60)
    gpLog("ready")
    wait(0.6)
    gpTurn(attackFirst, nil, 0.4)
    wait(0.6)
    pressEnd()
    wait(0.5)
    waitPlayerTurn(30)
    wait(0.5)
    gpTurn(attackFirst, nil, 0.4)
    wait(1.5)
    shotEnd()
    forceEnemy(nil)
    closeBattle()
end

local function gpWithEnv(vars, fn)
    local getenv = os.getenv
    os.getenv = function(k) if vars[k] ~= nil then return vars[k] end return getenv(k) end
    local ok, err = pcall(fn)
    os.getenv = getenv
    if not ok then error(err) end
end

function SHOTS.gp_mage()
    gpWithEnv({ TRAILER_GP_CLASS = "mage", TRAILER_GP_ENEMY = "hellhound" }, SHOTS.gp_class_fight)
end

-- c14 v5: the ~0:15 loop fight on the Rune Golem (act 2 elite) instead of the Spectral Knight
function SHOTS.gp_golem()
    gpWithEnv({ TRAILER_GP_ENEMY = "rune_golem", TRAILER_GP_SHOT = "gp_golem" }, SHOTS.gp_mid)
end

-- c14 v6: the ~0:15 loop fight on the Dullahan (act 6 elite: walks in on ghostfire, laughs) instead of the Rune Golem
function SHOTS.gp_dullahan()
    gpWithEnv({ TRAILER_GP_ENEMY = "dullahan", TRAILER_GP_ACT = "6", TRAILER_GP_SHOT = "gp_dullahan" }, SHOTS.gp_mid)
end

-- c14 v7: the ~0:15 loop fight on the Ram Cultist (act 2 battle: walks onto his ritual circle) instead of the Dullahan
function SHOTS.gp_ram_cultist()
    gpWithEnv({ TRAILER_GP_ENEMY = "ram_cultist", TRAILER_GP_SHOT = "gp_ram_cultist" }, SHOTS.gp_mid)
end

function SHOTS.gp_rogue()
    gpWithEnv({ TRAILER_GP_CLASS = "rogue", TRAILER_GP_ENEMY = "mire_hag" }, SHOTS.gp_class_fight)
end

local function gpBossRun(act, name, stage)
    local CheatMode = require("src.systems.CheatMode")
    gpRun("warrior")
    wait(0.5)
    gpBuild("warrior")
    moodOn()
    CheatMode.goToAct(act, true)
    gpBuild("warrior")
    S.mx, S.my = 1500, 900
    shotBegin(name)
    gpLog("travel")
    local staged = false
    wait(60, function()
        local g = game()
        if not staged and stage and g and g.enemy and g.enemy.maxHealth and run() and run().currentNode
            and run().currentNode.type == "boss" then
            stage(g)
            staged = true
        end
        local r = run()
        return state() == "playing" and r and r.currentNode and r.currentNode.type == "boss"
            and CheatMode.combatReady(true)
    end)
    gpLog("ready")
end

local function gpBestAttack()
    local g = game()
    local DP = require("src.systems.DamagePreview")
    local best, bestDmg = nil, -1
    for _, c in ipairs(hand()) do
        if c.type == "attack" and not c.frozen and (c.cost or 0) <= (g.player.mana or 0) then
            local ok, sim = pcall(DP.simulate, g, { c })
            local d = ok and sim and sim.damage or (c.attack or 0)
            if d > bestDmg then best, bestDmg = c, d end
        end
    end
    return best
end

function SHOTS.gp_tyrant()
    gpBossRun(3, "gp_tyrant", function(g)
        g.enemy.health = math.ceil(g.enemy.maxHealth * 0.77)
        g.enemy.armor = 0
    end)
    game().enemy.armor = 0
    wait(0.8)
    local c = gpBestAttack()
    if c then
        local cx, cy = cardCenter(c)
        moveToContent(cx, cy - 10, 0.5)
        wait(1.0)
        selectCard(c, 0.3)
        gpLog("selected", { id = c.id })
        wait(0.4)
        pressPlay()
        gpLog("play")
        wait(0.6)
        waitPlayerTurn(30)
        gpLog("resolved")
    end
    wait(2.5)
    shotEnd()
    closeBattle()
    moodOff()
end

function SHOTS.gp_monarch()
    local CheatMode = require("src.systems.CheatMode")
    c14BossSetup()
    gpBossRun(4, "gp_monarch", nil)
    wait(0.8)
    local g = game()
    local spec = require("src.systems.BossMechanics").frostSpec(g)
    g.player.frost = (spec and spec.threshold) or 4
    gpLog("frost_set")
    wait(0.6)
    pressEnd()
    gpLog("end_turn")
    waitPlayerTurn(30)
    gpLog("frozen")
    wait(1.6)
    g = game()
    local c = gpBestAttack()
    if c then
        local cx, cy = cardCenter(c)
        moveToContent(cx, cy - 10, 0.5)
        wait(0.7)
        selectCard(c, 0.3)
        wait(0.3)
        pressPlay()
        gpLog("play1")
        wait(0.6)
        waitPlayerTurn(30)
    end
    wait(0.6)
    g = game()
    g.player.frost = 0
    pressEnd()
    gpLog("end_turn2")
    waitPlayerTurn(30)
    gpLog("lethal_turn")
    wait(0.8)
    g = game()
    local DP = require("src.systems.DamagePreview")
    local cards = {}
    local mana = g.player.mana or 0
    local list = {}
    for _, cc in ipairs(hand()) do
        if cc.type == "attack" and not cc.frozen then list[#list + 1] = cc end
    end
    table.sort(list, function(a, b) return (a.attack or 0) > (b.attack or 0) end)
    for _, cc in ipairs(list) do
        if (cc.cost or 0) <= mana and #cards < 3 then cards[#cards + 1] = cc mana = mana - (cc.cost or 0) end
    end
    local dmg = math.floor(DP.simulate(g, cards).damage or 0)
    if dmg > 4 then g.enemy.health = math.max(1, dmg - 3) end
    g.player.health = 9
    g.player.armor = 0
    gpLog("lethal_pick", { n = #cards, dmg = dmg })
    wait(1.0)
    for _, cc in ipairs(cards) do selectCard(cc, 0.4) end
    wait(1.4)
    gpLog("lethal_ready", { dmg = dmg })
    pressPlay()
    wait(40, function() return state() == "roundEval" end)
    gpLog("dead")
    wait(1.0)
    shotEnd()
    moodOff()
    if not CheatMode.god then CheatMode.toggleGod() end
end

function SHOTS.gp_mid2()
    local CheatMode = require("src.systems.CheatMode")
    local WorldRoad = require("src.ui.WorldRoad")
    for _, id in ipairs({ "ram_cultist", "moon_gargoyle" }) do
        gpRun("warrior")
        wait(0.5)
        gpBuild("warrior")
        settleAct(2)
        gpBuild("warrior")
        forceEnemy(id)
        CheatMode.jumpTo("battle")
        wait(15, function() return WorldRoad.isTraveling() end)
        wait(0.05)
        S.mx, S.my = 1500, 900
        shotBegin("gp_mid2_" .. id)
        gpLog("travel")
        gpReady(60)
        gpLog("ready")
        wait(0.6)
        for t = 1, 3 do
            local g = game()
            if state() ~= "playing" or not g.enemy or g.enemy.health <= 0 then break end
            if not CheatMode.combatReady(true) then waitPlayerTurn(30) end
            wait(0.4)
            gpTurn(attackFirst, nil, 0.35)
            if state() ~= "playing" or not game().enemy or game().enemy.health <= 0 then break end
            wait(0.5)
            pressEnd()
            wait(0.5)
            waitPlayerTurn(30)
        end
        wait(1.5)
        shotEnd()
        forceEnemy(nil)
        if state() == "playing" then closeBattle() end
    end
end

local function c14Attacks(maxN)
    local g = game()
    local mana = g.player and g.player.mana or 0
    local list = {}
    for _, c in ipairs(hand()) do
        if c.type == "attack" and not c.frozen then list[#list + 1] = c end
    end
    table.sort(list, function(a, b) return (a.attack or 0) > (b.attack or 0) end)
    local cards = {}
    for _, c in ipairs(list) do
        if (c.cost or 0) <= mana and #cards < (maxN or 2) then
            cards[#cards + 1] = c
            mana = mana - (c.cost or 0)
        end
    end
    return cards
end

local function c14Cross(at, tag, maxN, fixed)
    local g = game()
    local e = g.enemy
    local DP = require("src.systems.DamagePreview")
    local cards = c14Attacks(maxN)
    if #cards == 0 then
        gpLog(tag .. "_nocards")
        e.armor = 0
        e:takeDamage(math.max(1, e.health - math.floor(e.maxHealth * at) + 2))
        require("src.systems.Sfx").play("swordSound")
        g:settleEnemyDamage()
        return
    end
    local dmg = fixed or math.floor(DP.simulate(g, cards).damage or 0)
    e.armor = 0
    if dmg > 4 then e.health = math.min(e.maxHealth, math.floor(e.maxHealth * at) - 2 + dmg) end
    gpLog(tag .. "_pick", { n = #cards, dmg = dmg })
    wait(0.4)
    for _, c in ipairs(cards) do selectCard(c, 0.4) end
    wait(0.5)
    pressPlay()
    gpLog(tag, { dmg = dmg })
end

local function c14EnemyTurn(tag)
    local g = game()
    g.player.health = g.player.maxHealth
    wait(0.4)
    pressEnd()
    gpLog(tag)
    wait(0.5)
    waitPlayerTurn(30)
    wait(0.6)
end

function SHOTS.c14_maiden()
    c14BossSetup()
    gpBossRun(6, "c14_maiden", nil)
    wait(1.0)
    c14Deal({ "warrior_flame_barrier", "warrior_heavy_blade", "warrior_twin_strike", "warrior_bash", "warrior_ghostly_armor" }, "warrior_demon_form")
    c14EnemyTurn("p1_enemy")
    c14Cross(0.75, "p2_totality", 2)
    wait(3.4)
    waitPlayerTurn(30)
    c14Deal({ "warrior_immolate", "warrior_twin_strike", "warrior_colossus_blow", "warrior_iron_wave", "warrior_twin_strike" })
    c14EnemyTurn("p2_enemy")
    c14Cross(0.50, "p3_corona", 2, 43)
    wait(3.4)
    waitPlayerTurn(30)
    c14Deal({ "warrior_flame_barrier", "warrior_heavy_blade", "warrior_bash", "warrior_ghostly_armor", "warrior_twin_strike" }, nil, true)
    c14EnemyTurn("p3_enemy")
    c14Cross(0.25, "p4_diamond", 2)
    wait(3.4)
    waitPlayerTurn(30)
    c14EnemyTurn("p4_enemy")
    local g = game()
    g.player.mana = math.max(g.player.mana or 0, 5)
    local DP = require("src.systems.DamagePreview")
    local cards = c14Attacks(3)
    local dmg = math.floor(DP.simulate(g, cards).damage or 0)
    if dmg > 4 then g.enemy.health = math.max(1, dmg - 3) end
    g.player.health = 9
    g.player.armor = 0
    gpLog("lethal_pick", { n = #cards, dmg = dmg, phase = g.enemy._phaseIdx or 0 })
    wait(1.0)
    for _, c in ipairs(cards) do selectCard(c, 0.4) end
    wait(1.4)
    gpLog("lethal_ready", { dmg = dmg })
    pressPlay()
    wait(40, function() return game().enemy and game().enemy.health <= 0 end)
    gpLog("dead")
    wait(45, function() return state() == "victory" end)
    gpLog("victory")
    wait(9.0)
    shotEnd()
    moodOff()
end

local function c14Transition(act)
    local CheatMode = require("src.systems.CheatMode")
    gpRun("warrior")
    wait(0.5)
    gpBuild("warrior")
    moodOn()
    CheatMode.goToAct(act, true)
    gpBuild("warrior")
    waitBossReady(90)
    wait(0.6)
    CheatMode.kill()
    wait(40, function() return state() == "roundEval" end)
    local re = api().screens().roundEval
    wait(10, function() return re.cashOutReady end)
    wait(0.6)
    re:_onCashOutClick()
    wait(10, function() return state() == "cardReward" end)
    wait(1.0)
    _G.ACT_INTRO_FORCE = true
    shotBegin("c14_intro_a" .. (act + 1))
    gpLog("reward")
    wait(0.5)
    local rw = api().screens().reward
    if rw.skipButton and rw.skipButton.onClick then rw.skipButton.onClick() end
    wait(5, function() return state() == "actIntro" end)
    gpLog("intro")
    wait(25, function() return state() == "mapSelection" end)
    gpLog("fork")
    wait(2.5)
    shotEnd()
    _G.ACT_INTRO_FORCE = nil
    moodOff()
end

function SHOTS.c14_intros()
    for a in (os.getenv("TRAILER_C14_ACTS") or "1,2,3,4,5"):gmatch("%d") do c14Transition(tonumber(a)) end
end

function SHOTS.c14_intro_a1()
    if run() then dropRun() end
    if state() ~= "menu" then toMenu() end
    moodOn()
    _G.ACT_INTRO_FORCE = true
    shotBegin("c14_intro_a1")
    api().startGame("warrior", 0)
    gpLog("start")
    wait(5, function() return state() == "actIntro" end)
    gpLog("intro")
    wait(25, function() return state() ~= "actIntro" end)
    gpLog("after")
    wait(2.5)
    shotEnd()
    _G.ACT_INTRO_FORCE = nil
    moodOff()
end

-- c14 v4: boss entrance takes with the cinematic intro from the road. TRAILER_PON_AT (s) turns the
-- CRT on mid-travel (game power-on, the same one as boot) so the trailer opens on a TV switching on.
local function c14BossEntrance(act, name, opts)
    opts = opts or {}
    local CheatMode = require("src.systems.CheatMode")
    local CRT = require("src.ui.CRTShader")
    local BC = require("src.ui.BossCinematic")
    gpRun("warrior")
    wait(0.5)
    gpBuild("warrior")
    moodOn()
    CheatMode.goToAct(act, true)
    gpBuild("warrior")
    S.mx, S.my = 1500, 900
    if opts.hand then c14FirstHand(opts.hand) end
    local pon = opts.powerOn and (tonumber(os.getenv("TRAILER_PON_AT") or "") or 5.0) or nil
    if pon then CRT.setPower(0, 1) end
    shotBegin(name)
    gpLog("travel")
    local fr, cine = 0, false
    wait(60, function()
        fr = fr + 1
        if pon and fr == math.floor(pon * FPS) then
            CRT.powerOn(tonumber(os.getenv("TRAILER_PON_DUR") or "") or 1.8)
            require("src.systems.Sfx").play("bootTvPowerOn")
            gpLog("power_on")
        end
        if not cine and BC.isActive() then
            cine = true
            gpLog("cine")
        end
        local r = run()
        return state() == "playing" and r and r.currentNode and r.currentNode.type == "boss"
            and CheatMode.combatReady(true)
    end)
    if S.undoDeal then S.undoDeal() end
    gpLog("ready")
    if opts.turn then
        wait(0.8)
        local c = gpBestAttack()
        if c then
            local cx, cy = cardCenter(c)
            moveToContent(cx, cy - 10, 0.5)
            wait(0.8)
            selectCard(c, 0.3)
            gpLog("selected", { id = c.id })
            wait(0.4)
            pressPlay()
            gpLog("play")
            wait(0.6)
            waitPlayerTurn(30)
            gpLog("resolved")
        end
    end
    wait(opts.tail or 2.0)
    shotEnd()
    closeBattle()
    moodOff()
    if pon then CRT.setPower(1, 1) end
end

function SHOTS.c14_carrion() c14BossEntrance(1, "c14_carrion", { powerOn = true, turn = true,
    hand = { "warrior_ghostly_armor", "warrior_flame_barrier", "warrior_heavy_blade", "warrior_iron_wave", "warrior_bash" } }) end
function SHOTS.c14_lich() c14BossEntrance(2, "c14_lich", { tail = 1.5 }) end
function SHOTS.c14_colossus() c14BossEntrance(5, "c14_colossus", { tail = 1.5 }) end
function SHOTS.c14_v4() SHOTS.c14_carrion() SHOTS.c14_lich() SHOTS.c14_colossus() end

function M.run(which)
    love.filesystem.createDirectory(OUT)
    local list = {}
    for name in tostring(which or os.getenv("TRAILER_SHOTS") or "spike"):gmatch("[^,]+") do
        list[#list + 1] = name
    end
    local ok, err = pcall(function()
        boot()
        for _, name in ipairs(list) do
            local fn = SHOTS[name]
            if not fn then error("shot desconhecido: " .. name) end
            fn()
            shotEnd()
        end
    end)
    if not ok then
        print("[FAIL] trailer_record: " .. tostring(err))
        print(debug.traceback())
        return false
    end
    print("[ok] trailer_record pronto em " .. love.filesystem.getSaveDirectory() .. "/" .. OUT)
    return true
end

return M
