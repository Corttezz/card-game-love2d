local M = {}

function M.run()
    local Flow = require("tools.estrada_fluxo")
    local w, h = (os.getenv("PORTA_SIZE") or "1280x720"):match("^(%d+)x(%d+)$")
    local loc = os.getenv("TOOL_LOCALE") or "pt_BR"
    _G.TOOL_FORCE_LOCALE = loc
    Flow.boot(tonumber(w), tonumber(h))
    require("src.i18n.I18n").setLocale(loc)
    local WR = require("src.ui.WorldRoad")
    local CM = require("src.systems.CheatMode")
    local Lum = require("engine.LuminaireEngine")
    local tag = os.getenv("PORTA_TAG") or "P"
    local a0, a1 = (os.getenv("PORTA_ACTS") or "1-6"):match("(%d)-(%d)")
    local seeds = tonumber(os.getenv("PORTA_SEEDS") or "2")
    CM.rush = false
    if os.getenv("STORE_NOCHEAT") == "1" and _G.gameSettings then _G.gameSettings.screenshake = 0 end
    local function shot(name)
        love.graphics.setCanvas()
        love.graphics.origin()
        love.graphics.clear(0, 0, 0, 1)
        local cheatWas = CM.active
        if os.getenv("STORE_NOCHEAT") == "1" then CM.active = false end
        local g = _G.__cheatApi.game()
        require("src.ui.NavCursor").deactivate()
        local Mouse = require("src.ui.CursorManager")
        local mouseDraw = Mouse.draw
        if os.getenv("STORE_NOCHEAT") == "1" then Mouse.draw = function() end end
        require("tools.store_deck").during(g, g.runManager.currentRun.actNumber, love.draw)
        Mouse.draw = mouseDraw
        CM.active = cheatWas
        love.graphics.captureScreenshot(function(d)
            d:encode("png", ("fork_ideias/%s_%s.png"):format(tag, name))
        end)
        love.graphics.present()
    end
    for act = tonumber(a0), tonumber(a1) do
        for s = 1, seeds do
            WR._rng:setSeed(1000 * act + 77 * s)
            CM.goToAct(act, true)
            local closed, open = false, false
            for i = 1, 2400 do
                love.update(1 / 60)
                if i % 12 == 0 then
                    love.graphics.setCanvas()
                    love.graphics.origin()
                    love.draw()
                    love.graphics.present()
                end
                local en = WR._entry
                if en and not closed then
                    closed = true
                    shot(("%d_%d_a"):format(act, s))
                    local line = {}
                    for _, p in ipairs(WR._props) do
                        local d = Lum.def(p.bid, p.kind)
                        local rel = p.z - WR._camZ
                        if d and d.roadside and rel > -4 and rel < 36 and not p.ghost then
                            line[#line + 1] = ("%s%.1f%s"):format(p.side < 0 and "E" or "D", rel, p.forkHide and "x" or "")
                        end
                    end
                    print("porta", act, s, ("prog %.3f chegada %.2f"):format(
                        (WR._camZ - WR._segBase) / WR.SEGMENT_LEN, WR.arriveK()), table.concat(line, " "))
                end
                if en and en.phase == "door" and en.doorK > 0.8 and not open then
                    open = true
                    shot(("%d_%d_b"):format(act, s))
                    break
                end
            end
            if not open then print("porta", act, s, "nao abriu", _G.__cheatApi.state()) end
            for _ = 1, 240 do love.update(1 / 60) end
        end
    end
    Flow.shutdown()
    return true
end

return M
