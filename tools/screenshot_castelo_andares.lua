local M = {}

local W, H, TOP = 1920, 1080, 80
M.ACTS = { 1, 2, 3, 4, 5, 6 }
M.FLOORS = { 1, 3, 6, 9, 11, 12 }

local function patchDims(w, h)
    local o = { love.graphics.getWidth, love.graphics.getHeight, love.graphics.getDimensions }
    love.graphics.getWidth = function() return w end
    love.graphics.getHeight = function() return h end
    love.graphics.getDimensions = function() return w, h end
    return function()
        love.graphics.getWidth, love.graphics.getHeight, love.graphics.getDimensions = o[1], o[2], o[3]
    end
end

function M.run(arg)
    local label = tostring(arg or os.getenv("SHOT_LABEL") or "depois")
    require("src.ui.PixelCanvas").enableNearest()
    local WorldRoad = require("src.ui.WorldRoad")
    local MapManager = require("src.systems.MapManager")
    local realTime = love.timer.getTime
    love.timer.getTime = function() return 100 end
    local dir = "castelo_andares/" .. label
    love.filesystem.createDirectory(dir)
    local restore = patchDims(W, H)
    local cv = love.graphics.newCanvas(W, H)
    local cols, sw, sh = 3, W / 4, H / 4
    local sheet = love.graphics.newCanvas(sw * cols, sh * math.ceil(#M.FLOORS / cols))
    local font = love.graphics.newFont(14)
    for _, act in ipairs(M.ACTS) do
        love.graphics.setCanvas(sheet)
        love.graphics.clear(0, 0, 0, 1)
        love.graphics.setCanvas()
        local line = {}
        for i, fl in ipairs(M.FLOORS) do
            WorldRoad.clearCache()
            WorldRoad.restoreProgress(act, fl)
            WorldRoad._blend, WorldRoad._prevBiomeIndex, WorldRoad._birdTimer = nil, nil, 1e9
            for _ = 1, 3 do WorldRoad.update(1 / 30) end
            love.graphics.setCanvas(cv)
            love.graphics.clear(0, 0, 0, 1)
            WorldRoad.draw(0, TOP, W, H - TOP, act)
            WorldRoad.drawOverlays(0, TOP, W, H - TOP)
            love.graphics.setCanvas()
            local c = WorldRoad._castleTop
            line[#line + 1] = ("andar %d: largura %.0f px, progresso %.2f"):format(fl, c and c.w or 0, c and c.progress or 0)
            if act == 1 then
                cv:newImageData():encode("png", ("%s/ato%d_andar%02d.png"):format(dir, act, fl))
            end
            love.graphics.setCanvas(sheet)
            love.graphics.setColor(1, 1, 1, 1)
            local x, y = ((i - 1) % cols) * sw, math.floor((i - 1) / cols) * sh
            love.graphics.draw(cv, x, y, 0, 0.25, 0.25)
            love.graphics.setFont(font)
            love.graphics.setColor(0, 0, 0, 0.7)
            love.graphics.rectangle("fill", x + 4, y + sh - 24, 190, 20)
            love.graphics.setColor(1, 1, 0.8, 1)
            love.graphics.print(("%s  andar %d/%d"):format(label, fl, MapManager.FLOORS_PER_ACT), x + 8, y + sh - 22)
            love.graphics.setCanvas()
            collectgarbage()
        end
        sheet:newImageData():encode("png", ("%s/ato%d_folha.png"):format(dir, act))
        print(("[ok] ato %d: %s"):format(act, table.concat(line, " | ")))
        love.graphics.present()
    end
    cv:release()
    sheet:release()
    restore()
    love.timer.getTime = realTime
    print("[ok] " .. love.filesystem.getSaveDirectory() .. "/" .. dir)
    return true
end

return M
