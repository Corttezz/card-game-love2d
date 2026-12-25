local TK = require("tools.testkit")
local M = {}

local W, H = 1280, 720
local DT = 1 / 30
local GATE = 0.18

function M.run()
    local t = TK.new("castle_arrival")
    local WorldRoad = require("src.ui.WorldRoad")
    if not WorldRoad.landmarkGlow then
        t:truthy("PULADO: cena V2 desligada por CENA_V2=0", true)
        return t:done()
    end
    if os.getenv("ARRIVE_OFF") then WorldRoad.ARRIVE = nil end
    local LE = require("engine.LightEngine")
    LE.setEnabled(true)
    local shots = os.getenv("ARRIVE_SHOTS")
    local floors = require("src.systems.MapManager").FLOORS_PER_ACT
    local dims = { love.graphics.getWidth, love.graphics.getHeight, love.graphics.getDimensions }
    love.graphics.getWidth = function() return W end
    love.graphics.getHeight = function() return H end
    love.graphics.getDimensions = function() return W, H end
    local cv = love.graphics.newCanvas(W, H)
    local a0, a1 = (os.getenv("ARRIVE_ACTS") or "1-6"):match("(%d)-(%d)")
    local function draw(act, name)
        love.graphics.setCanvas(cv)
        love.graphics.clear(0, 0, 0, 1)
        love.graphics.origin()
        WorldRoad.draw(0, 0, W, H, act)
        WorldRoad.drawLightComposite(0, 0, W, H)
        love.graphics.setCanvas()
        if shots and name then
            cv:newImageData():encode("png", ("fork_ideias/%s_%d_%s.png"):format(shots, act, name))
        end
    end
    local ok, err = pcall(function()
        for act = tonumber(a0), tonumber(a1) do
            WorldRoad.restoreProgress(act, 6)
            WorldRoad.setTimeOfDay(0.8, true)
            for _ = 1, 5 do WorldRoad.update(DT) end
            draw(act)
            t:eq(("ato %d: meio do ato nao muda"):format(act), WorldRoad.arriveK(), 0)
            WorldRoad.restoreProgress(act, floors - 1)
            for _ = 1, 20 do WorldRoad.update(DT) end
            draw(act, "a")
            local done = false
            WorldRoad.planStop(WorldRoad._camZ + 30, false, true)
            local LUM = require("engine.LuminaireEngine")
            local function posts(fn)
                for _, p in ipairs(WorldRoad._props) do
                    local d = not p.ghost and not p.forkHide and LUM.def(p.bid, p.kind)
                    if d and d.roadside then fn(p, p.z - WorldRoad._camZ) end
                end
            end
            local seen, born = {}, 0
            local crest = 26
            posts(function(p, rel) if rel < crest then seen[p] = true end end)
            local function count()
                posts(function(p, rel)
                    if rel < crest and not seen[p] then seen[p], born = true, born + 1 end
                end)
            end
            WorldRoad.travel({ distance = 10, duration = 2, gate = true, onComplete = function() done = true end })
            for _ = 1, 200 do
                WorldRoad.update(DT)
                count()
                if done then break end
            end
            done = false
            WorldRoad.travel({ gate = true, onComplete = function() done = true end })
            local lastR, lastF, back, jump, mid = nil, nil, 0, 0, false
            for i = 1, 600 do
                WorldRoad.update(DT)
                count()
                if i % 6 == 0 then draw(act) end
                local g = WorldRoad.domeGeom(0, 0, W, H)
                local drop, far = g.crestYAt(0) - g.crestApexY, WorldRoad.roadK(0)
                if lastR then
                    if drop > lastR + 0.01 or far < lastF - 0.0001 then back = back + 1 end
                    jump = math.max(jump, lastR - drop)
                end
                lastR, lastF = drop, far
                if not mid and WorldRoad.arriveK() > 0.9 then
                    mid = true
                    draw(act, "b")
                end
                if done then break end
            end
            t:truthy(("ato %d: viagem chega"):format(act), done)
            draw(act, "c")
            local g = WorldRoad.domeGeom(0, 0, W, H)
            local ct = WorldRoad._castleTop
            local road = 2 * 0.15 * W * WorldRoad.roadK(0) * WorldRoad.roadVis()
            local drop = g.crestYAt(ct.cx - ct.w / 2) - g.crestApexY
            t:truthy(("ato %d: estrada chega larga no portao (%.0f px, portao %.0f)"):format(act, road, ct.w * GATE),
                road >= ct.w * GATE)
            t:truthy(("ato %d: chao plano no pe do castelo (%.1f px)"):format(act, drop), drop <= H * 0.012)
            t:eq(("ato %d: abre sem recuar"):format(act), back, 0)
            t:truthy(("ato %d: aplaina sem salto (%.2f px por quadro)"):format(act, jump), jump < 2.5)
            local over = 0
            for _, p in ipairs(WorldRoad._props) do
                local d = not p.ghost and not p.forkHide and LUM.def(p.bid, p.kind)
                local rel = p.z - WorldRoad._camZ
                if d and d.roadside and rel > 4 and rel < 26 then
                    local box = WorldRoad.postBox(p.bid, p.kind, p.side, p.z, WorldRoad._camZ, g, W)
                    if box and box.x1 < ct.cx + ct.w * GATE / 2 and box.x2 > ct.cx - ct.w * GATE / 2 then over = over + 1 end
                end
            end
            t:eq(("ato %d: nenhum poste nasce no percurso ate a porta"):format(act), born, 0)
            t:eq(("ato %d: nenhum poste na frente da porta"):format(act), over, 0)
            WorldRoad.enterCastle({})
            for _ = 1, 38 do WorldRoad.update(DT) end
            draw(act, "d")
        end
    end)
    love.graphics.setCanvas()
    love.graphics.getWidth, love.graphics.getHeight, love.graphics.getDimensions = dims[1], dims[2], dims[3]
    LE.setEnabled(nil)
    WorldRoad.resetRun()
    cv:release()
    t:truthy("fluxo rodou " .. tostring(err), ok)
    return t:done()
end

return M
