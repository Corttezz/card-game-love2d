local M = {}

local HAND = { "warrior_strike", "warrior_defend", "warrior_shield_slam", "warrior_strike", "warrior_iron_wave" }
local REST = {
    "warrior_strike", "warrior_defend", "warrior_bash", "warrior_quick_strike",
    "warrior_twin_strike", "warrior_kite_guard", "warrior_war_cry", "warrior_defend",
    "warrior_heavy_blade", "warrior_taunt", "warrior_inflame", "warrior_flame_barrier",
    "warrior_plate_mail", "warrior_seeing_red", "warrior_colossus_blow", "warrior_bastion",
    "warrior_battle_orders", "warrior_spot_weakness", "warrior_immolate", "warrior_juggernaut",
    "warrior_power_through", "warrior_second_wind", "warrior_demon_form", "warrior_feed",
}

function M.on() return os.getenv("STORE_DECK") == "1" end

function M.ids(act)
    local ids = {}
    for _, id in ipairs(HAND) do ids[#ids + 1] = id end
    for i = 1, math.min(#REST, 4 + 4 * ((act or 1) - 1)) do ids[#ids + 1] = REST[i] end
    return ids
end

local function build(game, act)
    game.runManager.currentRun.currentDeck = M.ids(act)
    return game.runManager:buildPlayableDeck()
end

local function report(game, tag)
    print(("[store_deck] %s compra=%d mao=%d descarte=%d run=%d"):format(tag, #game.deck,
        #game.hand, #game.discard, #game.runManager.currentRun.currentDeck))
end

function M.deal(game, act)
    if not M.on() then return end
    game.hand, game.discard, game.selectedCards = {}, {}, {}
    game.deck = build(game, act)
    for i = 1, #HAND do game:drawCard((i - 1) * 0.08) end
    report(game, "mao nova")
end

function M.aroundHand(game, act)
    if not M.on() then return end
    local was = game.runManager.currentRun.currentDeck
    local inHand = {}
    for _, c in ipairs(game.hand) do inHand[c.id] = (inHand[c.id] or 0) + 1 end
    local rest = {}
    for _, c in ipairs(build(game, act)) do
        if (inHand[c.id] or 0) > 0 then inHand[c.id] = inHand[c.id] - 1
        else rest[#rest + 1] = c end
    end
    for id, n in pairs(inHand) do
        if n > 0 then
            game.runManager.currentRun.currentDeck = was
            print("[store_deck] mao de outra cena, baralho mantido: " .. id)
            return
        end
    end
    game.deck, game.discard = rest, {}
    report(game, "mao da cena")
end

function M.during(game, act, fn)
    if not M.on() then return fn() end
    local r = game.runManager.currentRun
    local was = { game.deck, game.hand, game.discard, r.currentDeck }
    local cards = build(game, act)
    local hand = {}
    for i = 1, #HAND do hand[i] = table.remove(cards, 1) end
    game.deck, game.hand, game.discard = cards, hand, {}
    report(game, "so no quadro")
    fn()
    game.deck, game.hand, game.discard, r.currentDeck = was[1], was[2], was[3], was[4]
end

return M
