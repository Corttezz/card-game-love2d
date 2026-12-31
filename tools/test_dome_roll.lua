local TK = require("tools.testkit")

local M = {}

local function diff(a, b)
    local ffi = require("ffi")
    local n, worst, sum = a:getSize(), 0, 0
    local pa, pb = ffi.cast("uint8_t*", a:getFFIPointer()), ffi.cast("uint8_t*", b:getFFIPointer())
    for i = 0, n - 1 do
        local d = math.abs(pa[i] - pb[i])
        if d > worst then worst = d end
        sum = sum + d
    end
    return sum / n, worst
end

function M.run()
    local t = TK.new("chão do domo: rolagem na placa com a luz do horizonte junto")
    _G.EventManager = _G.EventManager or require("engine.EventManager")
    _G.Event = _G.Event or require("engine.Event")
    local WorldRoad = require("src.ui.WorldRoad")
    local GroundRoll = require("engine.GroundRoll")
    local Curvature = require("engine.Curvature")
    local W, H = love.graphics.getDimensions()
    local canvas, shot = love.graphics.newCanvas(W, H), love.graphics.newCanvas(W, H)
    local real, grab = GroundRoll.draw, nil

    GroundRoll.draw = function(ds, g, x, w, camZ, img, P)
        real(ds, g, x, w, camZ, img, P)
        if not grab then return end
        local sh, target = love.graphics.getShader(), love.graphics.getCanvas()
        local function take(on, shader)
            GroundRoll.ENABLED = on
            love.graphics.setCanvas(shot)
            love.graphics.clear(0, 0, 0, 1)
            love.graphics.setShader(shader)
            real(GroundRoll.new(), g, x, w, camZ, img, P)
            love.graphics.setCanvas(target)
            love.graphics.setShader(sh)
            GroundRoll.ENABLED = true
            return shot
        end
        grab.bound = Curvature.isBound(sh)
        grab.roll = take(true, sh):newImageData()
        grab.cpu = take(false, sh):newImageData()
        grab.flat = take(true, nil):newImageData()
        grab.kept = love.graphics.getShader() == sh
        grab.done, grab = grab, nil
    end

    local ok, err = pcall(function()
        for act = 1, 6 do
            WorldRoad.clearCache()
            WorldRoad.resetRun()
            local function frame()
                WorldRoad.update(1 / 60)
                love.graphics.setCanvas(canvas)
                love.graphics.clear(0, 0, 0, 1)
                WorldRoad.draw(0, 52, W, H - 52, act)
                love.graphics.setCanvas()
            end
            for _ = 1, 3 do frame() end
            WorldRoad._camZ = WorldRoad._camZ + 0.37
            local r = {}
            grab = r
            frame()
            t:truthy("ato " .. act .. ": a luz do horizonte está ligada no chão", Curvature.active and r.bound and r.kept)
            local mean, worst = diff(r.roll, r.cpu)
            t:check(("ato %d: rolar na placa dá a mesma imagem (média %.4f, pior %d)"):format(act, mean, worst), mean < 0.25)
            local lit = diff(r.roll, r.flat)
            t:check(("ato %d: a luz do horizonte aparece no chão que rola (média %.3f)"):format(act, lit), lit > 0.5)
            local b0 = GroundRoll.builds
            for _ = 1, 5 do WorldRoad._camZ = WorldRoad._camZ + 0.2 frame() end
            t:eq("ato " .. act .. ": andar não refaz a malha do chão", GroundRoll.builds, b0)
        end
    end)
    GroundRoll.draw, GroundRoll.ENABLED = real, true
    love.graphics.setCanvas()
    love.graphics.setShader()
    t:check("cenário roda sem erro" .. (ok and "" or (": " .. tostring(err))), ok)
    WorldRoad.resetRun()
    WorldRoad.clearCache()
    return t:done()
end

return M
