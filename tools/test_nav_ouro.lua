local M = {}

local function api() return _G.__cheatApi end
local function state() return api() and api().state() end
local function game() return api() and api().game() end

local NC, ST
local seen, seenPassive, lastLine, trace, clock = 0, 0, nil, false, 0

local function up(name)
    for _, f in ipairs({ NC.focused, NC.position, NC.move }) do
        for i = 1, 40 do
            local n, v = debug.getupvalue(f, i)
            if not n then break end
            if n == name then return v end
            if n == "current" then
                for j = 1, 40 do
                    local n2, v2 = debug.getupvalue(v, j)
                    if not n2 then break end
                    if n2 == name then return v2 end
                end
            end
        end
    end
end

local function step()
    love.timer.step()
    local dt = 1 / 30
    if love.event then
        love.event.pump()
        for name in love.event.poll() do if name == "quit" then error("quit") end end
    end
    seen, seenPassive = 0, 0
    love.update(dt)
    love.graphics.origin()
    love.graphics.clear(0, 0, 0, 1)
    love.draw()
    love.graphics.present()
    clock = clock + dt
    if trace then
        local scene, chrome = 0, 0
        for _, t in ipairs(NC._targets()) do
            if t.layer == "chrome" then chrome = chrome + 1 else scene = scene + 1 end
        end
        local k = NC.focusKey()
        local l = ("estado=%s ativo=%s foco=%s explicito=%s cena=%d barra=%d balao_ouro=%s balao_passiva=%s"):format(tostring(state()),
            tostring(NC.isActive()), type(k) == "table" and ("<" .. tostring(k.text or k.name or k.type) .. ">") or tostring(k),
            tostring(up("focusExplicit")), scene, chrome, tostring(seen > 0), tostring(seenPassive > 0))
        if l ~= lastLine then lastLine = l; print(("[trace] %6.2f %s"):format(clock, l)) end
    end
end

local function wait(secs, pred)
    local t0 = clock
    while clock - t0 < secs do
        step()
        if pred and pred() then return true end
    end
    return pred and pred() or false
end

function M.run()
    io.stdout:setvbuf("no")
    trace = os.getenv("NAVG_TRACE") == "1"
    NC, ST = require("src.ui.NavCursor"), require("src.ui.StatusTooltip")
    local CheatMode = require("src.systems.CheatMode")
    local WorldRoad = require("src.ui.WorldRoad")
    local t = require("tools.testkit").new("balão do ouro só com foco pedido (teclado e pad)")
    local show = ST.show
    ST.show = function(name, ...)
        if name == "topbar_gold" then seen = seen + 1 end
        if name == "passive_warrior" then seenPassive = seenPassive + 1 end
        return show(name, ...)
    end
    love.load({})
    CheatMode.activate({ isolate = false })
    CheatMode.panelOpen = false
    CheatMode.toggleGod()
    if _G.audioSystem then _G.audioSystem:setMasterVolume(0) end
    wait(6, function() return state() ~= "boot" end)
    love.keypressed("return", "return", false)
    wait(10, function() return state() == "menu" end)
    t:eq("menu aberto", state(), "menu")

    local press = {
        teclado = function(d) love.keypressed(d, d, false) end,
        pad = function(d) love.gamepadpressed(nil, "dp" .. d) end,
    }
    for _, dev in ipairs({ "teclado", "pad" }) do
        for a in (os.getenv("NAVG_ACTS") or "1,2,3,4,5,6"):gmatch("%d") do
            local act, tag = tonumber(a), dev .. " ato " .. a
            if api().game() and state() ~= "menu" then api().returnToMenu() wait(0.5) end
            NC.deactivate()
            api().startGame("warrior", 0)
            wait(1)
            press[dev]("down")
            t:truthy(tag .. ": foco ligado", NC.isActive())
            CheatMode.goToAct(act, true)
            local gold = { andando = 0, porta = 0, luta = 0 }
            local passive = 0
            local walked, entered = false, false
            local ready = wait(60, function()
                passive = passive + seenPassive
                if WorldRoad.isTraveling() then walked = true; gold.andando = gold.andando + seen
                elseif WorldRoad.isEntering() then entered = true; gold.porta = gold.porta + seen
                else gold.luta = gold.luta + seen end
                return walked and entered and state() == "playing" and CheatMode.combatReady(true)
            end)
            t:truthy(tag .. ": chegou na luta do chefe", ready)
            wait(3, function() gold.luta = gold.luta + seen end)
            for _, w in ipairs({ "andando", "porta", "luta" }) do
                t:eq(tag .. ": quadros com o balão do ouro, " .. w, gold[w], 0)
            end
            t:eq(tag .. ": quadros com o balão da passiva sem pedir, até a luta", passive, 0)
            for _ = 1, 12 do
                if NC.focusKey() == "topbar:topbar_gold" then break end
                local f, goal = NC.focused(), nil
                for _, x in ipairs(NC._targets()) do if x.key == "topbar:topbar_gold" then goal = x end end
                if not f or not goal then break end
                local d = f.layer ~= goal.layer and "up" or (goal.x < f.x and "left" or "right")
                press[dev](d)
                step() step()
            end
            step()
            t:truthy(tag .. ": andar até o ouro mostra o balão", NC.focusKey() == "topbar:topbar_gold" and seen > 0)
            for _ = 1, 24 do
                if NC.focusKey() == "hud:passive" then break end
                local f, goal = NC.focused(), nil
                for _, x in ipairs(NC._targets()) do if x.key == "hud:passive" then goal = x end end
                if not f or not goal then break end
                local d = f.y + f.h < goal.y and "down" or (goal.x < f.x and "left" or "right")
                press[dev](d)
                step() step()
            end
            step()
            t:truthy(tag .. ": andar até a passiva mostra o balão", NC.focusKey() == "hud:passive" and seenPassive > 0)
        end
    end
    ST.show = show
    return t:done()
end

return M
