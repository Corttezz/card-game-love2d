local M = {}

local IDS = { "cursed_scarecrow", "hellhound", "glacier_knight", "plague_toad", "dullahan", "storm_griffin" }
local SPOTS = { { "sem luz nova" }, { "esquerda", -1.0, -0.1, 0.25 }, { "direita", 1.0, -0.1, 0.25 }, { "cima", 0, -1.1, 0.2 },
    { "baixo", 0, 0.9, 0.5 }, { "atras", 0.5, -0.5, -0.9 }, { "frente", 0.2, -0.1, 1.1 } }

function M.run()
    local BL = require("engine.BodyLight")
    local Data = require("src.data.body_light")
    local Grade = require("engine.SceneGrade")
    local CW, CH, s = 330, 330, 2
    local cv = love.graphics.newCanvas(CW * #SPOTS, CH * #IDS)
    local hall = { sunX = 0.5, sky = { 0.6, 0.7, 1.0 }, rim = 0.30, shade = 0.90, lamp = 1.1, ground = { 0.2, 0.2, 0.2 }, bounce = 0.3 }
    local old = Data.fields
    Data.fields = hall
    BL.on = true
    Grade.begin("fields", 1, nil, 1, { 1, 1, 1 })
    love.graphics.setCanvas(cv)
    love.graphics.clear(0.36, 0.34, 0.32, 1)
    for r, id in ipairs(IDS) do
        local img = love.graphics.newImage("assets/sprites/characters/enemies/" .. id .. "/animations/idle/south/0.png")
        img:setFilter("nearest", "nearest")
        local iw, ih = img:getDimensions()
        for c, sp in ipairs(SPOTS) do
            local cx, cy = (c - 0.5) * CW, (r - 0.5) * CH
            local x, y = math.floor(cx - iw * s / 2), math.floor(cy - ih * s / 2)
            local function body(a)
                love.graphics.setColor(1, 1, 1, a)
                love.graphics.draw(img, x, y, 0, s, s)
            end
            local o = { x = x, y = y, s = s, iw = iw, ih = ih, pad = 2, img = img, fn = body }
            if sp[2] then
                local foot = y + ih * s
                BL.remember({ n = 1, { x = cx + sp[2] * 125, y = cy + sp[3] * 120, g = foot + sp[4] * 90, r = 230, back = 0, c = { 3.0, 1.9, 0.9 } } })
                BL.contact(o)
            end
            love.graphics.setColor(0.80, 0.80, 0.84, 1)
            love.graphics.draw(img, x, y, 0, s, s)
            love.graphics.setColor(1, 1, 1, 1)
            if sp[2] then
                local lx, ly = cx + sp[2] * 125, cy + sp[3] * 120
                BL.remember({ n = 1, { x = lx, y = ly, g = 0, r = 230, back = 0, c = { 3.0, 1.9, 0.9 } } })
                BL._S.prev[1].z0 = sp[4]
                BL.draw(o)
                BL._S.prev[1].z0 = nil
                love.graphics.setColor(1, 0.75, 0.35, 1)
                love.graphics.circle(sp[4] < 0 and "line" or "fill", lx, ly, 7)
                love.graphics.setColor(1, 1, 1, 1)
            end
        end
    end
    love.graphics.setCanvas()
    Data.fields = old
    love.filesystem.createDirectory("fork_ideias")
    cv:newImageData():encode("png", "fork_ideias/giro.png")
    return true
end

return M
