local TK = require("tools.testkit")
local M = {}

local W, H = 1280, 720
local DT = 1 / 30
local WALKERS = { "hollow_farmer", "ram_cultist", "abyss_acolyte", "rime_shaman", "mire_hag", "dullahan" }

function M.run()
    local t = TK.new("castle_glow_depth")
    local WorldRoad = require("src.ui.WorldRoad")
    if not WorldRoad.landmarkGlow then
        t:truthy("PULADO: cena V2 desligada por CENA_V2=0", true)
        return t:done()
    end
    local ER = require("src.ui.EnemyRenderer")
    local LE = require("engine.LightEngine")
    LE.setEnabled(true)
    local dims = { love.graphics.getWidth, love.graphics.getHeight, love.graphics.getDimensions }
    love.graphics.getWidth = function() return W end
    love.graphics.getHeight = function() return H end
    love.graphics.getDimensions = function() return W, H end
    local cv, mask = love.graphics.newCanvas(W, H), love.graphics.newCanvas(W, H)
    local shots = os.getenv("GLOW_SHOTS")

    local function frame(on)
        WorldRoad.castleLights = on
        for _ = 1, 2 do
            love.math.setRandomSeed(11)
            love.graphics.setCanvas(cv)
            love.graphics.clear(0, 0, 0, 1)
            love.graphics.origin()
            WorldRoad.draw(0, 0, W, H, WorldRoad._testAct)
            WorldRoad.drawLightComposite(0, 0, W, H)
            love.graphics.setCanvas()
        end
        WorldRoad.castleLights = nil
        return cv:newImageData()
    end

    local timer = love.timer.getTime
    local ok, err = pcall(function()
        for act = 1, 6 do
            WorldRoad.resetRun()
            WorldRoad.setBiome(act)
            WorldRoad._testAct = act
            WorldRoad._blend = nil
            WorldRoad._birdTimer = 1e9
            WorldRoad.setTimeOfDay(0.82, true)
            for _ = 1, 10 do WorldRoad.update(DT) end
            local enemy = { spriteId = WALKERS[act], name = WALKERS[act] }
            WorldRoad.travel({ encounter = ER.getEncounterBillboard(enemy) })
            local worst, seen, glow = 0, 0, 0
            for i = 1, 400 do
                WorldRoad.update(DT)
                local e = WorldRoad._encounter
                if not WorldRoad._travel or not e then break end
                local rel = e.z - WorldRoad._camZ
                if i % 4 == 0 and rel < 33 and rel > 12 then
                    local now = timer()
                    love.timer.getTime = function() return now end
                    local last
                    local anim = e.anim
                    if anim then
                        local real = anim.draw
                        anim.draw = function(self, x, y, s, c) last = { x, y, s } return real(self, x, y, s, c) end
                    end
                    local off, on = frame(false), frame(true)
                    if anim then anim.draw = nil end
                    love.timer.getTime = timer
                    if last then
                        local g = WorldRoad.domeGeom(0, 0, W, H)
                        love.graphics.setCanvas(mask)
                        love.graphics.clear(0, 0, 0, 0)
                        anim:draw(last[1], last[2], last[3], { 1, 1, 1, 1 })
                        love.graphics.setCanvas()
                        local m = mask:newImageData()
                        local n, sum = 0, 0
                        for y = 4, H - 5, 2 do
                            for x = math.max(4, math.floor(W / 2 - 200)), W / 2 + 200, 2 do
                                local r1, g1, b1 = on:getPixel(x, y)
                                local r0, g0, b0 = off:getPixel(x, y)
                                local d = math.max(r1 - r0, g1 - g0, b1 - b0)
                                glow = math.max(glow, d)
                                local inside = select(4, m:getPixel(x, y)) > 0.9
                                    and select(4, m:getPixel(x - 4, y)) > 0.9 and select(4, m:getPixel(x + 4, y)) > 0.9
                                    and select(4, m:getPixel(x, y - 4)) > 0.9 and select(4, m:getPixel(x, y + 4)) > 0.9
                                if inside and y < g.crestYAt(x) - 3 then n, sum = n + 1, sum + math.max(0, d) end
                            end
                        end
                        if n > 20 then
                            seen = seen + 1
                            if sum / n > worst then worst, M.at = sum / n, ("rel %.1f alpha %s"):format(rel,
                                tostring(require("src.ui.EnemyEntrance").pose(e).alpha)) end
                        end
                        if shots and (rel < 27 and rel > 24) then
                            on:encode("png", ("fork_ideias/%s_%d.png"):format(shots, act))
                        end
                        m:release()
                    end
                    off:release()
                    on:release()
                end
            end
            t:truthy(("ato %d: inimigo visto na frente do castelo (%d quadros)"):format(act, seen), seen >= 2)
            t:truthy(("ato %d: castelo brilha (%.2f)"):format(act, glow), glow > 0.05)
            t:truthy(("ato %d: brilho do castelo nao passa na frente do inimigo (%.3f %s)"):format(act, worst, tostring(M.at)), worst < 0.02)
        end
    end)
    love.timer.getTime = timer
    love.graphics.setCanvas()
    love.graphics.getWidth, love.graphics.getHeight, love.graphics.getDimensions = dims[1], dims[2], dims[3]
    LE.setEnabled(nil)
    WorldRoad.resetRun()
    cv:release()
    mask:release()
    t:truthy("fluxo rodou " .. tostring(err), ok)
    return t:done()
end

return M
