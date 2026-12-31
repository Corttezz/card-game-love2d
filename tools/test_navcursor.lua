local TK = require("tools.testkit")

local M = {}

function M.run()
    TK.bootstrap()
    local t = TK.new("cursor de foco (teclado/pad)")
    local NC = require("src.ui.NavCursor")
    local IF = require("src.ui.InputFocus")
    local realPressed, realReleased = love.mousepressed, love.mousereleased
    local clicks = {}
    love.mousepressed = function(x, y, b) clicks[#clicks + 1] = { "p", x, y, b } end
    love.mousereleased = function(x, y, b) clicks[#clicks + 1] = { "r", x, y, b } end

    local ok, err = pcall(function()
        NC._reset()
        IF.clear()
        love.graphics.origin()
        love.graphics.setScissor()
        IF.resetLayers()
        NC.beginFrame()
        IF.push(IF.SCENE)
        NC.target("a", 100, 100, 50, 50)
        NC.target("b", 300, 100, 50, 50)
        NC.target("c", 100, 300, 50, 50)
        NC.target("d", 300, 300, 50, 50)
        NC.target("fora", -500, -500, 40, 40)
        love.graphics.setScissor(0, 0, 200, 200)
        NC.target("recortado", 250, 250, 40, 40)
        love.graphics.setScissor()
        IF.pop()
        IF.push(IF.CHROME)
        NC.target("topo", 10, 5, 40, 30)
        IF.pop()
        NC.action("y", function() clicks[#clicks + 1] = { "acao-y" } end, 400, 400, 80, 30)
        NC.beginFrame()

        local keys = {}
        for _, tg in ipairs(NC._targets()) do keys[tg.key] = true end
        t:truthy("alvo fora da tela não entra", not keys.fora)
        t:truthy("alvo recortado pelo scissor não entra", not keys.recortado)
        t:truthy("alvos da cena e do topo entram", keys.a and keys.d and keys.topo)

        t:falsy("começa no modo mouse", NC.isActive())
        NC.intent("down", "keyboard")
        t:truthy("1ª seta liga o modo foco", NC.isActive())
        t:eq("foco automático: conteúdo antes da barra do topo", NC.focusKey(), "a")
        NC.intent("right", "keyboard")
        t:eq("direita → b", NC.focusKey(), "b")
        NC.intent("down", "keyboard")
        t:eq("baixo → d", NC.focusKey(), "d")
        NC.intent("left", "keyboard")
        t:eq("esquerda → c", NC.focusKey(), "c")
        local px, py = NC.position()
        t:eq("o 'mouse' mora no centro do foco (x)", px, 125)
        t:eq("o 'mouse' mora no centro do foco (y)", py, 325)

        clicks = {}
        NC.intent("confirm", "pad")
        t:eq("A sintetiza press+release no foco", #clicks, 2)
        t:truthy("clique no centro do foco", clicks[1] and clicks[1][2] == 125 and clicks[1][3] == 325)
        clicks = {}
        NC.intent("inspect", "pad")
        t:truthy("gatilho = clique direito", clicks[1] and clicks[1][4] == 2)
        clicks = {}
        NC.intent("y", "pad")
        t:truthy("Y roda a ação publicada", clicks[1] and clicks[1][1] == "acao-y")
        t:eq("glifo de pad depois do botão do pad", NC.labelFor("y"), "Y")

        NC.intent("up", "keyboard")
        t:eq("cima → a", NC.focusKey(), "a")
        NC.intent("up", "keyboard")
        t:eq("andando pra cima chega na barra do topo", NC.focusKey(), "topo")

        local modal = { visible = true, isVisible = function(s) return s.visible end }
        IF.clear()
        IF.register("modalTeste", modal)
        t:eq("modal por cima apaga os alvos de trás", #NC._targets(), 0)
        IF.clear()

        NC.mouseMoved(500, 500)
        t:falsy("mexer o mouse desliga o modo foco", NC.isActive())
        t:eq("sem foco, o mouse é o mouse", NC.position(), nil)
        t:eq("glifo de teclado depois do teclado", (NC.intent("down", "keyboard") and NC.labelFor("confirm")), "ENTER")

        for _, dev in ipairs({ "keyboard", "pad" }) do
            NC._reset()
            IF.clear()
            local function frame(withScene)
                IF.resetLayers()
                if withScene then
                    IF.push(IF.SCENE)
                    NC.target("carta", 300, 600, 80, 120)
                    IF.pop()
                end
                IF.push(IF.CHROME)
                NC.target("ouro", 10, 5, 40, 30)
                NC.target("deck", 110, 5, 40, 30)
                IF.pop()
                NC.beginFrame()
            end
            frame(false)
            NC.intent("down", dev)
            t:eq(dev .. ": só a barra na tela, o 'mouse' fica fora dela (balão do ouro, #2154)", NC.position(), IF.OFFSCREEN)
            NC.intent("down", dev)
            t:eq(dev .. ": seta para baixo não chama a barra", NC.position(), IF.OFFSCREEN)
            frame(true)
            t:eq(dev .. ": a carta aparece e leva o foco", NC.focused().key, "carta")
            t:eq(dev .. ": 'mouse' na carta", NC.position(), 340)
            NC.intent("up", dev)
            t:eq(dev .. ": subir de propósito foca o ouro ou o vizinho da barra", NC.focused().layer, IF.CHROME)
            t:truthy(dev .. ": e o 'mouse' vai junto (balão aparece)", (NC.position()) > 0)
            NC._reset()
            frame(false)
            NC.intent("down", dev)
            NC.intent("up", dev)
            t:eq(dev .. ": só a barra, seta para cima foca o ouro", NC.focusKey(), "ouro")
            t:eq(dev .. ": e o balão aparece", NC.position(), 30)
        end

        for _, dev in ipairs({ "keyboard", "pad" }) do
            NC._reset()
            IF.clear()
            local function frame(withCard)
                IF.resetLayers()
                IF.push(IF.SCENE)
                NC.target("passiva", 200, 560, 30, 30, { quiet = true })
                if withCard then NC.target("carta", 300, 300, 80, 120) end
                IF.pop()
                IF.push(IF.CHROME)
                NC.target("ouro", 10, 5, 40, 30)
                IF.pop()
                NC.beginFrame()
            end
            frame(true)
            NC.intent("down", dev)
            t:eq(dev .. ": com a mão na tela o foco é da carta", NC.focusKey(), "carta")
            NC.intent("down", dev)
            t:eq(dev .. ": descer de propósito foca a passiva", NC.focusKey(), "passiva")
            t:eq(dev .. ": e o balão dela aparece", NC.position(), 215)
            NC._reset()
            frame(true)
            NC.intent("down", dev)
            frame(false)
            t:eq(dev .. ": a mão some e o foco não abre o balão da passiva (#2157)", NC.position(), IF.OFFSCREEN)
            frame(true)
            t:eq(dev .. ": a mão volta e leva o foco", NC.focused().key, "carta")
            frame(false)
            NC.position()
            NC.intent("down", dev)
            t:eq(dev .. ": sem mão, seta para baixo foca a passiva", NC.position(), 215)
        end

        t:truthy("telas com navegação própria não são tomadas",
            not NC.claimsInput("gameOver") and not NC.claimsInput("achievements")
            and NC.claimsInput("playing") and not NC.claimsInput("collection", true))
    end)
    if not ok then print("  ERRO: " .. tostring(err)) end
    t:truthy("nenhuma excecao", ok)
    love.mousepressed, love.mousereleased = realPressed, realReleased
    NC._reset()
    IF.clear()
    return t:done()
end

return M
