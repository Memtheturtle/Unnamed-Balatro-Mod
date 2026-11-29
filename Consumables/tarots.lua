-- Grammy Consumable
    local has_albums_mod = love.filesystem.getInfo("mods/Albums", "directory") ~= nil

    local ALBUM_NAMES = { 'ok_comupter', 'kid_a', 'amnesiac', 'httt', 'in_rainbows', 'tkol',
        'amsp', 'sour', 'guts', 'yspsfagsil', 'u', '( )', 'currents', 'brat', 'the_wall', 'metallica',
        'use_your_illusion_1', 'getting_killed', 'punisher', 'the_record', 'lost_weekend' }

    local ALBUMS_MOD_PREFIX = 'c_albums_'
    local GCBM_PREFIX = 'c_gcbm_'

    local function build_album_pool()
        local prefixes = has_albums_mod
            and { ALBUMS_MOD_PREFIX, GCBM_PREFIX }
            or { GCBM_PREFIX, ALBUMS_MOD_PREFIX }

        for _, prefix in ipairs(prefixes) do
            local pool = {}
            for _, name in ipairs(ALBUM_NAMES) do
                local key = prefix .. name
                if G.P_CENTERS[key] then pool[#pool + 1] = key end
            end
            if #pool > 0 then return pool end
        end
        return {}
    end

SMODS.Atlas{
    key = 'Tarots',
    path = 'Tarots.png',
    px = 71,
    py = 95
}

SMODS.Sound({
    key = "me_and_the_birds",
    path = "me_and_the_birds.mp3",
})

SMODS.Consumable{
    key = 'grammy',
    set = 'Tarot',
    atlas = 'Tarots',
    pos = {x = 9, y = 0},
    loc_txt = {
        name = 'Grammy',
        text = {
            'Spawns 1 {C:attention}Album{} consumable',
            'that has been nominated for a {C:attention}Grammy{}'
        }
    },
    loc_vars = function(self,info_queue,center)
        return {vars = {G.GAME.probabilities.normal}} 
    end,
    can_use = function(self, card)
        if #build_album_pool() == 0 then return false end
        return #G.consumeables.cards < G.consumeables.config.card_limit
            or card.area == G.consumeables
    end,
    use = function(self, card, area, copier)
        local pool = build_album_pool()
        if #pool == 0 then return end
        local key = pseudorandom_element(pool, pseudoseed('gcbm_album_spawn'))

        G.E_MANAGER:add_event(Event({
            trigger = 'after',
            delay = 0.4,
            func = function()
                play_sound('timpani')
                SMODS.add_card({
                    key = key,
                    area = G.consumeables,
                })
                card:juice_up(0.3, 0.5)
                return true
            end
        }))
        delay(0.6)
    end,
    in_pool = function(self)
        return true
    end,
}

SMODS.Consumable{
    key = 'men',
    set = 'Tarot',
    atlas = 'Tarots',
    pos = {x = 9, y = 0},
    loc_txt = {
        name = 'Anime Men',
        text = {
            '{C:green}#1# in 10{} chance to spawn a Positive {C:attention}Soul{} card'
        }
    },
    loc_vars = function(self,info_queue,center)
        return {vars = {G.GAME.probabilities.normal}} 
    end,
    can_use = function(self,card)
       return true
    end,
    use = function(self,card,area,copier)
        if pseudorandom('men') < G.GAME.probabilities.normal / 10 then
            SMODS.add_card({ set = "Tarot", key = 'c_soul', area = G.consumeables})
        end
    end,
    in_pool = function(self)
        return true
    end,
}

SMODS.Consumable {
    key = "sisyphus",
    set = 'Tarot',
    atlas = 'Tarots',
    pos = {x = 9, y = 0},
    loc_txt = {
        name = "The Sisyphus",
        text = {
            'Sets your chips to {C:attention}99%{} of',
            'the needed chips to win the blind,',
            'then discards all but {C:attention}1{} card',
        }
    },
    can_use = function(self, card)
        return not not (G.GAME and G.GAME.blind and G.GAME.blind.chips
            and G.hand and G.hand.cards and #G.hand.cards > 0)
    end,
    use = function(self, card, area, copier)
        play_sound('gcbm_me_and_the_birds')
        local target = math.floor(G.GAME.blind.chips * 0.99)

        G.E_MANAGER:add_event(Event({
            func = function()
                play_sound('tarot2', 0.76, 0.4)
                card:juice_up(0.3, 0.5)
                G.GAME.chips = target
                if G.hand_text_area and G.hand_text_area.game_chips then
                    G.hand_text_area.game_chips:update_text()
                end
                return true
            end
        }))

        G.E_MANAGER:add_event(Event({
            trigger = 'after',
            delay = 0.3,
            func = function()
                if G.hand and #G.hand.cards > 1 then
                    local keep = pseudorandom_element(G.hand.cards, pseudoseed('cmd_help'))
                    local old_limit = G.hand.config.highlighted_limit
                    G.hand.config.highlighted_limit = #G.hand.cards
                    G.hand:unhighlight_all()
                    for _, c in ipairs(G.hand.cards) do
                        if c ~= keep then
                            G.hand:add_to_highlighted(c, true)
                        end
                    end
                    G.FUNCS.discard_cards_from_highlighted(nil, true)
                    G.hand.config.highlighted_limit = old_limit
                end
                return true
            end
        }))
    end,
    in_pool = function(self)
        return true
    end,
}

SMODS.Consumable{
    key = 'women',
    set = 'Tarot',
    atlas = 'Tarots',
    pos = {x = 9, y = 0},
    loc_txt = {
        name = 'Anime Women',
        text = {
            '{C:green}#1# in 10{} chance to spawn a Negative {C:attention}Soul{} card'
        }
    },
    loc_vars = function(self,info_queue,center)
        return {vars = {G.GAME.probabilities.normal}} 
    end,
    can_use = function(self,card)
       return true
    end,
    use = function(self,card,area,copier)
        if pseudorandom('women') < G.GAME.probabilities.normal / 10 then
            SMODS.add_card({ set = "Tarot", key = 'c_soul', area = G.consumeables, edition = 'e_negative'})
        end
    end,
    in_pool = function(self)
        return true
    end,
}