local M = {}

M.VW, M.VH, M.C, M.N = 1920, 1080, 900, 4
local DT = 1 / 30

function M.run(arg)
    require("src.i18n.I18n").init()
    require("src.ui.PixelCanvas").enableNearest()
    require("src.systems.ScreenShake").install()
    local Entradas = require("tools.entradas")
    local Scene = require("src.scenes.GameplayScene")
    local WR = require("src.ui.WorldRoad")
    local EE = require("src.ui.EnemyEntrance")
    local gw, gh, gd = love.graphics.getWidth, love.graphics.getHeight, love.graphics.getDimensions
    love.graphics.getWidth = function() return M.VW end
    love.graphics.getHeight = function() return M.VH end
    love.graphics.getDimensions = function() return M.VW, M.VH end
    love.window.setVSync(0)
    local tod = tonumber(os.getenv("ENTRADAS_TOD") or "")
    if tod then
        local set = WR.setTimeOfDay
        WR.setTimeOfDay = function(_, instant) return set(tod, instant) end
    end
    local from = tonumber(os.getenv("PERTO_DE") or "0.55")
    local cv = love.graphics.newCanvas(M.VW, M.VH)
    love.filesystem.createDirectory("entrada_perto")
    local okAll = true
    local BL = require("engine.BodyLight")
    local contact, peak = BL.contact, { h = -1 }
    if os.getenv("PERTO_ALTO") then
        M.N = 2
        BL.contact = function(o)
            local r = contact(o)
            if o.groundY and o.height then
                local tall = (o.ih - (o.pad or 0)) * o.s
                peak.now, peak.k = o.height, o.height / tall
                peak.x, peak.y, peak.perched = o.x + o.iw * o.s / 2, o.groundY, o.perched
                peak.scene = WR.isTraveling() and "chegada" or "luta"
                if not o.perched and o.height > tall * 0.06 and o.touch > 0 then peak.bad = (peak.bad or 0) + 1 end
            elseif not o.groundY then
                peak.nochao = (peak.nochao or 0) + 1
            end
            return r
        end
    end
    local seen = {}
    for id in tostring(arg):gmatch("[%w_]+") do
        local entry
        seen[id] = (seen[id] or 0) + 1
        for _, r in ipairs(Entradas.roster()) do if r.id == id then entry = r end end
        local ok, err = pcall(function()
            local ctx = Entradas.mount(entry, { dt = DT })
            Entradas.startEntrance(ctx, DT)
            local info = EE.info()
            local total = info and info.total or WR.TRAVEL_DURATION
            local sheet = love.image.newImageData(M.C * math.max(2, M.N / 2), os.getenv("PERTO_ALTO") and M.C or M.C * 2)
            local n, t, foot = 0, 0, { x = M.VW / 2, y = M.VH * 0.6 }
            if os.getenv("PERTO_ALTO") then
                peak = { h = -1 }
                local best, fight
                while t < total + 1.2 do
                    Scene.update(DT)
                    if _G.EventManager then _G.EventManager.update(DT) end
                    t = t + DT
                    peak.now = nil
                    love.graphics.setCanvas(cv)
                    love.graphics.clear(0, 0, 0, 1)
                    Scene.draw()
                    love.graphics.setCanvas()
                    local last = t >= total + 1.0 and not fight
                    if peak.now and ((peak.scene == "chegada" and peak.k > peak.h + 0.03 and peak.k < 0.75) or last) then
                        if peak.scene == "chegada" then peak.h = peak.k end
                        local d = cv:newImageData()
                        local x0 = math.max(0, math.min(M.VW - M.C, math.floor(peak.x - M.C / 2)))
                        local y0 = math.max(0, math.min(M.VH - M.C, math.floor(peak.y - M.C * 0.80)))
                        sheet:paste(d, last and M.C or 0, 0, x0, y0, M.C, M.C)
                        d:release()
                        if last then fight = true end
                    end
                end
                love.filesystem.append("entrada_perto/alto.txt", ("%s ato%d altura %.2f contato_no_ar %d sem_chao %d\n"):format(id, entry.act, math.max(0, peak.h), peak.bad or 0, peak.nochao or 0))
                n = M.N
            end
            while n < M.N and t < total + 3 do
                Scene.update(DT)
                if _G.EventManager then _G.EventManager.update(DT) end
                t = t + DT
                local at = (from + ((tonumber(os.getenv("PERTO_ATE") or "1.03")) - from) * n / (M.N - 1)) * total
                if t >= at then
                    love.graphics.setCanvas(cv)
                    love.graphics.clear(0, 0, 0, 1)
                    Scene.draw()
                    love.graphics.setCanvas()
                    local S = EE.state()
                    if S and S.footX then foot.x, foot.y = S.footX, S.footY end
                    local d = cv:newImageData()
                    local x0 = math.max(0, math.min(M.VW - M.C, math.floor(foot.x - M.C / 2)))
                    local y0 = math.max(0, math.min(M.VH - M.C, math.floor(foot.y - M.C * 0.74)))
                    sheet:paste(d, (n % (M.N / 2)) * M.C, math.floor(n / (M.N / 2)) * M.C, x0, y0, M.C, M.C)
                    d:release()
                    n = n + 1
                else
                    love.graphics.setCanvas(cv)
                    Scene.draw()
                    love.graphics.setCanvas()
                end
            end
            sheet:encode("png", "entrada_perto/" .. id .. seen[id] .. ".png")
        end)
        if not ok then
            okAll = false
            require("src.core.Debug").warn("[entrada_perto] " .. id .. ": " .. tostring(err))
            io.stderr:write(id .. ": " .. tostring(err) .. "\n")
        end
    end
    love.graphics.getWidth, love.graphics.getHeight, love.graphics.getDimensions = gw, gh, gd
    return okAll
end

return M
