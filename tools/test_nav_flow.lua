local M = {}

local pass, fail = 0, 0
local function check(name, cond)
    if cond then pass = pass + 1; print("  [ok] " .. name)
    else fail = fail + 1; print("  [FAIL] " .. name) end
end

local NavCursor = require("src.ui.NavCursor")
local function state() return _G.getCurrentState and _G.getCurrentState() end

local function sleep(secs)
    local t = 0
    while t < secs do t = t + (coroutine.yield() or 0) end
end
local function frames(n)
    n = n or 1
    local t = 0
    for _ = 1, n do t = t + (coroutine.yield() or 0) end
    if n >= 10 then sleep(n / 60 - t) end
end

local function snap(name)
    if not os.getenv("NAV_SHOTS") then return end
    sleep(1.2)
    local file = ("nav_%s_%dx%d.png"):format(name, love.graphics.getWidth(), love.graphics.getHeight())
    love.graphics.captureScreenshot(function(img)
        img:encode("png", file)
        print("    [shot] " .. file)
    end)
    frames(2)
end
local function key(k) love.keypressed(k); frames(2) end
local function pad(b) love.gamepadpressed(nil, b); frames(2) end

local function waitFor(pred, maxFrames, label)
    local n, t, limit = 0, 0, maxFrames or 600
    while n < limit or t < limit / 60 do
        if pred() then return true end
        t = t + (coroutine.yield() or 0)
        n = n + 1
    end
    print("    (timeout esperando: " .. tostring(label) .. ", estado=" .. tostring(state()) .. ")")
    return false
end

local function focusOnScreen()
    local t = NavCursor.focused()
    if not t then return true end
    local W, H = love.graphics.getWidth(), love.graphics.getHeight()
    return t.x >= 0 and t.y >= 0 and t.x + t.w <= W + 1 and t.y + t.h <= H + 1
end
local offscreen = 0
local function noteFocus()
    if NavCursor.isActive() and not focusOnScreen() then offscreen = offscreen + 1 end
end

local function navigateTo(match, label, useKeys)
    local press = useKeys == false and function(d) pad("dp" .. d) end or key
    if not NavCursor.isActive() then press("down") end
    local used = {}
    for _ = 1, 60 do
        noteFocus()
        local f = NavCursor.focused()
        if f and match(f) then return true end
        local goal
        for _, t in ipairs(NavCursor._targets()) do
            if match(t) then goal = t break end
        end
        if not goal or not f then frames(2) else
            local fx, fy = f.x + f.w / 2, f.y + f.h / 2
            local gx, gy = goal.x + goal.w / 2, goal.y + goal.h / 2
            local dx, dy = gx - fx, gy - fy
            local v, h = dy > 0 and "down" or "up", dx > 0 and "right" or "left"
            local order = math.abs(dy) > math.abs(dx) * 0.6 and { v, h } or { h, v }
            order[3], order[4] = v == "down" and "up" or "down", h == "right" and "left" or "right"
            local dir = order[1]
            for _, d in ipairs(order) do
                local id = tostring(f.key) .. d
                if (used[id] or 0) <= (used[tostring(f.key) .. dir] or 0) - 1 then dir = d end
            end
            local id = tostring(f.key) .. dir
            used[id] = (used[id] or 0) + 1
            press(dir)
        end
    end
    print("    (não alcancei: " .. tostring(label) .. ")")
    return false
end

local function isButtonText(text)
    return function(t) return type(t.key) == "table" and t.key.text == text end
end
local function isKey(prefix)
    return function(t) return type(t.key) == "string" and t.key:sub(1, #prefix) == prefix end
end

function M.script()
    local I18n = require("src.i18n.I18n")
    print("---- fluxo de run só por teclado/pad ----")
    frames(10)
    waitFor(function()
        if state() == "boot" then love.keypressed("return") end
        return state() == "menu"
    end, 600, "menu")
    frames(150)
    check("menu alcançado", state() == "menu")

    local playLabel = I18n.t("menu.play")
    check("menu: setas chegam no Jogar", navigateTo(isButtonText(playLabel), "Jogar"))
    snap("menu")
    key("return")
    frames(30)
    if require("src.ui.ConfirmDialog").isVisible() then key("left"); key("return"); frames(10) end
    waitFor(function() return state() == "classSelection" end, 300, "classSelection")
    check("classe: tela aberta pelo teclado", state() == "classSelection")
    frames(60)

    local ok = navigateTo(function(t)
        local b = type(t.key) == "table" and t.key
        return b and b.text == "" and b.width > 150
    end, "painel de classe", false)
    check("classe: D-pad chega num painel", ok)
    snap("class")
    pad("a")
    waitFor(function() return state() == "playing" end, 600, "playing")
    check("batalha: A no painel começa a run", state() == "playing")

    local GS = require("src.scenes.GameplayScene")
    local game = GS.getGame()
    frames(240)
    local HandDeal = require("src.ui.HandDeal")
    waitFor(function() return game.turn == "player" and #game.hand > 0
        and not game.combatAnimationSystem:isBlocking()
        and not HandDeal.hidesHand() and not HandDeal.hidesUI()
        and GS.isQuiet() end, 1800, "turno do jogador")
    frames(60)
    game.enemy.health = 1
    game.enemy.armor = 0
    pad("rightshoulder")
    for _ = 1, 6 do
        local c = NavCursor.focused()
        if c and type(c.key) == "table" and c.key.type == "attack" then break end
        pad("rightshoulder")
    end
    local f = NavCursor.focused()
    check("batalha: RB foca uma carta da mão", f and f.group == "hand")
    local card = f and f.key
    local handBefore = #game.hand
    snap("battle_hand")
    pad("a")
    snap("battle_selected")
    pad("a"); pad("a")
    check("batalha: A seleciona a carta focada", card and game:isCardSelected(card))
    noteFocus()
    waitFor(function() return not game.combatAnimationSystem:isBlocking() end, 300, "jogar liberado")
    pad("y")
    frames(5)
    check("batalha: Y joga as cartas (mão " .. handBefore .. " → " .. #game.hand .. ")",
        #game.hand < handBefore)
    waitFor(function() return state() ~= "playing" end, 3000, "fim da batalha")
    check("batalha: vitória leva adiante (" .. tostring(state()) .. ")",
        state() == "roundEval" or state() == "cardReward")

    for i = 1, 30 do
        if state() ~= "roundEval" then break end
        key("return"); frames(20)
    end
    waitFor(function() return state() == "cardReward" end, 600, "espólio")
    check("espólio aberto pelo teclado", state() == "cardReward")
    frames(90)

    local MapManager = require("src.systems.MapManager")
    local realGen = MapManager.choicesFrom
    local forced = { "shop", "rest", "event" }
    local idx = 1
    MapManager.choicesFrom = function(...)
        local nodes = realGen(...)
        local want = forced[idx]
        if want and nodes then
            for _, n in ipairs(nodes) do n.type = want end
        end
        return nodes
    end

    ok = navigateTo(function(t) return type(t.key) == "table" and t.key.shopOffer ~= nil end, "carta do espólio")
    check("espólio: setas chegam numa carta", ok)
    key("return"); frames(20)
    local takeOk = navigateTo(function(t)
        return type(t.key) == "table" and t.key.text and t.key.text ~= ""
            and t.key.text ~= I18n.t("reward.skip", nil, "?") and t.key.onClick ~= nil
            and t.key.y and t.key.y > 0 and t.key.width and t.key.width < 400
    end, "botão de pegar")
    if takeOk then key("return") end
    waitFor(function() return state() == "mapSelection" end, 600, "encruzilhada")
    check("espólio resolvido → encruzilhada", state() == "mapSelection")
    frames(120)

    local function chooseFork(label)
        ok = navigateTo(function(t)
            return type(t.key) == "string" and t.key:find("^fork:%d") ~= nil
        end, label)
        check("encruzilhada: setas chegam num marco (" .. label .. ")", ok)
        snap("fork_" .. label)
        idx = idx + 1
        key("return")
    end

    chooseFork("loja")
    waitFor(function() return state() == "cardReward" end, 900, "loja")
    check("loja aberta pela encruzilhada", state() == "cardReward")
    frames(120)
    snap("shop_open")
    local gold0 = game.economySystem.currentGold
    game.economySystem.currentGold = 999
    ok = navigateTo(function(t) return type(t.key) == "table" and t.key.shopOffer ~= nil end, "carta da loja")
    check("loja: setas chegam numa carta", ok)
    snap("shop_card")
    key("return"); frames(20)
    local deckBefore = #(game.runManager.currentRun.currentDeck or {})
    local buy = navigateTo(function(t)
        local b = type(t.key) == "table" and t.key
        return b and b.text and b.text:find("%$") and b.width and b.width < 400
            and b.text:upper() == b.text
    end, "comprar")
    if buy then key("return") end
    frames(40)
    check("loja: compra pelo teclado (deck " .. deckBefore .. " → "
        .. #(game.runManager.currentRun.currentDeck or {}) .. ")",
        #(game.runManager.currentRun.currentDeck or {}) > deckBefore)
    game.economySystem.currentGold = gold0
    local cont = navigateTo(function(t)
        local b = type(t.key) == "table" and t.key
        return b and b.text and b.text:find("%(%+%$")
    end, "continuar")
    if cont then key("return") end
    waitFor(function() return state() == "mapSelection" end, 600, "encruzilhada 2")
    check("loja → encruzilhada", state() == "mapSelection")
    frames(120)

    chooseFork("descanso")
    waitFor(function() return state() == "rest" end, 900, "descanso")
    check("descanso aberto", state() == "rest")
    frames(60)
    pad("dpdown")
    ok = navigateTo(function(t) return type(t.key) == "table" and t.key.variant == "invisible" end,
        "cartão do descanso", false)
    check("descanso: D-pad chega numa escolha", ok)
    snap("rest")
    pad("a")
    for _ = 1, 8 do
        if waitFor(function() return state() ~= "rest" end, 90, "sair do descanso") then break end
        local t = NavCursor.focused()
        print("      descanso: foco em " .. tostring(t and (type(t.key) == "table" and t.key.text or t.key)))
        pad("a")
    end
    waitFor(function() return state() == "mapSelection" end, 900, "encruzilhada 3")
    check("descanso → encruzilhada", state() == "mapSelection")
    frames(120)

    chooseFork("evento")
    waitFor(function() return state() == "event" end, 900, "evento")
    check("evento aberto", state() == "event")
    frames(60)
    ok = navigateTo(function(t) return type(t.key) == "table" and t.key.text and t.key.text ~= "" end,
        "opção do evento")
    check("evento: setas chegam numa opção", ok)
    snap("event")
    for _ = 1, 6 do
        if state() ~= "event" then break end
        key("return"); frames(30)
        if state() == "event" then
            navigateTo(function(t) return type(t.key) == "table" and t.key.text and t.key.text ~= "" end, "botão do evento")
        end
    end
    waitFor(function() return state() ~= "event" end, 600, "saída do evento")
    check("evento resolvido pelo teclado (" .. tostring(state()) .. ")", state() ~= "event")
    MapManager.choicesFrom = realGen

    frames(60)
    pad("start")
    local IF = require("src.ui.InputFocus")
    check("START abre a pausa", IF.activeName() == "pause")
    pad("dpdown"); pad("a")
    check("pausa: D-pad + A abre as configurações", IF.activeName() == "settings")
    pad("b")
    check("B volta pra pausa", IF.activeName() == "pause")
    pad("b")
    check("B fecha a pausa", IF.activeName() ~= "pause")

    M.finish()
end

function M.finish()
    check("o foco nunca saiu da tela (" .. offscreen .. " quadros fora)", offscreen == 0)
    print(("  TOTAL: %d pass / %d fail"):format(pass, fail))
    love.event.quit(fail == 0 and 0 or 1)
end

M.frames, M.sleep, M.key, M.pad = frames, sleep, key, pad
M.waitFor, M.navigateTo, M.check, M.snap = waitFor, navigateTo, check, snap
M.isButtonText, M.isKey, M.state = isButtonText, isKey, state

function M.start()
    local W, H = tonumber(os.getenv("NAV_W")), tonumber(os.getenv("NAV_H"))
    if W and H then love.window.setMode(W, H, { resizable = true }) ; if love.resize then love.resize(W, H) end end
    local script = os.getenv("NAV_PART") == "2" and require("tools.test_nav_flow2").script or M.script
    local co = coroutine.create(script)
    local self = {}
    function self.step(dt)
        if coroutine.status(co) == "dead" then return end
        noteFocus()
        local ok, err = coroutine.resume(co, dt)
        if not ok then
            print("  ERRO no fluxo: " .. tostring(err))
            print(debug.traceback(co))
            love.event.quit(1)
        end
    end
    return self
end

return M
