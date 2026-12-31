local M = {}

local VW, VH = (os.getenv("LOJA_VIRTUAL") or ""):match("^(%d+)x(%d+)$")
VW, VH = tonumber(VW) or 1920, tonumber(VH) or 1080
local TOPBAR = 80

local FORKS = {
    shop = { nodes = { "battle", "elite", "shop" }, idx = 3 },
    event = { nodes = { "event", "rest", "battle" }, idx = 1 },
    elite = { nodes = { "battle", "elite", "shop" }, idx = 2 },
    battle = { nodes = { "battle", "elite", "shop" }, idx = 1 },
    rest = { nodes = { "event", "rest", "battle" }, idx = 2 },
}

local cv
local dir
local saved = 0

local function canvas()
    if cv then return cv end
    cv = love.graphics.newCanvas(VW, VH)
    love.graphics.getWidth = function() return VW end
    love.graphics.getHeight = function() return VH end
    love.graphics.getDimensions = function() return VW, VH end
    return cv
end

local HERO = {}
HERO.id, HERO.k, HERO.x, HERO.y = (os.getenv("LOJA_HERO") or ""):match("^([%w_]+),(%d+),(%d+),(%d+)$")

local function placeHero(WorldRoad)
    if not HERO.id then return end
    local ER = require("src.ui.EnemyRenderer")
    if not HERO.game then
        local game = require("src.core.Game"):new()
        game:startGame()
        _G.game = game
        game.enemy.spriteId, game.enemy.isBoss = HERO.id, true
        HERO.game = game
        for _ = 1, 30 do ER.update(1 / 30) end
        love.graphics.setCanvas(cv)
        ER.draw(game, 0, 0)
        love.graphics.setCanvas()
        HERO.sizeK = tonumber(HERO.k) / ER.getLastFoot().scale
        for _ = 1, 30 do ER.update(1 / 30) end
    end
    local lo, hi = 0.2, 20
    for _ = 1, 30 do
        local mid = (lo + hi) / 2
        local _, y = WorldRoad.getRoadAnchor(mid, 0, TOPBAR, VW, VH - TOPBAR)
        if y > tonumber(HERO.y) then lo = mid else hi = mid end
    end
    WorldRoad.setBattleRel(hi)
    WorldRoad.setBattleEnemyDraw(function()
        ER._debugSetFrame(1)
        ER.draw(HERO.game, tonumber(HERO.x), tonumber(HERO.y), { sizeK = HERO.sizeK })
    end, tonumber(HERO.y))
end

local function setup(bio)
    local WorldRoad = require("src.ui.WorldRoad")
    canvas()
    WorldRoad.clearCache()
    WorldRoad.resetRun()
    love.math.setRandomSeed(tonumber(os.getenv("LOJA_SEED") or "") or 7)
    WorldRoad.setBiome(bio)
    WorldRoad._blend = nil
    WorldRoad._prevBiomeIndex = nil
    WorldRoad._birdTimer = 1e9
    local function frame()
        love.graphics.setCanvas(cv)
        love.graphics.clear(0, 0, 0, 1)
        placeHero(WorldRoad)
        WorldRoad.draw(0, TOPBAR, VW, VH - TOPBAR, bio)
        if os.getenv("LOJA_NOLABELS") == "1" then
            local rp, rr = love.graphics.print, love.graphics.rectangle
            love.graphics.print = function() end
            love.graphics.rectangle = function(m, x, y, w, h, rx, ...)
                if rx == 6 or rx == 5 then return end
                return rr(m, x, y, w, h, rx, ...)
            end
            WorldRoad.drawOverlays(0, TOPBAR, VW, VH - TOPBAR)
            love.graphics.print, love.graphics.rectangle = rp, rr
        else
            WorldRoad.drawOverlays(0, TOPBAR, VW, VH - TOPBAR)
        end
        love.graphics.setColor(0.1, 0.08, 0.06, 1)
        love.graphics.rectangle("fill", 0, 0, VW, TOPBAR)
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.setCanvas()
    end
    local function tick(n, draw)
        for _ = 1, n do
            WorldRoad.update(1 / 30)
            if draw then frame() end
        end
    end
    return WorldRoad, frame, tick
end

local function boxOf(WorldRoad, idx)
    local f = WorldRoad._fork
    local ge = f and f._geo and f._geo[idx]
    if ge and ge.ih then
        return ge.px, ge.py, ge.iw * ge.s, ge.ih * ge.s
    end
    local lm = WorldRoad._lmMark
    if lm and lm.h and lm.drawn then return lm.px, lm.py, lm.w, lm.h end
end

local function save(name, WorldRoad, idx, full)
    local data = cv:newImageData()
    if full then data:encode("png", dir .. "/" .. name .. ".png") end
    local px, py, bw, bh = boxOf(WorldRoad, idx)
    if px then
        local x1 = math.max(0, math.floor(px - math.max(bw * 0.95, bh * 0.9)))
        local x2 = math.min(VW, math.floor(px + math.max(bw * 0.95, bh * 0.9)))
        local y1 = math.max(0, math.floor(py - bh * 1.15))
        local y2 = math.min(VH, math.floor(py + bh * 0.45))
        if x2 - x1 > 4 and y2 - y1 > 4 then
            local crop = love.image.newImageData(x2 - x1, y2 - y1)
            crop:paste(data, 0, 0, x1, y1, x2 - x1, y2 - y1)
            crop:encode("png", dir .. "/" .. name .. "_base.png")
            crop:release()
        end
    end
    data:release()
    saved = saved + 1
end

local function openFork(WorldRoad, tick, kind, seqName, frame)
    local I18n = require("src.i18n.I18n")
    I18n.init()
    I18n.setLocale("en", true)
    local MM = require("src.systems.MapManager")
    local nodes = {}
    for i, ty in ipairs(FORKS[kind].nodes) do
        nodes[i] = { type = ty, label = MM.labelFor(ty), desc = MM.descFor(ty) }
    end
    WorldRoad._camZ = 5.5
    tick(30, false)
    WorldRoad.showFork(nodes, function() end)
    for i = 1, 20 do
        tick(1, true)
        if seqName and (i == 2 or i == 5 or i == 10) then
            save(string.format("%s_in%02d", seqName, i), WorldRoad, FORKS[kind].idx, false)
        end
    end
end

local function clickMark(WorldRoad, idx)
    local f = WorldRoad._fork
    local b = f and f.markBoxes and f.markBoxes[idx]
    if b then WorldRoad.forkMousePressed((b.x1 + b.x2) / 2, (b.y1 + b.y2) / 2) end
end

local function shot(bio, kind, tod, seq)
    local WorldRoad, frame, tick = setup(bio)
    WorldRoad.setTimeOfDay(tod, true)
    local idx = FORKS[kind].idx
    openFork(WorldRoad, tick, kind, seq and kind, frame)
    if WorldRoad._fork then WorldRoad._fork.hover = nil end
    WorldRoad._blend = nil
    WorldRoad.setTimeOfDay(tod, true)
    WorldRoad.update(1 / 30)
    frame()
    save(string.format("fork_%s", kind), WorldRoad, idx, true)
    if os.getenv("LOJA_HOVER") == "1" and WorldRoad._fork then
        local f = WorldRoad._fork
        f.hover, f._hoverK = idx, f._hoverK or {}
        f._hoverK[idx] = 1
        frame()
        save(string.format("fork_%s_hover", kind), WorldRoad, idx, false)
        f.hover, f._hoverK[idx] = nil, 0
    end
    if os.getenv("LOJA_FRAMES") == "1" then
        for fi = 1, 3 do
            tick(4, true)
            save(string.format("fork_%s_f%d", kind, fi), WorldRoad, idx, false)
        end
    end
    clickMark(WorldRoad, idx)
    for i = 1, 85 do
        tick(1, true)
        if seq and i % 12 == 0 then
            save(string.format("%s_conv%02d", kind, i), WorldRoad, idx, false)
        end
    end
    WorldRoad._blend = nil
    WorldRoad.setTimeOfDay(tod, true)
    WorldRoad.update(1 / 30)
    frame()
    save(string.format("lm_%s", kind), WorldRoad, idx, true)
    if os.getenv("LOJA_FRAMES") == "1" then
        for fi = 1, 3 do
            tick(4, true)
            save(string.format("lm_%s_f%d", kind, fi), WorldRoad, idx, false)
        end
    end
    if seq then
        WorldRoad.travel({})
        for i = 1, 60 do
            tick(1, true)
            if i % 6 == 0 and WorldRoad._lmMark and WorldRoad._lmMark.drawn then
                save(string.format("%s_out%02d", kind, i), WorldRoad, idx, true)
            end
        end
    end
end

function M.run(arg)
    local act, what = tostring(arg or "1"):match("^(%d)[:]?(.*)$")
    act = tonumber(act) or 1
    dir = string.format("loja_base/%s/ato%d", os.getenv("LOJA_TAG") or "raw", act)
    love.filesystem.createDirectory(dir)
    require("src.ui.PixelCanvas").enableNearest()
    local realTime = love.timer.getTime
    love.timer.getTime = function() return 100 end
    local tod = tonumber(os.getenv("LOJA_TOD") or "") or 0.65
    local seq = os.getenv("LOJA_SEQ") == "1"
    if os.getenv("LOJA_NOTUFTS") == "1" then
        require("engine.GrassField").requireTufts = function() end
    end
    for _, k in ipairs({ "shop", "event", "elite", "battle", "rest" }) do
        if (what == "" and k ~= "battle" and k ~= "rest") or what == k then shot(act, k, tod, seq) end
    end
    love.timer.getTime = realTime
    print(love.filesystem.getSaveDirectory() .. "/" .. dir .. " " .. saved)
    love.event.quit()
    return true
end

return M
