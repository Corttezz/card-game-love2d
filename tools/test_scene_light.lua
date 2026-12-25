local TK = require("tools.testkit")
local M = {}

local W, H = 640, 480

local function render(SL, build, scene)
    local cv = love.graphics.newCanvas(W, H)
    local dims = love.graphics.getDimensions
    love.graphics.getDimensions = function() return W, H end
    love.graphics.push("all")
    love.graphics.reset()
    love.graphics.setCanvas(cv)
    love.graphics.clear(0.20, 0.24, 0.14, 1)
    SL.begin()
    SL.setDome(W / 2, 200 + 20000, 20000)
    if scene then scene() end
    build()
    SL.capture()
    SL.finish(0, 0, W, H)
    love.graphics.pop()
    love.graphics.getDimensions = dims
    local d = cv:newImageData()
    cv:release()
    return d
end

local function luma(d, x, y)
    local r, g, b = d:getPixel(x, y)
    return 0.3 * r + 0.59 * g + 0.11 * b
end

function M.run()
    local t = TK.new("scene_light")
    local SL = require("engine.SceneLight")
    local LE = require("engine.LightEngine")
    LE.setEnabled(true)
    t:truthy("shaders compilam", SL.isActive())
    local id = love.image.newImageData(40, 80)
    id:mapPixel(function() return 1, 1, 1, 1 end)
    local img = love.graphics.newImage(id)
    local warm = { 1, 0.6, 0.25 }

    local function lamp() SL.add(320, 300, 340, 160, warm, 3, 0, "poste") end
    local off = render(SL, function() end)
    local on = render(SL, lamp)
    t:truthy("sem fonte nada muda", math.abs(luma(off, 320, 345) - luma(off, 20, 460)) < 0.01)
    t:truthy("chao perto acende", luma(on, 320, 345) > luma(off, 320, 345) + 0.10)
    t:truthy("cai com a distancia", luma(on, 320, 345) > luma(on, 400, 345) + 0.02
        and luma(on, 400, 345) > luma(on, 470, 345) + 0.005)
    t:truthy("fora do alcance fica igual", math.abs(luma(on, 40, 345) - luma(off, 40, 345)) < 0.01)
    t:truthy("ceu nao acende", math.abs(luma(on, 320, 190) - luma(off, 320, 190)) < 0.01)
    local r, _, b = on:getPixel(320, 345)
    local r0, _, b0 = off:getPixel(320, 345)
    t:truthy("cor da fonte aparece", (r - r0) > (b - b0) * 1.5)

    local function sprite(x, foot)
        return function()
            love.graphics.setColor(0.2, 0.24, 0.3, 1)
            love.graphics.draw(img, x, foot, 0, 1, 1, 20, 80)
            SL.sprite(img, nil, x, foot, 0, 1, 1, 20, 80, 0)
        end
    end
    local lado = render(SL, lamp, sprite(400, 342))
    t:truthy("sprite acende do lado da fonte", luma(lado, 384, 300) > luma(lado, 416, 300) + 0.02)
    local frente = render(SL, lamp, sprite(400, 460))
    local semLuz = render(SL, function() end, sprite(400, 460))
    t:truthy("sprite bem a frente recebe menos", luma(frente, 384, 420) - luma(semLuz, 384, 420)
        < luma(lado, 384, 300) - 0.23 + 0.02)

    SL.on = false
    local desligado = render(SL, lamp)
    SL.on = true
    t:truthy("desligado nao desenha", math.abs(luma(desligado, 320, 345) - luma(off, 320, 345)) < 0.01)

    local P = require("src.data.light_points")
    for _, bid in ipairs({ "", "highlands_", "abyss_", "frost_", "marsh_", "dusk_" }) do
        for _, k in ipairs({ "rest", "shop", "event", "elite" }) do
            local key = bid .. "landmark_" .. k
            local list = P[key]
            t:truthy(key .. " tem fonte", list and #list > 0)
            for _, q in ipairs(list or {}) do
                t:truthy(key .. " dentro da arte", q[1] > 0 and q[1] < 1 and q[2] > 0 and q[2] < 1)
            end
        end
    end
    LE.setEnabled(nil)
    return t:done()
end

return M
