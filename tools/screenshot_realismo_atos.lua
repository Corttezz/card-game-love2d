local M = {}

-- Varredura de realismo em 1920x1080: cada ato em viagem (andar 1 e 6), descanso,
-- encruzilhada e inimigo, com e sem sombra (_ns), para medir profundidade, escala e luz.
local W, H, TOP = 1920, 1080, 80
local ENEMY = { "plague_rats", "blight_bull", "hollow_farmer", "plague_rats", "blight_bull", "dusk_shade" }

local function patchDims(w, h)
    local o = { love.graphics.getWidth, love.graphics.getHeight, love.graphics.getDimensions }
    love.graphics.getWidth = function() return w end
    love.graphics.getHeight = function() return h end
    love.graphics.getDimensions = function() return w, h end
    return function()
        love.graphics.getWidth, love.graphics.getHeight, love.graphics.getDimensions = o[1], o[2], o[3]
    end
end

local function restKey(bid)
    if bid == "fields" then return "landmark_rest" end
    return bid .. "_landmark_rest"
end

function M.run(arg)
    local label = tostring(arg or os.getenv("SHOT_LABEL") or "depois")
    local only = os.getenv("REAL_ACTS")
    require("src.ui.PixelCanvas").enableNearest()
    local WorldRoad = require("src.ui.WorldRoad")
    local EnemyRenderer = require("src.ui.EnemyRenderer")
    local ShadowEngine = require("engine.ShadowEngine")
    local biomes = require("src.data.biomes")
    -- variantes A/B do véu de profundidade (REAL_VEIL = força, REAL_GFAR = escurecimento do chão longe)
    local WeatherEngine = require("engine.WeatherEngine")
    local SceneGrade = require("engine.SceneGrade")
    local veilWas, groundWas = WeatherEngine.VEIL_K, SceneGrade.ground
    if os.getenv("REAL_VEIL") then WeatherEngine.VEIL_K = tonumber(os.getenv("REAL_VEIL")) end
    if os.getenv("REAL_GFAR") then
        local gf = tonumber(os.getenv("REAL_GFAR"))
        SceneGrade.ground = function() local _, gr = groundWas(); return gf, gr end
    end
    -- REAL_LITE=1: modo leve (PC fraco) ligado, para comparar com o normal
    local gsWas = _G.gameSettings
    if os.getenv("REAL_LITE") == "1" then
        _G.gameSettings = setmetatable({ lightMode = true }, { __index = gsWas })
    end
    local realTime = love.timer.getTime
    love.timer.getTime = function() return 100 end
    local dir = "realismo_atos/" .. label
    love.filesystem.createDirectory(dir)
    local restore = patchDims(W, H)
    local cv = love.graphics.newCanvas(W, H)

    local oS, oQ, oSil = ShadowEngine.sprite, ShadowEngine.queue, ShadowEngine.silhouette
    local function mute(on)
        if on then
            local nop = function() return true end
            ShadowEngine.sprite, ShadowEngine.queue, ShadowEngine.silhouette = nop, nop, nop
        else
            ShadowEngine.sprite, ShadowEngine.queue, ShadowEngine.silhouette = oS, oQ, oSil
        end
    end

    local function prep(act, fl)
        love.math.setRandomSeed(42)
        math.randomseed(42)
        WorldRoad.clearCache()
        WorldRoad.restoreProgress(act, fl)
        WorldRoad._birds, WorldRoad._critters, WorldRoad._ambient = {}, {}, {}
        WorldRoad._blend, WorldRoad._prevBiomeIndex, WorldRoad._birdTimer = nil, nil, 1e9
        for _ = 1, 3 do WorldRoad.update(1 / 30) end
        WorldRoad._blend, WorldRoad._prevBiomeIndex = nil, nil
    end

    local function draw(act, path)
        love.graphics.setCanvas(cv)
        love.graphics.clear(0, 0, 0, 1)
        WorldRoad.draw(0, TOP, W, H - TOP, act)
        WorldRoad.drawOverlays(0, TOP, W, H - TOP)
        love.graphics.setColor(0.1, 0.08, 0.06, 1)
        love.graphics.rectangle("fill", 0, 0, W, TOP)
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.setCanvas()
        cv:newImageData():encode("png", path)
    end

    local function shoot(act, name, setup)
        for _, ns in ipairs({ false, true }) do
            setup()
            mute(ns)
            draw(act, ("%s/ato%d_%s%s.png"):format(dir, act, name, ns and "_ns" or ""))
            mute(false)
            collectgarbage()
        end
        print(("[ok] ato %d %s tod=%.2f"):format(act, name, WorldRoad._timeOfDay or -1))
        love.graphics.present()
    end

    local I18n = require("src.i18n.I18n")
    I18n.init()
    local Game = require("src.core.Game")

    for act = 1, 6 do
        if not only or only:find(tostring(act), 1, true) then
            shoot(act, "viagem01", function() prep(act, 1) end)
            shoot(act, "viagem06", function() prep(act, 6) end)
            shoot(act, "descanso", function()
                prep(act, 4)
                WorldRoad._landmark = { key = restKey(biomes[act].id),
                    z = WorldRoad._camZ + 4.0, size = 3.6, phase = 0 }
            end)
            WorldRoad._landmark = nil
            shoot(act, "encruzilhada", function()
                prep(act, 3)
                WorldRoad.showFork({ { type = "battle" }, { type = "shop" }, { type = "event" } }, function() end)
                for _ = 1, 40 do WorldRoad.update(1 / 30) end
            end)
            WorldRoad._fork = nil
            local sid = ENEMY[act]
            shoot(act, "inimigo", function()
                local game = Game:new()
                game:startNewRun("warrior")
                game:startGame()
                _G.game = game
                game.enemy.spriteId = sid
                game.enemy.isBoss = false
                EnemyRenderer.resetRun()
                prep(act, 2)
                for _ = 1, 30 do EnemyRenderer.update(1 / 30) end
                local cx, cy = WorldRoad.getRoadAnchor(WorldRoad.BATTLE_REL, 0, TOP, W, H - TOP)
                WorldRoad.setBattleEnemyDraw(function() EnemyRenderer.draw(game, cx, cy) end, cy)
            end)
            WorldRoad.setBattleEnemyDraw(nil)
        end
    end
    cv:release()
    restore()
    love.timer.getTime = realTime
    WeatherEngine.VEIL_K, SceneGrade.ground = veilWas, groundWas
    _G.gameSettings = gsWas
    print("[ok] " .. love.filesystem.getSaveDirectory() .. "/" .. dir)
    return true
end

return M
