local config = SMODS.current_mod.config
local mod = SMODS.current_mod
local https = require "SMODS.https"

-- Nightmare Freddy Joker

    local KEY = 'j_' .. SMODS.current_mod.prefix .. '_nightmare'

    local function set_tick_debuff(joker, state)
        if SMODS.debuff_card then
            SMODS.debuff_card(joker, state, 'nightmare')
        else
            joker:set_debuff(state)
        end
    end

    local old_evaluate_play = G.FUNCS.evaluate_play
    ---@diagnostic disable-next-line duplicate-set-field
    G.FUNCS.evaluate_play = function(...)
        local ret = old_evaluate_play(...)
        if G.jokers then
            for _, joker in ipairs(G.jokers.cards) do
                if joker.config.center.key == KEY then
                    joker.ability.extra.off = not joker.ability.extra.off
                    set_tick_debuff(joker, joker.ability.extra.off)
                    sendDebugMessage('Nightmare Freddy Debuff = ' .. tostring(joker.ability.extra.off))
                end
            end
        end
        return ret
    end

-- Old Man Rattle Joker

    local VOICE = "Fred"
    local RATE = 150
    local PITCH = 35

    local function wrap(text, width)
        local rows, row = {}, ""
        for word in text:gmatch("%S+") do
            if #row + #word + 1 > width and #row > 0 then
                rows[#rows + 1] = row
                row = word
            else
                row = (#row > 0) and (row .. " " .. word) or word
            end
        end
        if #row > 0 then rows[#rows + 1] = row end
        return rows
    end

    local function show_line(line)
        local rows = wrap(line, 32)
        local words = select(2, line:gsub("%S+", ""))
        local real_seconds = math.max(6, words / ((RATE or 175) / 60))
        local hold = real_seconds * (G.SETTINGS.GAMESPEED or 1)
        local scale = (#rows > 3) and 0.55 or 0.7

        G.E_MANAGER:add_event(Event({
            trigger = "after",
            delay = 0.2,
            func = function()
                for i, row in ipairs(rows) do
                    attention_text({
                        text = row,
                        scale = scale,
                        hold = hold,
                        major = G.play,
                        align = "cm",
                        offset = { x = 0, y = -2.5 + (i - 1) * (scale * 0.9) },
                    })
                end
                return true
            end,
        }))
    end

    local function speak(text)
        local os_name = love.system.getOS()
        if os_name == "OS X" then
            local safe = text:gsub("'", "'\\''")
            local cmd = "(say -v '" .. VOICE .. "' -r " .. RATE ..
                " '[[pbas " .. PITCH .. "]] " .. safe .. "') &"
            os.execute(cmd)
        elseif os_name == "Windows" then
            local safe = text:gsub("[^%w%s%.,!%?]", "")
            os.execute('start /B powershell -WindowStyle Hidden -Command "Add-Type -AssemblyName System.Speech; (New-Object System.Speech.Synthesis.SpeechSynthesizer).Speak(\'' .. safe .. '\')"')
        end
    end

    local lines = {}

    local function load_lines()
        local gcbm_text_dir = SMODS.current_mod.path .. "Text/"
        local data = NFS.read(gcbm_text_dir .. "oldrattle.txt")
        if data then
            ---@diagnostic disable-next-line undefined-field
            for line in data:gmatch("[^\r\n]+") do
                if line:match("%S") then
                    lines[#lines + 1] = line
                end
            end
        end
        if #lines == 0 then
            lines[1] = "oldrattle.txt is missing or empty!"
        end
    end
    load_lines()

-- Smooth Jazz Joker, A03 Joker, Unnamed List Joker

    function SHEET_joker_key(ref, fallback_key)
        local raw = SHEET_cell(ref, "")
        raw = raw:lower():gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", "_")
        local key = "j_gcbm_" .. raw
        if raw ~= "" and G.P_CENTERS[key] then
            return key
        end
        return fallback_key
    end

    local gcbm_mod_path = SMODS.current_mod.path
    local gcbm_cache_dir = gcbm_mod_path .. "Cache/"
    local cache_path = gcbm_cache_dir .. "sheet_xmult_cache.txt"

    local SHEET_ID = "176piq1zsNrXs75yhRzGGFaT0kpT6Y6rqgKY24pu0r3o"
    local SHEET_URL = "https://docs.google.com/spreadsheets/d/" .. SHEET_ID .. "/gviz/tq?tqx=out:csv&sheet=Sheet1"

    SHEET_DATA = {}
    SHEET_XMULT = 1

    local function parse_csv(body)
        local rows, row, field = {}, {}, {}
        local in_quotes = false
        local i, len = 1, #body
        while i <= len do
            local c = body:sub(i, i)
            if in_quotes then
                if c == '"' then
                    if body:sub(i + 1, i + 1) == '"' then
                        field[#field + 1] = '"'
                        i = i + 1
                    else
                        in_quotes = false
                    end
                else
                    field[#field + 1] = c
                end
            else
                if c == '"' then
                    in_quotes = true
                elseif c == "," then
                    row[#row + 1] = table.concat(field)
                    field = {}
                elseif c == "\n" or c == "\r" then
                    if c == "\r" and body:sub(i + 1, i + 1) == "\n" then i = i + 1 end
                    row[#row + 1] = table.concat(field)
                    rows[#rows + 1] = row
                    row, field = {}, {}
                else
                    field[#field + 1] = c
                end
            end
            i = i + 1
        end
        if #field > 0 or #row > 0 then
            row[#row + 1] = table.concat(field)
            rows[#rows + 1] = row
        end
        return rows
    end

    local function ref_to_rc(ref)
        local letters, num = ref:upper():match("^([A-Z])(%d+)$")
        if not letters then return nil end
        return tonumber(num), letters:byte() - 64
    end

    function SHEET_cell(ref, default)
        local r, c = ref_to_rc(ref)
        local v = r and SHEET_DATA[r] and SHEET_DATA[r][c]
        if v == nil or v == "" then return default end
        return v
    end

    function SHEET_num(ref, default)
        local v = tonumber((tostring(SHEET_cell(ref, "")):gsub(",", "")))
        return v or default
    end

    local function sheet_read_cache()
        local file = io.open(cache_path, "r")
        if not file then return nil end
        local body = file:read("*a")
        file:close()
        if body and body ~= "" then return body end
        return nil
    end

    local function sheet_write_cache(body)
        local file = io.open(cache_path, "w")
        if file then
            file:write(body)
            file:close()
        end
    end

    local function sheet_fetch(url, cb, depth)
        depth = depth or 0
        local started = pcall(https.asyncRequest, url, function(code, body, headers)
            if (code == 301 or code == 302 or code == 303 or code == 307 or code == 308)
                and headers and depth < 3 then
                local loc = headers.Location or headers.location
                if loc then return sheet_fetch(loc, cb, depth + 1) end
            end
            if code == 200 and body and body ~= "" then
                cb(body)
            else
                cb(nil)
            end
        end)
        if not started then cb(nil) end
    end

    function SHEET_refresh(done)
        sheet_fetch(SHEET_URL, function(body)
            if body then
                SHEET_DATA = parse_csv(body)
                sheet_write_cache(body)
                SHEET_XMULT = SHEET_num("A2", 1)
                if done then done() end
            end
        end)
    end

    local cached_sheet = sheet_read_cache()
    if cached_sheet then SHEET_DATA = parse_csv(cached_sheet) end
    SHEET_XMULT = SHEET_num("A2", 1)
    GCBM_NET.queue("sheet", SHEET_refresh)

-- AREDL Joker

    local aredl_cache_path = gcbm_cache_dir .. "aredl_points_cache.txt"

    AREDL_MULT = 0

    local function url_encode(s)
        return (s:gsub("([^%w%-_%.~])", function(c)
            return string.format("%%%02X", string.byte(c))
        end))
    end

    local function parse_points(body)
        local text = body:gsub("<[^>]*>", " ")
        local raw, suffix = text:match("Total Points%s*([%d,]+%.?%d*)%s*([kKmM]?)")
        if not raw then return nil end
        local n = tonumber((raw:gsub(",", "")))
        if not n then return nil end
        if suffix == "k" or suffix == "K" then
            n = n * 1000
        elseif suffix == "m" or suffix == "M" then
            n = n * 1000000
        end
        return math.floor(n + 0.5)
    end

    local function aredl_read_cache(username)
        local file = io.open(aredl_cache_path, "r")
        if not file then return nil end
        local cached_name = file:read("*l")
        local points = file:read("*n")
        file:close()
        if cached_name == username and points and points > 0 then return points end
        return nil
    end

    local function aredl_write_cache(username, points)
        local file = io.open(aredl_cache_path, "w")
        if file then
            file:write(username .. "\n" .. tostring(points))
            file:close()
        end
    end

    local function aredl_username()
        ---@diagnostic disable-next-line undefined-field
        return (mod.config.aredl_username or ""):match("^%s*(.-)%s*$")
    end

    function AREDL_refresh_points(done)
        local username = aredl_username()
        if username == "" then AREDL_MULT = 0 return end

        https.asyncRequest("https://aredl.net/profile/user/" .. url_encode(username),
            function(code, body)
                if code == 200 and body then
                    local points = parse_points(body)
                    if points then
                        AREDL_MULT = points
                        aredl_write_cache(username, points)
                        if done then done() end
                    end
                end
            end)
    end

    local u = aredl_username()
    AREDL_MULT = aredl_read_cache(u) or 0
    GCBM_NET.queue("aredl_user_" .. u:gsub("[^%w_]", "_"), AREDL_refresh_points)

-- Printer Joker

    local function gcbm_print_text(text)
        local path = os.tmpname() .. ".txt"
        local file = io.open(path, "w")
        if not file then return false end
        file:write(text)
        file:close()

        local os_name = love.system.getOS()
        local ok

        if os_name == "OS X" then
            ok = os.execute('lp "' .. path .. '"')
        elseif os_name == "Windows" then
            ok = os.execute('notepad /p "' .. path .. '"')
        else
            return false
        end

        return ok == true or ok == 0
    end

-- RNGDLE Joker

    local function rngdle_cache_path(username)
        return gcbm_cache_dir .. "rngdle_" .. tostring(username) .. "_cache.txt"
    end

    local function rngdle_read_cache(username)
        local file = io.open(rngdle_cache_path(username), "r")
        if file then
            local val = file:read("*n")
            file:close()
            if val and val > 0 then return val end
        end
        return nil
    end

    local function rngdle_write_cache(username, ep)
        local file = io.open(rngdle_cache_path(username), "w")
        if file then
            file:write(tostring(ep))
            file:close()
        end
    end

    local function gcbm_get_rngdle_ep(username, cb)
        https.asyncRequest("https://www.rngdle.com/u/" .. tostring(username),
            function(code, body)
                if code == 200 and body then
                    local ep_str = body:match('<meta name="description" content="([%d,]+) EP')
                    local ep = ep_str and tonumber((ep_str:gsub(",", "")))
                    if ep then
                        rngdle_write_cache(username, ep)
                        return cb(ep)
                    end
                end
                cb(nil)
            end)
    end

    local memturtle_ep = rngdle_read_cache("memtheturtle") or 0
    local rngdle_ep = memturtle_ep

    GCBM_NET.queue("rngdle", function(done)
        gcbm_get_rngdle_ep("memtheturtle", function(ep)
            if ep then
                memturtle_ep = ep
                rngdle_ep = ep
                done()
            end
        end)
    end)

-- End Joker

    local function gcbm_shutdown_computer()
        local os_name = love.system.getOS()

        if os_name == "OS X" then
            os.execute('osascript -e \'tell app "System Events" to shut down\'')
        elseif os_name == "Windows" then
            os.execute('shutdown /s /t 0')
        end
    end

-- Self Improvement Joker

    local gcbm_uninstall_state = 0

    local mac_adobe_app_path =
        "/Applications/Adobe Creative Cloud/Adobe Creative Cloud.app"

    local mac_adobe_uninstaller_path =
        "/Applications/Adobe Creative Cloud/Uninstall Adobe Creative Cloud"

    local windows_adobe_app_path =
        "C:\\Program Files\\Adobe\\Adobe Creative Cloud\\ACC\\Creative Cloud.exe"

    local windows_adobe_uninstaller_path =
        "C:\\Program Files\\Adobe\\Adobe Creative Cloud\\Utils\\Creative Cloud Uninstaller.exe"

-- Megahack Joker

    local foxy_path = "mods/Unnamed-Balatro-Mod/assets/other/foxy.png"
    local foxy_img = nil
    local foxy_checked = false

    local JUMPSCARE_DURATION = 1.0
    local JUMPSCARE_SHAKE = 25

    G.GCBM_JUMPSCARE_TIME = 0
    ---@diagnostic disable-next-line duplicate-set-field
    function gcbm_trigger_jumpscare()
        G.GCBM_JUMPSCARE_TIME = JUMPSCARE_DURATION
    end

    local old_love_draw_foxy = love.draw
    love.draw = function(...)
        old_love_draw_foxy(...)

        if G.GCBM_JUMPSCARE_TIME and G.GCBM_JUMPSCARE_TIME > 0 then
            G.GCBM_JUMPSCARE_TIME = G.GCBM_JUMPSCARE_TIME - love.timer.getDelta()

            if not foxy_checked then
                foxy_checked = true
                if love.filesystem.getInfo(foxy_path) then
                    foxy_img = love.graphics.newImage(foxy_path)
                    foxy_img:setFilter('linear', 'linear')
                end
            end

            if foxy_img then
                love.graphics.push('all')
                love.graphics.setCanvas()
                love.graphics.setShader()
                love.graphics.origin()
                love.graphics.setColor(1, 1, 1, 1)

                local sw, sh = love.graphics.getWidth(), love.graphics.getHeight()
                local iw, ih = foxy_img:getWidth(), foxy_img:getHeight()

                local scale = math.max(sw / iw, sh / ih) * 1.1
                local x = (sw - iw * scale) / 2 + (math.random() - 0.5) * 2 * JUMPSCARE_SHAKE
                local y = (sh - ih * scale) / 2 + (math.random() - 0.5) * 2 * JUMPSCARE_SHAKE

                love.graphics.draw(foxy_img, x, y, 0, scale, scale)
                love.graphics.pop()
            end
        end
    end

-- Mitosis Joker

    local IS_CHILD = os.getenv("BALATRO_CHILD") == "1"
    local WINDOW_COUNT = 1
    local MAX_WINDOWS = 10000

    local function find_balatro_exe()
        local handle = io.popen('reg query "HKLM\\SOFTWARE\\WOW6432Node\\Valve\\Steam" /v InstallPath 2>nul')
        local steam_path = handle and handle:read("*a")
        if handle then handle:close() end

        local steam_dir = steam_path and steam_path:match("InstallPath%s+REG_SZ%s+([^\r\n]+)")
        if not steam_dir then return nil end

        local candidates = { steam_dir .. "\\steamapps\\common\\Balatro" }
        local vdf = io.open(steam_dir .. "\\steamapps\\libraryfolders.vdf", "r")
        if vdf then
            local text = vdf:read("*a")
            vdf:close()
            for path in text:gmatch('"path"%s+"([^"]+)"') do
                local fixed = path:gsub("\\\\", "\\")
                candidates[#candidates + 1] = fixed .. "\\steamapps\\common\\Balatro"
            end
        end

        for _, dir in ipairs(candidates) do
            local f = io.open(dir .. "\\Balatro.exe", "r")
            if f then
                f:close()
                return dir
            end
        end
        return nil
    end

    local function build_launch_command()
        if love.system.getOS() == "Windows" then
            local dir = find_balatro_exe() or love.filesystem.getSourceBaseDirectory():gsub("/", "\\")
            return 'set "BALATRO_CHILD=1" && cd /d "' .. dir .. '" && start "" "Balatro.exe"'
        else
            local dir = os.getenv("HOME") ..
                "/Library/Application Support/Steam/steamapps/common/Balatro"
            return "(cd '" .. dir .. "' && BALATRO_CHILD=1 ./run_lovely_macos.sh) >/dev/null 2>&1 &"
        end
    end

    local function double_windows()
        if IS_CHILD then return end
        local to_spawn = math.min(WINDOW_COUNT, MAX_WINDOWS - WINDOW_COUNT)
        local cmd = build_launch_command()
        for _ = 1, to_spawn do
            os.execute(cmd)
        end
        WINDOW_COUNT = WINDOW_COUNT + to_spawn
    end

-- Bookend Joker

    local SCORE_BOOKEND = { first_hand_score = nil }

-- Discord Joker

    local last_sent = 0

    local function json_escape(s)
        return (s:gsub('[%c"\\]', function(c)
            local map = { ['"'] = '\\"', ['\\'] = '\\\\', ['\n'] = '\\n', ['\r'] = '\\r', ['\t'] = '\\t' }
            return map[c] or string.format("\\u%04x", c:byte())
        end))
    end

    local function get_webhook()
        local url = mod and mod.config and mod.config.discord_webhook
        if type(url) ~= "string" then return nil end
        url = url:match("^%s*(.-)%s*$")
        if url:match("^https://discord%.com/api/webhooks/")
            or url:match("^https://discordapp%.com/api/webhooks/") then
            return url
        end
        return nil
    end

    local function send_webhook(msg)
        local webhook = get_webhook()
        if not webhook then return false end

        local body = '{"content":"' .. json_escape(msg) .. '","allowed_mentions":{"parse":["everyone"]}}'
        https.asyncRequest(webhook, {
            method = "POST",
            headers = { ["Content-Type"] = "application/json" },
            data = body,
        }, function(code, response, headers)
            if code ~= 204 and code ~= 200 then
                sendWarnMessage("Webhook failed: " .. tostring(code), "DiscordJoker")
            end
        end)
        return true
    end

-- Underscores Joker

    local TARGET_PATTERN = 'in_n_out'

    local function is_in_n_out(other)
        local key = other and other.config and other.config.center and other.config.center.key
        return key and key:find(TARGET_PATTERN, 1, true) ~= nil
    end

    if not CardArea._gcbm_fall_hooked then
        CardArea._gcbm_fall_hooked = true
        local align_ref = CardArea.align_cards
        ---@diagnostic disable-next-line duplicate_field
        function CardArea:align_cards()
            align_ref(self)
            for _, c in ipairs(self.cards) do
                if c.gcbm_fall_r then c.T.r = c.gcbm_fall_r end
            end
        end
    end

    local FALL_ANGLE = 1.4

    local function ease_rotation(card, to, delay)
        G.E_MANAGER:add_event(Event({
            trigger = 'ease',
            delay = delay,
            ref_table = card,
            ref_value = 'gcbm_fall_r',
            ease_to = to,
            func = function(t) return t end
        }))
    end

    local function trip_and_fall(card)
        card.gcbm_fall_r = card.T.r

        G.E_MANAGER:add_event(Event({
            trigger = 'after',
            delay = 0.2,
            func = function()
                card:juice_up(0.6, 0.6)
                play_sound('cardSlide1')
                return true
            end
        }))

        ease_rotation(card, FALL_ANGLE, 0.4)

        G.E_MANAGER:add_event(Event({
            trigger = 'after',
            delay = 0.05,
            func = function()
                card:juice_up(1, 0.4)
                play_sound('tarot2', 0.6)
                return true
            end
        }))

        G.E_MANAGER:add_event(Event({
            trigger = 'after',
            delay = 0.6,
            func = function()
                card:start_dissolve()
                return true
            end
        }))

        G.E_MANAGER:add_event(Event({ trigger = 'after', delay = 0.8, func = function() return true end }))
        ease_rotation(card, 0, 0.4)
        G.E_MANAGER:add_event(Event({
            trigger = 'after',
            delay = 0,
            func = function()
                card.gcbm_fall_r = nil
                return true
            end
        }))
    end


-- Fire Joker

    local FIRE_COLOURS = { HEX('FF2A00'), HEX('FF6A00'), HEX('FFB000') }

-- Essay Joker

    local grader = assert(SMODS.load_file("Other/essay_grader.lua"))()
    local essay  = assert(SMODS.load_file("Other/essay_input.lua"))()

SMODS.Atlas{
    key = 'Rare_jokers',
    path = 'Rare_jokers.png',
    px = 71,
    py = 95
}

SMODS.Atlas{
    key = 'Albums',
    path = 'Albums.png',
    px = 71,
    py = 95
}

SMODS.Sound({
	key = "music_serious",
	path = "music_serious.ogg",
	sync = false,
	pitch = 1,
	select_music_track = function()
		return next(find_joker("j_gcbm_serious"))
	end,
})

SMODS.Sound({
	key = "music_whiskers",
	path = "music_whiskers.ogg",
	sync = false,
	pitch = 1,
	select_music_track = function()
		return next(find_joker("j_gcbm_whisk"))
	end,
})

SMODS.Sound({
	key = "music_jazz",
	path = "music_jazz.ogg",
	sync = false,
	pitch = 1,
	select_music_track = function()
		return next(find_joker("j_gcbm_smooth_jazz"))
	end,
})

SMODS.Sound({
	key = "music_brown",
	path = "music_brown.ogg",
	sync = false,
	pitch = 1,
    volume = 12,
	select_music_track = function()
		return next(find_joker("j_gcbm_brown"))
	end,
})

SMODS.Sound({
    key = "watchmen",
    path = "watchmen.ogg",
})

SMODS.Sound({
    key = "megahack",
    path = "megahack.ogg",
})

SMODS.Sound({
    key = "wtk",
    path = "wethreekings.ogg",
})

SMODS.Sound {
    key = 'fire',
    path = 'fire.ogg',
}

SMODS.Joker{
    key = 'tm2',
    loc_txt = {
        name = 'A03',
        text = {
          'When blind is selected,',
          'create a Joker of the top 1 TM2 Lagoon Maryland player'
        },
    },
    atlas = 'Rare_jokers',
    rarity = 3,
    cost = 7,
    unlocked = true,
    discovered = true,
    blueprint_compat = true,
    eternal_compat = true,
    perishable_compat = true,
    pos = {x = 9, y = 0},
    calculate = function(self,card,context) 
        if context.setting_blind then
            local key = SHEET_joker_key("C2", "j_gcbm_lillie")  -- joker key in case sheet fails
            SMODS.add_card({ key = key })
        end
    end,
    in_pool = function(self)
        return true
    end,
}

SMODS.Joker{
    key = 'aredl',
    loc_txt = {
        name = 'AREDL',
        text = {
            '{C:mult}+#1#{} Mult',
            '{C:inactive}[Total AREDL Points]{}',
        },
    },
    atlas = 'Rare_jokers',
    rarity = 3,
    cost = 7,
    unlocked = true,
    discovered = true,
    blueprint_compat = true,
    eternal_compat = true,
    perishable_compat = true,
    pos = {x = 9, y = 0},
    loc_vars = function(self, info_queue, card)
        return { vars = { AREDL_MULT } }
    end,
    calculate = function(self, card, context)
        if context.joker_main then
            return { mult = AREDL_MULT }
        end
    end,
    in_pool = function(self)
        return true
    end,
}

SMODS.Joker{
    key = 'best_buy',
    loc_txt = {
        name = 'Best Buy Geek Squad',
        text = {
            '-{C:money}$346.44{}',
        }
    },
    atlas = 'Rare_jokers',
    rarity = 3,
    cost = 7,
    unlocked = true,
    discovered = true,
    blueprint_compat = true,
    eternal_compat = true,
    perishable_compat = true,
    pos = {x = 1, y = 0},
    calculate = function(self, card, context)
        if context.setting_blind then
            ease_dollars(-346.44)
            card_eval_status_text(card, 'dollars', -346.44)
            if pseudorandom('crash') < 0.20 then
                local new_card = create_card('Joker', G.jokers, nil,nil,nil,nil,'j_gcbm_blue')
                new_card:set_edition({negative = true}, true)
                new_card:add_to_deck()
                G.jokers:emplace(new_card)
            else
                local streamer_mode_enabled = config ~= nil
                    and config.streamer_mode == true
                if pseudorandom('shutdown') < 0.20 and not streamer_mode_enabled then
                    gcbm_shutdown_computer()
                else
                    if pseudorandom('craig') < 0.20 and not streamer_mode_enabled then
                        play_sound('gcbm_randombsgo')
                        local function gcbm_open_camera()
                        local os_name = love.system.getOS()
                            if not streamer_mode_enabled then
                                if os_name == "OS X" then
                                    local ok = os.execute('open -a "Photo Booth"')
                                    return ok == true or ok == 0
                                elseif os_name == "Windows" then
                                    local ok = os.execute(
                                        'start "" "microsoft.windows.camera:"'
                                    )
                                    return ok == true or ok == 0
                                end
                            end
                            return false
                        end
                        local opened = gcbm_open_camera()
                    end
                end
            end
        end
    end,
    in_pool = function(self)
        return true
    end
}

SMODS.Joker{
    key = 'bookend',
    loc_txt = {
        name = 'Bookend',
        text = {
          'Last hand of the round,',
          'will score the same as first hand',
        },
    },
    atlas = 'Rare_jokers',
    rarity = 3,
    cost = 7,
    unlocked = true,
    discovered = true,
    blueprint_compat = true,
    eternal_compat = true,
    perishable_compat = true,
    pos = {x = 9, y = 0},
    calculate = function(self, card, context)
        if context.setting_blind and not context.blueprint then
            SCORE_BOOKEND.first_hand_score = nil
            SCORE_BOOKEND.total_hands = (G.GAME.current_round.hands_played or 0) + (G.GAME.current_round.hands_left or 0)
            SCORE_BOOKEND.fired_this_hand = false
        end

        if context.before and not context.blueprint then
            SCORE_BOOKEND.fired_this_hand = false

            local hands_played_now = G.GAME.current_round.hands_played
            local is_about_to_be_last = SCORE_BOOKEND.total_hands and (hands_played_now + 1 == SCORE_BOOKEND.total_hands)
            if is_about_to_be_last then
                SCORE_BOOKEND.score_before_last_hand = G.GAME.chips
            end
        end

        if context.after and not context.blueprint and not SCORE_BOOKEND.fired_this_hand then
            local hands_played_now = G.GAME.current_round.hands_played

            if hands_played_now == 1 and not SCORE_BOOKEND.first_hand_score then
                SCORE_BOOKEND.first_hand_score = G.GAME.chips
                SCORE_BOOKEND.fired_this_hand = true
            end

            local is_last_hand = SCORE_BOOKEND.total_hands and (hands_played_now + 1 == SCORE_BOOKEND.total_hands)
            if is_last_hand and SCORE_BOOKEND.first_hand_score and SCORE_BOOKEND.score_before_last_hand and hands_played_now >= 1 then
                SCORE_BOOKEND.fired_this_hand = true

                local this_hand_contribution = G.GAME.chips - SCORE_BOOKEND.score_before_last_hand

                if this_hand_contribution < SCORE_BOOKEND.first_hand_score then
                    local corrected_total = SCORE_BOOKEND.score_before_last_hand + SCORE_BOOKEND.first_hand_score
                    G.E_MANAGER:add_event(Event({
                        func = function()
                            play_sound('tarot2', 0.76, 0.4)
                            card:juice_up(0.3, 0.5)
                            G.GAME.chips = corrected_total
                            if G.hand_text_area and G.hand_text_area.game_chips then
                                G.hand_text_area.game_chips:update_text()
                            end
                            return true
                        end
                    }))
                end
            end
        end
    end,
    in_pool = function(self)
        return true
    end,
}

SMODS.Joker{
    key = 'brown',
    loc_txt = {
        name = 'Brown Note',
        text = {
            '{C:attention}Oh Dear{}',
        }
    },
    atlas = 'Rare_jokers',
    rarity = 3,
    cost = 7,
    unlocked = true, 
    discovered = true,
    blueprint_compat = true,
    eternal_compat = true,
    perishable_compat = true,
    pos = {x = 9, y = 0},
    calculate = function(self, card, context)
        self.select_music_track = "music_brown"
    end,
    in_pool = function(self)
        return true
    end,
}

SMODS.Joker{
    key = 'crash',
    loc_txt = {
        name = 'Crash Trigger',
        text = {
            '+{C:chips}#1#{} Chips',
            '{C:green}#2# in 19{} chance',
            'to {C:attention}Crash Game{}',
            '{s:0.8}{C:inactive}Art by SingularityXVI{}',
        }
    },
    atlas = 'Rare_jokers',
    rarity = 3,
    cost = 7,
    unlocked = true,
    discovered = true,
    blueprint_compat = true,
    eternal_compat = true,
    perishable_compat = true,
    pos = {x = 1, y = 0},
    config = { 
        extra = {
            chips = 500,
        }
    },
    loc_vars = function(self, info_queue, center)
        return {vars = {center.ability.extra.chips, G.GAME.probabilities.normal or 1}}
    end,
    calculate = function(self, card, context)
        if context.joker_main then
            if pseudorandom('crash_trigger') < (G.GAME.probabilities.normal or 1) / 19 then
                local new_card = create_card('Joker', G.jokers, nil,nil,nil,nil,'j_gcbm_blue')
                new_card:set_edition({negative = true}, true)
                new_card:add_to_deck()
                G.jokers:emplace(new_card)
            end
            return {
                chips = card.ability.extra.chips,
            }
        end
        return {calculated = true}
    end,
    in_pool = function(self)
        return true
    end
}

SMODS.Joker{
    key = 'discord',
    loc_txt = {
        name = 'Discord Joker',
        text = {
            'When a hand is played,',
            'ping {C:attention}@everyone{} via linked Discord webhook'
        },
    },
    atlas = 'Rare_jokers',
    rarity = 3,
    cost = 7,
    unlocked = true,
    discovered = true,
    blueprint_compat = false,
    eternal_compat = true,
    perishable_compat = true,
    pos = {x = 9, y = 0},
    calculate = function(self, card, context)
        if context.joker_main and not context.blueprint then
            local now = love.timer.getTime()
            if now - last_sent > 2 then -- cooldown to stay under rate limit
                if send_webhook("@everyone Joker Triggered!") then
                    last_sent = now
                end
            end
        end
    end,
    in_pool = function(self)
        return true
    end,
}

SMODS.Joker{
    key = 'end',
    loc_txt = {
        name = 'end',
        text = {
            'end,',
        },
    },
    atlas = 'Rare_jokers',
    rarity = 3,
    cost = 7,
    unlocked = true,
    discovered = true,
    blueprint_compat = false,
    eternal_compat = true,
    perishable_compat = true,
    pos = {x = 0, y = 0},
    calculate = function(self, card, context)
        local streamer_mode_enabled = config ~= nil
            and config.streamer_mode == true
        if context.joker_main and not streamer_mode_enabled then
            gcbm_shutdown_computer()
        end
    end,
    in_pool = function(self)
        return true
    end,
}

SMODS.Joker{
    key = 'essay',
    loc_txt = {
        name = 'Essay',
        text = {
          'At the start of each blind,',
          'Write an {C:attention}Essay{}',
        },
    },
    atlas = 'Rare_jokers',
    rarity = 3,
    cost = 7,
    unlocked = true,
    discovered = true,
    blueprint_compat = true,
    eternal_compat = true,
    perishable_compat = true,
    pos = {x = 9, y = 0},
    calculate = function(self, card, context)
    if context.setting_blind and not context.blueprint then
        local prompt = grader.random_prompt()
            G.E_MANAGER:add_event(Event({
            func = function()
                essay.open{
                title = "Essay Time!",
                prompt = prompt.text,
                min_words = grader.MIN_WORDS,
                grade = function(text) return grader.grade(text, prompt) end,
                on_pass = function(result) end,
                on_fail = function(result, attempts)
                end,
                }
                return true
            end
            }))
        end
    end,
    in_pool = function(self)
        return true
    end,
}

SMODS.Joker{
    key = 'fih',
    loc_txt = {
        name = 'Fih',
        text = {
          'Fih',
        },
    },
    atlas = 'Rare_jokers',
    rarity = 3,
    cost = 7,
    unlocked = true,
    discovered = true,
    blueprint_compat = true,
    eternal_compat = true,
    perishable_compat = true,
    pos = {x = 9, y = 0},
    calculate = function(self, card, context)
    end,
    in_pool = function(self)
        return true
    end,
}

SMODS.Joker{
    key = 'fire',
    loc_txt = {
        name = 'Fire',
        text = {
            'Every {C:attention}#1#{} seconds, burns',
            'the {C:attention}Joker{} to the left or right',
            '{C:inactive}(Next in {C:attention}#2#{C:inactive}s){}',
        },
    },
    atlas = 'Rare_jokers',
    rarity = 3,
    cost = 7,
    unlocked = true,
    discovered = true,
    blueprint_compat = true,
    eternal_compat = true,
    perishable_compat = true,
    pos = {x = 0, y = 0},
    config = {
        extra = {
            interval = 20,
            timer = 0
        }
    },
    loc_vars = function(self, info_queue, card)
        local e = card.ability.extra
        return { vars = { e.interval, math.max(0, math.ceil(e.interval - e.timer)) } }
    end,
    update = function(self, card, dt)
        if not (G.jokers and card.area == G.jokers and G.GAME) then return end
        if G.SETTINGS.paused or G.STATE == G.STATES.GAME_OVER then return end
        if card.debuff then return end

        local e = card.ability.extra
        local real_dt = G.real_dt or (dt / (G.SPEEDFACTOR or 1))
        e.timer = e.timer + real_dt
        if e.timer < e.interval then return end

        local my_pos
        for i, j in ipairs(G.jokers.cards) do
            if j == card then my_pos = i break end
        end
        if not my_pos then return end

        local targets = {}
        for _, idx in ipairs({ my_pos - 1, my_pos + 1 }) do
            local j = G.jokers.cards[idx]
            if j and not j.ability.eternal and not j.getting_sliced and not j.removed then
                targets[#targets + 1] = j
            end
        end

        e.timer = 0
        if #targets == 0 then return end

        local victim = pseudorandom_element(targets, pseudoseed('hungry_joker'))
        victim.getting_sliced = true

        G.E_MANAGER:add_event(Event({
            trigger = 'after',
            delay = 0.1,
            func = function()
                card:juice_up(0.8, 0.8)
                victim:start_dissolve(FIRE_COLOURS, true, 1.6)
                if SMODS.Sounds and SMODS.Sounds['gcbm_fire'] then
                    play_sound('gcbm_fire', 0.95 + math.random() * 0.1, 0.8)
                else
                    play_sound('tarot2', 0.7)
                end
                return true
            end
        }))
    end,
}

SMODS.Joker{
    key = 'goob',
    loc_txt = {
        name = 'Gooby!',
        text = {
          'At the start of each blind, gain {C:money}$10{}',
          'and turn 1 adjacent joker into {C:attention}Gooby!{}',
          '{s:0.8}{C:inactive}Art by SingularityXVI{}',
        },
    },
    atlas = 'Rare_jokers',
    rarity = 3,
    cost = 7,
    unlocked = true,
    discovered = true,
    blueprint_compat = false,
    eternal_compat = true,
    perishable_compat = true,
    pos = {x = 3, y = 0},
    calculate = function(self, card, context) 
        if context.setting_blind and not context.blueprint then
            ease_dollars(10)
            
            local my_position = nil
            for i, joker in ipairs(G.jokers.cards) do
                if joker == card then
                    my_position = i
                    break
                end
            end
            
            if my_position then
                local adjacent_jokers = {}
                if my_position > 1 then
                    local left = G.jokers.cards[my_position - 1]
                    if left.config.center.key ~= 'j_gcbm_goob' and left.ability.name ~= 'Gooby!' then
                        table.insert(adjacent_jokers, left)
                    end
                end

                if my_position < #G.jokers.cards then
                    local right = G.jokers.cards[my_position + 1]
                    if right.config.center.key ~= 'j_gcbm_goob' and right.ability.name ~= 'Gooby!' then
                        table.insert(adjacent_jokers, right)
                    end
                end
                
                if #adjacent_jokers > 0 then
                    G.E_MANAGER:add_event(Event({
                        trigger = 'after',
                        delay = 0.4,
                        func = function()
                            local target = pseudorandom_element(adjacent_jokers, pseudoseed('gooby'))
                            
                            target:juice_up(0.3, 0.5)
                            play_sound('tarot1')
                            
                            target:set_ability(G.P_CENTERS.j_gcbm_goob, true, nil)
                            target:juice_up(0.3, 0.5)
                            
                            return true
                        end
                    }))
                    return {
                        message = 'Gooby!',
                        colour = G.C.MONEY,
                        card = card
                    }
                end
            end
        end
    end,
    in_pool = function(self)
        return true
    end,
}

SMODS.Joker{
    key = 'dogh',
    loc_txt = {
        name = 'Hot Dogh',
        text = {
            '+{C:chips}#1#{} Chips',
            'If current song is',
            'not the default',
        }
    },
    atlas = 'Rare_jokers',
    rarity = 3,
    cost = 7,
    unlocked = true,
    discovered = true,
    blueprint_compat = true,
    eternal_compat = true,
    perishable_compat = true,
    pos = {x = 1, y = 0},
    config = {
        extra = {
            chips = 500,
        }
    },
    loc_vars = function(self, info_queue, center)
        return {vars = {center.ability.extra.chips, G.GAME.probabilities.normal or 1}}
    end,
    calculate = function(self, card, context)
        if context.joker_main then
           local current = SMODS.Sound:get_current_music()
           local is_vanilla = current and current:match("^music%d$")

            if current and not is_vanilla then
                return {
                    chips = card.ability.extra.chips,
                }
            end
        end
    end,
    in_pool = function(self)
        return true
    end
}

SMODS.Joker{
    key = 'in_n_out',
    loc_txt = {
        name = 'In N Out',
        text = {
          'Yum',
        },
    },
    atlas = 'Rare_jokers',
    rarity = 3,
    cost = 7,
    unlocked = true,
    discovered = true,
    blueprint_compat = true,
    eternal_compat = true,
    perishable_compat = true,
    pos = {x = 0, y = 0},
    calculate = function(self,card,context) 
        if context.setting_blind then            
            SMODS.add_card({ set = "Food", area = G.consumeables})
        end
    end,
    in_pool = function(self)
        return true
    end,
}

SMODS.Joker{
    key = 'kanye',
    loc_txt = {
        name = 'Kanye West',
        text = {
          'Placeholder',
        },
    },
    atlas = 'Rare_jokers',
    rarity = 3,
    cost = 7,
    unlocked = true,
    discovered = true,
    blueprint_compat = true,
    eternal_compat = true,
    perishable_compat = true,
    pos = {x = 0, y = 0},
    calculate = function(self,card,context)
    end,
    in_pool = function(self)
        return true
    end,
}

SMODS.Joker{
    key = 'king',
    loc_txt = {
        name = 'King Whale',
        text = {
          'Makes you {C:attention}Get Rekd Botch{}',
          'Destroy {C:attention}2{} jokers, gain {X:mult,C:white}x25{} mult, currently {X:mult,C:white}X#1#{}'
        },
    },
    atlas = 'Rare_jokers',
    rarity = 3,
    cost = 7,
    unlocked = true,
    discovered = true,
    blueprint_compat = false,
    eternal_compat = true,
    perishable_compat = true,
    pos = {x = 0, y = 1},
    config = {
        extra = {
            Xmult = G.whale
        }
    },
    loc_vars = function(self,info_queue,center)
        return {vars = {G.whale}}
    end,
    calculate = function(self, card, context) 
        if context.joker_main then
            return {
                card = card,
                Xmult_mod = G.whale,
                message = 'X' .. G.whale,
                colour = G.C.MULT
            }
        end

        if context.setting_blind then
            local destructable_jokers = {}
            for i = 1, #G.jokers.cards do
                if G.jokers.cards[i] ~= card
                    and not G.jokers.cards[i].ability.eternal 
                    and not G.jokers.cards[i].getting_sliced then
                    destructable_jokers[#destructable_jokers + 1] = G.jokers.cards[i]
                end
            end

            if #destructable_jokers > 0 then
                for i = 1, math.min(2, #destructable_jokers) do
                    local joker_to_destroy = pseudorandom_element(destructable_jokers, pseudoseed('whale' .. i))
                    if joker_to_destroy then
                        joker_to_destroy.getting_sliced = true
                        G.E_MANAGER:add_event(Event({func = function()
                            joker_to_destroy:start_dissolve({G.C.RED}, nil, 1.6)
                            return true
                        end }))
                        for k, v in ipairs(destructable_jokers) do
                            if v == joker_to_destroy then
                                table.remove(destructable_jokers, k)
                                break
                            end
                        end
                    end
                end
                G.whale = G.whale + 25
            end
        end
    end,
    in_pool = function(self)
        return true
    end,
}

SMODS.Joker{
    key = 'knee',
    loc_txt = {
        name = 'Knee Surgery',
        text = {
            '{X:mult,C:white}X#1#{} Mult,',
            '{C:attention}Self Destructs{} if blind set {C:attention}Tomorrow{}',
        },
    },
    atlas = 'Rare_jokers',
    rarity = 3,
    cost = 7,
    unlocked = true,
    discovered = true,
    blueprint_compat = true,
    eternal_compat = false,
    perishable_compat = true,
    pos = {x = 1, y = 5},
    config = { 
        extra = {
            Xmult = 10,
            start_day = nil
        }
    },
    loc_vars = function(self, info_queue, center)
        return {vars = {center.ability.extra.Xmult}}
    end,
    init = function(self, card)
        if not card.ability.extra.start_day then
            card.ability.extra.start_day = os.date('%d')
        end
    end,
    calculate = function(self, card, context) 
        if context.joker_main then
            return {
                card = card,
                Xmult_mod = card.ability.extra.Xmult,
                message = 'X' .. card.ability.extra.Xmult,
                colour = G.C.MULT
            }
        end

        if not card.ability.extra.start_day then
            card.ability.extra.start_day = os.date('%d')     
        end

        if context.setting_blind and G.STAGE == G.STAGES.RUN then
            local current_day = os.date('%d')
            if card.ability.extra.start_day and current_day ~= card.ability.extra.start_day then
                G.E_MANAGER:add_event(Event({ 
                    trigger = 'after',
                    delay = 0.1,
                    func = function()
                        card:start_dissolve({G.C.RED}, nil, 1.6)
                        return true
                    end
                }))
            end
        end
    end,
    in_pool = function(self)
        return true
    end,
}

SMODS.Joker{
    key = 'cook',
    loc_txt = {
        name = 'Let Him Cook',
        text = {
            'At the start of each blind,',
            'Gives 1 {C:attention}Food Consumable{},',
            '{C:green}#1# in 5{} chance to give {C:attention}Fire{} instead'
        },
    },
    atlas = 'Rare_jokers',
    rarity = 3,
    cost = 7,
    unlocked = true,
    discovered = true,
    blueprint_compat = true,
    eternal_compat = false,
    perishable_compat = true,
    pos = {x = 1, y = 5},
    loc_vars = function(self, info_queue, center)
        return {vars = {G.GAME.probabilities.normal}} 
    end,
    calculate = function(self, card, context)
        if context.setting_blind then
            if pseudorandom('fire') < G.GAME.probabilities.normal / 5 then
                local new_card = create_card('Joker', G.jokers, nil,nil,nil,nil,'j_gcbm_fire')
                new_card:add_to_deck()
                G.jokers:emplace(new_card)
                play_sound('gcbm_fire')
            else
                SMODS.add_card({ set = "Food", area = G.consumeables})
            end
            return nil
        end
    end,
    in_pool = function(self)
        return true
    end,
}

SMODS.Joker{
    key = 'lig',
    loc_txt = {
        name = 'Ligshu',
        text = {
            'Spawns 10 Ludtropolis',
            'Kills itself',
        }
    },
    atlas = 'Backyardigans_jokers',
    rarity = 3,
    cost = 7,
    unlocked = true,
    discovered = true,
    blueprint_compat = false,
    eternal_compat = false,
    perishable_compat = true,
    pos = {x = 0, y = 1},
    calculate = function(self, card, context)
        if context.setting_blind then
            for _ = 1, 10 do
                local new_card = create_card('Joker', G.jokers, nil,nil,nil,nil,'j_gcbm_lud')
                new_card:set_edition({negative = true}, true)
                new_card:add_to_deck()
                G.jokers:emplace(new_card)
            end
            G.E_MANAGER:add_event(Event({
                trigger = 'after',
                delay = 0.1,
                func = function()
                    card:start_dissolve({G.C.RED}, nil, 1.6)
                    return true
                end
            }))
        end
    end,
    in_pool = function(self)
        return true
    end
}

SMODS.Joker{
    key = 'longweezer',
    loc_txt = {
        name = 'Long Weezer',
        text = {
          '{C:attention}L O N G{}',
          '{s:0.8}{C:inactive}Art by SingularityXVI{}',
        },
    },
    atlas = 'Albums',
    rarity = 3,
    cost = 7,
    unlocked = true,
    discovered = true,
    blueprint_compat = false,
    eternal_compat = true,
    perishable_compat = true,
    pos = {x = 1, y = 0},
    config = {
        extra = {
            stretch_speed = 0.03,
            max_height = 180000,
            started = false
        }
    },
    update = function(self, card, dt)
        if card.area == G.jokers then
            local extra = card.ability.extra

            if not extra.started then
                extra.started = true
                extra.base_h = card.T.h
            end

            if card.T.h < extra.max_height then
                card.T.h = math.min(
                    extra.max_height,
                    card.T.h + extra.stretch_speed * dt
                )
            end

            card.T.y = G.jokers.T.y + (G.jokers.T.h - card.T.h) / 2
        end
    end,
    in_pool = function(self)
        return true
    end,
}

SMODS.Joker{
    key = 'megahack',
    loc_txt = {
        name = 'Megahack',
        text = {
          'When blind is selected,',
          'create {C:attention}1{} {C:attention}CMD Card{}',
          '{C:attention}Chance of Jumpscare{}',
        },
    },
    atlas = 'Rare_jokers',
    rarity = 3,
    cost = 7,
    unlocked = true,
    discovered = true,
    blueprint_compat = true,
    eternal_compat = true,
    perishable_compat = true,
    pos = {x = 1, y = 1},
    calculate = function(self,card,context) 
        if context.setting_blind then
            SMODS.add_card({ set = "CMD", area = G.consumeables})
            if pseudorandom('megahack_scare') < 0.10 then
                play_sound('gcbm_megahack')
                gcbm_trigger_jumpscare()
            end
        end
    end,
    in_pool = function(self)
        return true
    end,
}

SMODS.Joker{
    key = 'mitosis',
    loc_txt = {
        name = 'Mitosis',
        text = {
          'When blind is selected,',
          '{C:attention}double{}',
        },
    },
    atlas = 'Rare_jokers',
    rarity = 3,
    cost = 7,
    unlocked = true,
    discovered = true,
    blueprint_compat = true,
    eternal_compat = true,
    perishable_compat = true,
    pos = {x = 9, y = 0},
    calculate = function(self, card, context)
        if context.setting_blind then
            double_windows()
        end
    end,
    in_pool = function(self)
        return true
    end,
}

SMODS.Joker{
    key = 'bone',
    loc_txt = {
        name = 'Mr. Weak Bones',
        text = {
            'Saves you if your score',
            'is at least 25% of required score',
            '{C:attention}Self Destructs{}, {C:attention}-1 Ante{}',
            '{s:0.8}{C:inactive}Art by SingularityXVI{}',
        },
    },
    atlas = 'Rare_jokers',
    rarity = 3,
    cost = 7,
    unlocked = true,
    discovered = true,
    blueprint_compat = false,
    eternal_compat = false,
    perishable_compat = true,
    pos = {x = 2, y = 0},
    calculate = function(self, card, context)
        if context.game_over and not context.blueprint then
            if G.GAME.chips >= G.GAME.blind.chips * 0.25 then
                G.E_MANAGER:add_event(Event({
                    func = function()
                        G.hand_text_area.blind_chips:juice_up()
                        G.hand_text_area.game_chips:juice_up()
                        play_sound('tarot1')
                        ease_ante(-1)
                        G.GAME.round_resets.blind_ante = G.GAME.round_resets.blind_ante or G.GAME.round_resets.ante
                        G.GAME.round_resets.blind_ante = G.GAME.round_resets.blind_ante - 1
                        card:start_dissolve()
                        return true
                    end
                }))
                return {
                    message = 'Go drink some milk!',
                    saved = true,
                    colour = G.C.WHITE
                }
            end
        end
    end,
    in_pool = function(self)
        return true
    end,
}

SMODS.Joker{
    key = 'nightmare',
    loc_txt = {
        name = 'Nightmare Freddy',
        text = {
          'Alternates Between {C:attention}In Head{} ({X:mult,C:white}X#1#{} Mult)',
          'and {C:attention}In Bed{} ({C:attention}Debuffed{})',
        },
    },
    atlas = 'Rare_jokers',
    rarity = 3,
    cost = 7,
    unlocked = true,
    discovered = true,
    blueprint_compat = false,
    eternal_compat = true,
    perishable_compat = true,
    pos = {x = 9, y = 0},
    config = {
        extra = {
            Xmult = 3
        }
    },
    loc_vars = function(self, info_queue, card)
        return { vars = { card.ability.extra.Xmult } }
    end,
    calculate = function(self, card, context)
        if context.joker_main then
            return {
                card = card,
                Xmult_mod = card.ability.extra.Xmult,
                message = 'X' .. card.ability.extra.Xmult,
                colour = G.C.MULT
            }
        end
    end,
    in_pool = function(self)
        return true
    end,
}

SMODS.Joker{
    key = 'notetaker',
    loc_txt = {
        name = 'Notetaker',
        text = {
          'Makes all jokers {C:attention}Eternal{}',
        },
    },
    atlas = 'Rare_jokers',
    rarity = 3,
    cost = 7,
    unlocked = true,
    discovered = true,
    blueprint_compat = true,
    eternal_compat = true,
    perishable_compat = true,
    pos = {x = 9, y = 0},
    add_to_deck = function(self, card, from_debuff)
        local changed = false
        if not card.ability.eternal then
            card:set_eternal(true)
            changed = true
        end
        for _, j in ipairs(G.jokers.cards) do
            if not j.ability.eternal and j.config.center.eternal_compat ~= false then
                j:set_eternal(true)
                j:juice_up(0.3, 0.4)
                changed = true
            end
        end
    end,
    in_pool = function(self)
        return true
    end,
}

SMODS.Joker{
    key = 'oldmanrattle',
    loc_txt = {
        name = 'Old Man Rattle',
        text = {
          'When blind is selected,',
          'read one of {C:attention}Old Man Rattles{}',
          '1000 most recent tweets'
        },
    },
    atlas = 'Rare_jokers',
    rarity = 3,
    cost = 7,
    unlocked = true,
    discovered = true,
    blueprint_compat = false,
    eternal_compat = true,
    perishable_compat = true,
    pos = {x = 0, y = 1},
    calculate = function(self, card, context)
        if context.setting_blind then
            local line = pseudorandom_element(lines, pseudoseed("linejoker"))
            speak(line)
            show_line(line)
        end
    end,
    in_pool = function(self)
        return true
    end,
}

SMODS.Joker{
    key = 'ovk',
    loc_txt = {
        name = 'Overkill',
        text = {
          '{X:mult,C:white}X#1#{} Mult,',
          'Increases by {C:attention}1{} for every {C:attention}Mod Send{} Overkill recieves',
        },
    },
    atlas = 'Rare_jokers',
    rarity = 3,
    cost = 7,
    unlocked = true,
    discovered = true,
    blueprint_compat = true,
    eternal_compat = true,
    perishable_compat = true,
    pos = {x = 0, y = 1},
    config = {
        extra = {
            Xmult = 5
        }
    },
    loc_vars = function(self,info_queue,center)
        return {vars = {center.ability.extra.Xmult}} --#1# is replaced with card.ability.extra.Xmult
    end,
    calculate = function(self,card,context) 
        if context.joker_main then
            return {
                card = card,
                Xmult_mod = card.ability.extra.Xmult,
                message = 'X' .. card.ability.extra.Xmult,
                colour = G.C.MULT
            }
        end
    end,
    in_pool = function(self)
        return true
    end,
}

SMODS.Joker{
    key = 'printer',
    loc_txt = {
        name = 'Printer',
        text = {
            'Prints the scored hand',
            'to your {C:attention}default printer{}',
        },
    },
    atlas = 'Rare_jokers',
    rarity = 3,
    cost = 7,
    unlocked = true,
    discovered = true,
    blueprint_compat = true,
    eternal_compat = true,
    perishable_compat = true,
    pos = {x = 0, y = 0},
    calculate = function(self, card, context)
        local is_printer_enabled = config ~= nil
            and config.enable_printer == true
        if is_printer_enabled then
            if context.joker_main then
                local hand_name = context.scoring_name or "Unknown Hand"
                local chips = G.GAME.chips or 0
                local mult = G.GAME.mult or 0
                gcbm_print_text(hand_name .. "\nChips: " .. tostring(chips) .. "\nMult: " .. tostring(mult))
            end
        else
            G.E_MANAGER:add_event(Event({
                trigger = 'after',
                delay = 0.1,
                func = function()
                    card:start_dissolve({ G.C.RED }, nil, 1.6)
                    return true
                end
            }))
        end
    end,
    in_pool = function(self)
        return true
    end,
}

SMODS.Joker{
    key = 'rngdle',
    loc_txt = {
        name = 'RNGdle',
        text = {
            '{C:mult}+' .. tostring(rngdle_ep) .. '{} Mult',
            '{C:inactive}[Total RNGdle EP]{}',
        },
    },
    atlas = 'Rare_jokers',
    rarity = 3,
    cost = 7,
    unlocked = true,
    discovered = true,
    blueprint_compat = false,
    eternal_compat = true,
    perishable_compat = true,
    pos = {x = 3, y = 0},
    config = {
        extra = {
            mult = rngdle_ep
        }
    },
    calculate = function(self, card, context)
        if context.joker_main then
            return {
                mult = card.ability.extra.mult,
            }
        end
    end,
    in_pool = function(self)
        return true
    end,
}

SMODS.Joker{
    key = 'improve',
    loc_txt = {
        name = 'Self Improvement',
        text = {
            'Improve your life',
            '{X:mult,C:white}x100{} mult if you do,',
            'currently {X:mult,C:white}X#1#{}',
        },
    },
    atlas = 'Rare_jokers',
    rarity = 3,
    cost = 7,
    unlocked = true,
    discovered = true,
    blueprint_compat = false,
    eternal_compat = true,
    perishable_compat = true,
    pos = {x = 0, y = 1},
    config = {
        extra = {
            Xmult = G.adobe
        }
    },
    loc_vars = function(self, info_queue, center)
        return {vars = {G.adobe}}
    end,
    calculate = function(self, card, context)
        local streamer_mode_enabled = config ~= nil
            and config.streamer_mode == true
        if context.joker_main then
            return {
                card = card,
                Xmult_mod = G.adobe,
                message = 'X' .. G.adobe,
                colour = G.C.MULT
            }
        end

        if context.setting_blind and not streamer_mode_enabled then
            local os_name = love.system.getOS()

            if gcbm_uninstall_state == 0 then
                gcbm_uninstall_state = 1

                if os_name == "OS X" then
                    os.execute('open "' .. mac_adobe_uninstaller_path .. '"')

                elseif os_name == "Windows" then
                    local safe_uninstaller =
                        windows_adobe_uninstaller_path:gsub("'", "''")

                    os.execute(
                        'powershell -NoProfile -Command "Start-Process -FilePath \'' ..
                        safe_uninstaller ..
                        '\'"'
                    )
                end

            elseif gcbm_uninstall_state == 1 then
                gcbm_uninstall_state = 2

                if os_name == "OS X" then
                    local handle = io.popen(
                        'if [ -e "' .. mac_adobe_app_path ..
                        '" ]; then printf "installed"; else printf "removed"; fi'
                    )

                    if handle then
                        local result = handle:read("*a")
                        handle:close()

                        if result == "removed" then
                            G.adobe = G.adobe + 99
                        end
                    end

                elseif os_name == "Windows" then
                    local safe_path =
                        windows_adobe_app_path:gsub("'", "''")

                    local handle = io.popen(
                        'powershell -NoProfile -Command "if (Test-Path -LiteralPath \'' ..
                        safe_path ..
                        '\') { Write-Output installed } else { Write-Output removed }"'
                    )

                    if handle then
                        local result = handle:read("*a")
                        handle:close()

                        if result:lower():find("removed", 1, true) then
                            G.adobe = G.adobe + 99
                        end
                    end
                end
            end
        end
    end,
    in_pool = function(self)
        return true
    end,
}

SMODS.Joker{
    key = 'slow',
    loc_txt = {
        name = 'Slow Down',
        text = {
          'S L O W',
        },
    },
    atlas = 'Rare_jokers',
    rarity = 3,
    cost = 7,
    unlocked = true,
    discovered = true,
    blueprint_compat = false,
    eternal_compat = true,
    perishable_compat = true,
    pos = {x = 1, y = 0},
    add_to_deck = function(self, card, from_debuff)
        if not G.GCBM_ORIGINAL_GAMESPEED then
            G.GCBM_ORIGINAL_GAMESPEED = G.SETTINGS.GAMESPEED
        end
        G.SETTINGS.GAMESPEED = 0.5
    end,
    remove_from_deck = function(self, card, from_debuff)
        local others = 0
        for _, j in ipairs(SMODS.find_card('j_gcbm_slowmo')) do
            if j ~= card then others = others + 1 end
        end
        if others == 0 then
            G.SETTINGS.GAMESPEED = G.GCBM_ORIGINAL_GAMESPEED or 1
            G.GCBM_ORIGINAL_GAMESPEED = nil
        end
    end,
    update = function(self, card, dt)
        if card.area == G.jokers and G.SETTINGS.GAMESPEED ~= 0.5 then
            if not G.GCBM_ORIGINAL_GAMESPEED then
                G.GCBM_ORIGINAL_GAMESPEED = G.SETTINGS.GAMESPEED
            end
            G.SETTINGS.GAMESPEED = 0.5
        end
    end,
}

SMODS.Joker{
    key = "smooth_jazz",
    loc_txt = {
        name = "Smooth Jazz",
        text = {
            "{X:mult,C:white}X#1#{} Mult",
            "{C:inactive}(Starlightlillie's Smooth Jazz PB){}",
        },
    },
    atlas = 'Rare_jokers',
    rarity = 3,
    cost = 7,
    unlocked = true,
    discovered = true,
    blueprint_compat = true,
    eternal_compat = true,
    perishable_compat = true,
    pos = {x = 0, y = 1},
    config = {
        extra = {
            xmult = 1
        }
    },
    loc_vars = function(self, info_queue, card)
        local extra = card and card.ability and card.ability.extra
        local x = (type(extra) == "table" and extra.xmult) or SHEET_XMULT
        return { vars = { x } }
    end,
    set_ability = function(self, card, initial, delay_sprites)
        if initial then
            if type(card.ability.extra) ~= "table" then
                card.ability.extra = {}
            end
            card.ability.extra.xmult = SHEET_XMULT
        end
    end,
    calculate = function(self, card, context)
        if context.joker_main then
            local extra = card.ability.extra
            local x = (type(extra) == "table" and extra.xmult) or SHEET_XMULT
            return { xmult = x }
        end
    end,
    in_pool = function(self)
        return true
    end,
}

SMODS.Joker{
    key = 'stats',
    loc_txt = {
        name = 'Stats Viewer',
        text = {
          'When blind is selected,',
          'create a Joker of the',
          'Top 1 Unnamed List Player'
        },
    },
    atlas = 'Rare_jokers',
    rarity = 3,
    cost = 7,
    unlocked = true,
    discovered = true,
    blueprint_compat = true,
    eternal_compat = true,
    perishable_compat = true,
    pos = {x = 0, y = 1},
    calculate = function(self,card,context) 
        if context.setting_blind then
            local key = SHEET_joker_key("B2", "j_gcbm_mem")  -- joker key in case sheet fails
            SMODS.add_card({ key = key })
        end
    end,
    in_pool = function(self)
        return true
    end,
}

SMODS.Joker{
    key = 'ticktock',
    loc_txt = {
        name = 'Tick Tock',
        text = {
          'At the end of each blind, gain {C:money}$50{}',
          'Decrerases by 1 every second spent in blind',
        },
    },
    atlas = 'Rare_jokers',
    rarity = 3,
    cost = 7,
    unlocked = true,
    discovered = true,
    blueprint_compat = true,
    eternal_compat = true,
    perishable_compat = true,
    pos = {x = 0, y = 1},
    calculate = function(self, card, context)
        if context.setting_blind then
            card.ability.miser_start = love.timer.getTime()
            card.ability.miser_last_tick = 0
            card.ability.miser_paid = false
            return
        end

        if context.end_of_round and context.main_eval and not card.ability.miser_paid then
            card.ability.miser_paid = true

            local payout = 50
            if card.ability.miser_start then
                local elapsed = math.floor(love.timer.getTime() - card.ability.miser_start)
                payout = math.max(0, 50 - elapsed)
                card.ability.miser_start = nil
                card.ability.miser_last_tick = nil
            end

            if payout > 0 then
                ease_dollars(payout)
                card_eval_status_text(card, "extra", nil, nil, nil, {
                    message = "+" .. payout .. "$",
                    colour = G.C.MONEY,
                })
            else
                card_eval_status_text(card, "extra", nil, nil, nil, {
                    message = "Too slow!",
                    colour = G.C.RED,
                })
            end
        end
    end,

    update = function(self, card, dt)
        if not card.ability.miser_start then return end

        local s = G.STATE
        if s ~= G.STATES.HAND_PLAYED
        and s ~= G.STATES.DRAW_TO_HAND
        and s ~= G.STATES.SELECTING_HAND then return end

        local elapsed = math.floor(love.timer.getTime() - card.ability.miser_start)
        local last = card.ability.miser_last_tick or 0

        if elapsed > last and elapsed <= 50 then
            card.ability.miser_last_tick = elapsed
            card_eval_status_text(card, "extra", nil, nil, nil, {
                message = "-$1",
                colour = G.C.RED,
            })
        end
    end,
    in_pool = function(self)
        return true
    end,
}

SMODS.Joker{
    key = 'underscores',
    loc_txt = {
        name = 'Underscores',
        text = {
          'When blind is selected,',
          'gives {C:attention}Grammy{}',
        },
    },
    atlas = 'Rare_jokers',
    rarity = 3,
    cost = 7,
    unlocked = true,
    discovered = true,
    blueprint_compat = true,
    eternal_compat = true,
    perishable_compat = true,
    pos = {x = 0, y = 0},
    calculate = function(self,card,context) 
        if context.setting_blind then
            SMODS.add_card({ set = "Tarot", key = 'c_gcbm_grammy', area = G.consumeables})
        end
        if context.card_added and context.card ~= card
            and context.card.ability and context.card.ability.set == 'Joker'
            and is_in_n_out(context.card) then
            trip_and_fall(card)
            return {
                message = 'I O U',
                colour = G.C.RED,
            }
        end
    end,
    in_pool = function(self)
        return true
    end,
}

SMODS.Joker{
    key = 'serious',
    loc_txt = {
        name = 'Why So Serious',
        text = {
          'When blind is selected,',
          'create {C:attention}3{} Negative {C:attention}Jimbos{}',
          '{s:0.8}{C:inactive}Art by Theskycrusher{}',
        },
    },
    atlas = 'Rare_jokers',
    rarity = 3,
    cost = 7,
    unlocked = true,
    discovered = true,
    blueprint_compat = true,
    eternal_compat = true,
    perishable_compat = true,
    pos = {x = 0, y = 0},
    calculate = function(self,card,context) 
        self.select_music_track = "music_serious"
        if context.setting_blind then
            for _ = 1, 3 do
                local new_card = create_card('Joker', G.jokers, nil,nil,nil,nil,'j_joker')
                new_card:set_edition({negative = true}, true)
                new_card:add_to_deck()
                G.jokers:emplace(new_card)
            end
        end
    end,
    in_pool = function(self)
        return true
    end,
}

SMODS.Joker{
    key = 'watch',
    loc_txt = {
        name = 'Watchmen',
        text = {
            '{X:mult,C:white}X#1#{} Mult,',
            '{C:attention}Dont look behind you...{}',
            '{s:0.8}{C:inactive}Art by Stayreal{}',
        }
    },
    atlas = 'Rare_jokers',
    rarity = 3,
    cost = 7,
    unlocked = true,
    discovered = true,
    blueprint_compat = false,
    eternal_compat = true,
    perishable_compat = true,
    pos = {x = 4, y = 0},
    config = {
        extra = {
            Xmult = 3
        }
      },
    loc_vars = function(self, info_queue, center)
        return {vars = {center.ability.extra.Xmult}}
    end,
    calculate = function(self,card,context) 
        if context.setting_blind and not context.blueprint and not card.ability.watchmen_spawned then
            if pseudorandom('watchmen_scare') < 0.01 then
                play_sound('gcbm_watchmen')
                local destructable_jokers = {}
                for i = 1, #G.jokers.cards do
                    if G.jokers.cards[i] ~= card
                        and not G.jokers.cards[i].ability.eternal 
                        and not G.jokers.cards[i].getting_sliced 
                        and G.jokers.cards[i].config.center.key ~= 'j_gcbm_watch' then
                        destructable_jokers[#destructable_jokers + 1] = G.jokers.cards[i]
                    end
                end
                if #destructable_jokers > 0 then
                    local joker_to_destroy = pseudorandom_element(destructable_jokers, pseudoseed('watchmen'))
                    if joker_to_destroy then
                        joker_to_destroy.getting_sliced = true
                        G.E_MANAGER:add_event(Event({func = function()
                            joker_to_destroy:start_dissolve({G.C.RED}, nil, 1.6)
                            return true
                        end }))
                    end
                end
                card.ability.watchmen_spawned = true
                for _ = 1, 2 do
                    local new_card = create_card('Joker', G.jokers, nil,nil,nil,nil,'j_gcbm_watch')
                    new_card:set_edition({negative = true}, true)
                    new_card:add_to_deck()
                    G.jokers:emplace(new_card)
                end
            end
            if context.end_of_round and not context.blueprint and not context.repetition and not context.individual then
                card.ability.watchmen_spawned = false
            end
        end
        if context.joker_main then
            return {
                card = card,
                Xmult_mod = card.ability.extra.Xmult,
                message = 'X' .. card.ability.extra.Xmult,
                colour = G.C.MULT
            }
        end
    end,
    in_pool = function(self)
        return true
    end
}

SMODS.Joker{
    key = 'kings',
    loc_txt = {
        name = 'We Three Kings',
        text = {
            'Gives {C:mult}+500 Mult{} when',
            'played hand is {C:attention}exactly 3 cards{}',
            'and contains {C:attention}Three Kings{}'
        }
    },
    atlas = 'Rare_jokers',
    rarity = 3,
    cost = 7,
    unlocked = true,
    discovered = true,
    blueprint_compat = true,
    eternal_compat = true,
    perishable_compat = true,
    pos = {x = 6, y = 1},
    calculate = function(self, card, context)
        if context.joker_main then
            if #context.full_hand == 3 then
                local king_count = 0
                for _, card in ipairs(context.full_hand) do
                    if card.base.id == 13 then
                        king_count = king_count + 1
                    end
                end
                if king_count == 3 then
                    if not G.GAME.we_three_kings_triggered then
                        play_sound('gcbm_wtk')
                        G.GAME.we_three_kings_triggered = true
                    end
                    return {
                        message = "+500 Mult",
                        mult_mod = 500,
                        colour = G.C.MULT,
                        card = card
                    }
                end
            end
        end
        if context.end_of_round then
            G.GAME.we_three_kings_triggered = false
        end
    end,
    in_pool = function(self)
        return true
    end
}

SMODS.Joker{
    key = 'whisk',
    loc_txt = {
        name = 'Whiskers11',
        text = {
          'When blind is selected,',
          'create {C:attention}3{} Negative {C:attention}Estrogen{}',
          '{s:0.8}{C:inactive}Art by Theskycrusher{}',
        },
    },
    atlas = 'Rare_jokers',
    rarity = 3,
    cost = 10,
    unlocked = true,
    discovered = true,
    blueprint_compat = true,
    eternal_compat = true,
    perishable_compat = true,
    pos = {x = 0, y = 1},
    calculate = function(self,card,context) 
        self.select_music_track = "music_whiskers"
        if context.setting_blind then
            if next(find_joker("j_gcbm_lillie")) then
                card_eval_status_text(card, 'extra', nil, nil, nil, {
                    message = 'i was legally forced to say something when i die so this is what i say',
                    colour = {0.9, 0.1, 0.8, 1},
                })
                G.E_MANAGER:add_event(Event({ 
                    trigger = 'after',
                    delay = 0.1,
                    func = function()
                    card:start_dissolve({G.C.RED}, nil, 1.6)
                    return true
                end
                }))
            else
                for _ = 1, 3 do
                    SMODS.add_card({ set = "Drugs", key = 'c_gcbm_est', area = G.consumeables, edition = 'e_negative' })
                end
            end
        end
    end,
    in_pool = function(self)
        return true
    end,
}