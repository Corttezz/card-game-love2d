local M = {}

function M.run()
    _G.EventManager = _G.EventManager or require("engine.EventManager")
    _G.Event = _G.Event or require("engine.Event")
    local I18n = require("src.i18n.I18n")
    I18n.init(); I18n.setLocale(os.getenv("CARD_LOCALE") or "en", true)
    require("src.ui.PixelCanvas").enableNearest()
    if os.getenv("CARD_NOTEXT") == "1" then
        love.graphics.print = function() end
        love.graphics.printf = function() end
    end
    local db = require("src.systems.CardDatabase"):new()
    db:loadData()
    local S = tonumber(os.getenv("CARD_SCALE")) or 1
    local dir = (os.getenv("CARD_NOTEXT") == "1") and "card_faces_notext" or "card_faces"
    love.filesystem.createDirectory(dir)
    for id in (os.getenv("CARD_IDS") or ""):gmatch("[^,]+") do
        local def = db:getCard(id)
        local inst = def and db:createCardInstance(def)
        if inst and inst.image then
            local iw, ih = inst.image:getDimensions()
            local cv = love.graphics.newCanvas(iw * S, ih * S)
            love.graphics.setCanvas(cv)
            love.graphics.clear(0, 0, 0, 0)
            love.graphics.setColor(1, 1, 1, 1)
            love.graphics.draw(inst.image, 0, 0, 0, S, S)
            love.graphics.setCanvas()
            local path = dir .. "/" .. id .. ".png"
            cv:newImageData():encode("png", path)
            print("[card] salvo " .. path .. " " .. iw * S .. "x" .. ih * S)
        else
            print("[card] FALTOU " .. id)
        end
    end
    love.event.quit()
    return true
end

return M
