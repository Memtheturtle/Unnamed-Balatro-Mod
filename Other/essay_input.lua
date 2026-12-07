local M = {}

M.active = false

local MAX_CHARS = 4000

local S = {}
local fonts = {}
local installed = false

local function get_font(size)
  size = math.floor(size)
  if not fonts[size] then
    fonts[size] = love.graphics.newFont(size)
  end
  return fonts[size]
end

local REPL = {
  ["\226\128\152"] = "'", ["\226\128\153"] = "'",
  ["\226\128\156"] = '"', ["\226\128\157"] = '"',
  ["\226\128\147"] = "-", ["\226\128\148"] = "-",
  ["\226\128\166"] = "...",
}

local function sanitize(s)
  s = s:gsub("\r\n", "\n")
  s = s:gsub("\r", "\n")
  s = s:gsub("\226\128[\147\148\152\153\156\157\166]", function(m) return REPL[m] end)
  s = s:gsub("\t", "  ")
  s = s:gsub("[^\n\32-\126]", "")
  return s
end


local function layout(text, font, maxw)
  local lines = {}
  local len = #text
  local pos = 1
  while true do
    local nl = text:find("\n", pos, true)
    local pe = nl and (nl - 1) or len
    if pe < pos then
      lines[#lines + 1] = { s = pos, e = pos - 1 }
    else
      local ls = pos
      while ls <= pe do
        local i, lastspace = ls, nil
        while i <= pe do
          if font:getWidth(text:sub(ls, i)) > maxw and i > ls then break end
          if text:sub(i, i) == " " then lastspace = i end
          i = i + 1
        end
        local le
        if i > pe then
          le = pe
        elseif text:sub(i, i) == " " then
          le = i
        elseif lastspace and lastspace >= ls then
          le = lastspace
        else
          le = i - 1
        end
        lines[#lines + 1] = { s = ls, e = le }
        ls = le + 1
      end
    end
    if not nl then break end
    pos = nl + 1
  end
  return lines
end
M._layout = layout

local function max_col(lines, idx)
  local l, nxt = lines[idx], lines[idx + 1]
  if nxt and nxt.s == l.e + 1 and l.e >= l.s then
    return l.e - 1
  end
  return l.e
end

local function cursor_line(lines, cur)
  local found = 1
  for i, l in ipairs(lines) do
    if cur >= l.s - 1 and cur <= l.e then found = i end
  end
  return found
end
M._cursor_line = cursor_line

local function col_from_x(lines, idx, x, font, text)
  local l = lines[idx]
  local hi = max_col(lines, idx)
  local best, bestd = l.s - 1, math.huge
  for c = l.s - 1, hi do
    local d = math.abs(font:getWidth(text:sub(l.s, c)) - x)
    if d < bestd then best, bestd = c, d end
  end
  return best
end

local function geom()
  local w, h = love.graphics.getDimensions()
  local base = math.max(14, math.floor(h / 40))
  local g = { w = w, h = h, base = base }
  g.body = get_font(base)
  g.title = get_font(base * 1.6)
  g.small = get_font(base * 0.8)
  g.lh = g.body:getHeight()
  g.pad = base
  g.inner = 8

  g.px, g.py = math.floor(w * 0.12), math.floor(h * 0.07)
  g.pw, g.ph = w - g.px * 2, h - g.py * 2

  g.title_y = g.py + g.pad
  g.prompt_y = g.title_y + g.title:getHeight() + math.floor(g.pad / 2)
  local _, plines = g.body:getWrap(S.prompt or "", g.pw - g.pad * 2)
  g.prompt_h = #plines * g.lh

  g.ta_x = g.px + g.pad
  g.ta_y = g.prompt_y + g.prompt_h + g.pad
  g.ta_w = g.pw - g.pad * 2

  g.btn_w, g.btn_h = base * 11, math.floor(base * 2.2)
  g.footer_h = math.floor(base * 3.4)
  g.ta_h = (g.py + g.ph - g.pad) - g.footer_h - g.ta_y
  g.footer_y = g.ta_y + g.ta_h + math.floor(g.pad / 2)

  g.text_w = g.ta_w - g.inner * 2 - 10 -- leave room for scrollbar
  g.rows = math.max(1, math.floor((g.ta_h - g.inner * 2) / g.lh))

  g.btn_x = g.px + g.pw - g.pad - g.btn_w
  g.btn_y = g.py + g.ph - g.pad - g.btn_h
  return g
end

local function get_layout(g)
  if S.dirty or S.lw ~= g.text_w or S.lf ~= g.body then
    S.lines = layout(S.text, g.body, g.text_w)
    S.lw, S.lf, S.dirty = g.text_w, g.body, false
    local n = 0
    for _ in S.text:gmatch("%S+") do n = n + 1 end
    S.words = n
  end
  return S.lines
end

local function clamp_scroll(g, lines)
  S.scroll = math.max(0, math.min(S.scroll, math.max(0, #lines - g.rows)))
end

local function ensure_visible()
  local g = geom()
  local lines = get_layout(g)
  local idx = cursor_line(lines, S.cur)
  if idx <= S.scroll then
    S.scroll = idx - 1
  elseif idx > S.scroll + g.rows then
    S.scroll = idx - g.rows
  end
  clamp_scroll(g, lines)
end


local function touch()
  S.blink_t = love.timer.getTime()
end

local function changed()
  S.dirty = true
  S.want_x = nil
  touch()
  ensure_visible()
end

local function moved(keep_x)
  if not keep_x then S.want_x = nil end
  touch()
  ensure_visible()
end

local function insert(str)
  str = sanitize(str)
  if str == "" then return end
  str = str:sub(1, math.max(0, MAX_CHARS - #S.text))
  if str == "" then return end
  S.text = S.text:sub(1, S.cur) .. str .. S.text:sub(S.cur + 1)
  S.cur = S.cur + #str
  changed()
end

local function is_space(c) return c:match("%s") ~= nil end

local function word_left(text, cur)
  local i = cur
  while i > 0 and is_space(text:sub(i, i)) do i = i - 1 end
  while i > 0 and not is_space(text:sub(i, i)) do i = i - 1 end
  return i
end

local function word_right(text, cur)
  local i, n = cur, #text
  while i < n and not is_space(text:sub(i + 1, i + 1)) do i = i + 1 end
  while i < n and is_space(text:sub(i + 1, i + 1)) do i = i + 1 end
  return i
end

local function move_vertical(dir)
  local g = geom()
  local lines = get_layout(g)
  local idx = cursor_line(lines, S.cur)
  local l = lines[idx]
  if not S.want_x then S.want_x = g.body:getWidth(S.text:sub(l.s, S.cur)) end
  local target = idx + dir
  if target < 1 then
    S.cur = 0
  elseif target > #lines then
    S.cur = #S.text
  else
    S.cur = col_from_x(lines, target, S.want_x, g.body, S.text)
  end
  moved(true)
end

local function ctrl_down()
  return love.keyboard.isDown("lctrl", "rctrl", "lgui", "rgui")
end


function M.close()
  if not M.active then return end
  M.active = false
  pcall(love.keyboard.setKeyRepeat, S.prev_repeat)
  pcall(love.keyboard.setTextInput, S.prev_textinput)
end

local function cancel()
  local cb = S.on_cancel
  M.close()
  if cb then pcall(cb) end
end

local function submit()
  local ok, result = pcall(S.grade, S.text)
  if not ok or type(result) ~= "table" then
    S.feedback = "Grader error: " .. tostring(result)
    S.feedback_bad = true
    return
  end
  S.attempts = S.attempts + 1
  if result.pass then
    local text, cb = S.text, S.on_pass
    M.close()
    if cb then cb(result, text) end
  else
    S.feedback = result.feedback or "Not good enough. Try again."
    S.feedback_bad = true
    if S.on_fail then pcall(S.on_fail, result, S.attempts) end
  end
end

function M.get_text() return S.text or "" end

function M.open(opts)
  if M.active then return end
  M.install()
  S = {
    text = opts.initial or "",
    prompt = opts.prompt or "",
    title = opts.title or "Essay",
    min_words = opts.min_words or 100,
    grade = opts.grade or function() return { pass = true } end,
    on_pass = opts.on_pass,
    on_fail = opts.on_fail,
    on_cancel = opts.on_cancel,
    cur = 0, scroll = 0, attempts = 0, words = 0,
    dirty = true,
    feedback = opts.hint or "Ctrl+Enter to submit.",
    feedback_bad = false,
    blink_t = love.timer.getTime(),
    prev_repeat = love.keyboard.hasKeyRepeat(),
    prev_textinput = love.keyboard.hasTextInput(),
  }
  S.text = sanitize(S.text)
  S.cur = #S.text
  love.keyboard.setKeyRepeat(true)
  love.keyboard.setTextInput(true)
  M.active = true
  ensure_visible()
end


local function on_keypressed(key)
  local ctrl = ctrl_down()
  local text, cur = S.text, S.cur

  if key == "backspace" then
    if cur > 0 then
      local from = ctrl and word_left(text, cur) or (cur - 1)
      S.text = text:sub(1, from) .. text:sub(cur + 1)
      S.cur = from
      changed()
    end

  elseif key == "delete" then
    if cur < #text then
      S.text = text:sub(1, cur) .. text:sub(cur + 2)
      changed()
    end

  elseif key == "left" then
    S.cur = ctrl and word_left(text, cur) or math.max(0, cur - 1)
    moved()

  elseif key == "right" then
    S.cur = ctrl and word_right(text, cur) or math.min(#text, cur + 1)
    moved()

  elseif key == "up" then
    move_vertical(-1)

  elseif key == "down" then
    move_vertical(1)

  elseif key == "pageup" or key == "pagedown" then
    local g = geom()
    for _ = 1, g.rows do move_vertical(key == "pageup" and -1 or 1) end

  elseif key == "home" or key == "end" then
    if ctrl then
      S.cur = (key == "home") and 0 or #text
    else
      local g = geom()
      local lines = get_layout(g)
      local idx = cursor_line(lines, cur)
      S.cur = (key == "home") and (lines[idx].s - 1) or max_col(lines, idx)
    end
    moved()

  elseif key == "return" or key == "kpenter" then
    if ctrl then submit() else insert("\n") end

  elseif key == "v" and ctrl then
    local ok, clip = pcall(love.system.getClipboardText)
    if ok and clip then insert(clip) end
  end
end

local function on_textinput(t)
  insert(t)
end

local function on_mousepressed(x, y, button)
  if button ~= 1 then return end
  local g = geom()
  if x >= g.btn_x and x <= g.btn_x + g.btn_w and y >= g.btn_y and y <= g.btn_y + g.btn_h then
    submit()
    return
  end
  if x >= g.ta_x and x <= g.ta_x + g.ta_w and y >= g.ta_y and y <= g.ta_y + g.ta_h then
    local lines = get_layout(g)
    local row = math.floor((y - g.ta_y - g.inner) / g.lh) + S.scroll + 1
    row = math.max(1, math.min(#lines, row))
    S.cur = col_from_x(lines, row, x - g.ta_x - g.inner, g.body, S.text)
    moved()
  end
end

local function on_wheelmoved(_, dy)
  local g = geom()
  local lines = get_layout(g)
  S.scroll = S.scroll - dy * 3
  clamp_scroll(g, lines)
end


function M.draw()
  if not M.active then return end
  local g = geom()
  local lines = get_layout(g)
  clamp_scroll(g, lines)

  love.graphics.push("all")
  love.graphics.origin()
  love.graphics.setCanvas()
  love.graphics.setShader()
  love.graphics.setScissor()
  love.graphics.setBlendMode("alpha")

  love.graphics.setColor(0, 0, 0, 0.8)
  love.graphics.rectangle("fill", 0, 0, g.w, g.h)
  love.graphics.setColor(0.10, 0.12, 0.16, 1)
  love.graphics.rectangle("fill", g.px, g.py, g.pw, g.ph, 12, 12)
  love.graphics.setColor(0.85, 0.30, 0.30, 1)
  love.graphics.setLineWidth(3)
  love.graphics.rectangle("line", g.px, g.py, g.pw, g.ph, 12, 12)

  love.graphics.setFont(g.title)
  love.graphics.setColor(1, 0.85, 0.4, 1)
  love.graphics.printf(S.title, g.px, g.title_y, g.pw, "center")
  love.graphics.setFont(g.body)
  love.graphics.setColor(0.95, 0.95, 0.95, 1)
  love.graphics.printf(S.prompt, g.ta_x, g.prompt_y, g.pw - g.pad * 2, "left")

  love.graphics.setColor(0.05, 0.06, 0.08, 1)
  love.graphics.rectangle("fill", g.ta_x, g.ta_y, g.ta_w, g.ta_h, 6, 6)
  love.graphics.setColor(0.4, 0.4, 0.5, 1)
  love.graphics.setLineWidth(1)
  love.graphics.rectangle("line", g.ta_x, g.ta_y, g.ta_w, g.ta_h, 6, 6)

  love.graphics.setScissor(g.ta_x + 1, g.ta_y + 1, g.ta_w - 2, g.ta_h - 2)
  local tx, ty = g.ta_x + g.inner, g.ta_y + g.inner
  if S.text == "" then
    love.graphics.setColor(0.5, 0.5, 0.55, 1)
    love.graphics.print("Start typing...", tx, ty)
  end
  love.graphics.setColor(0.92, 0.92, 0.92, 1)
  local last = math.min(#lines, S.scroll + g.rows)
  for i = S.scroll + 1, last do
    local l = lines[i]
    love.graphics.print(S.text:sub(l.s, l.e), tx, ty + (i - S.scroll - 1) * g.lh)
  end

  local blink_on = math.floor((love.timer.getTime() - S.blink_t) * 2) % 2 == 0
  local ci = cursor_line(lines, S.cur)
  if blink_on and ci > S.scroll and ci <= S.scroll + g.rows then
    local l = lines[ci]
    local cx = tx + g.body:getWidth(S.text:sub(l.s, S.cur))
    local cy = ty + (ci - S.scroll - 1) * g.lh
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.rectangle("fill", cx, cy, 2, g.lh)
  end
  love.graphics.setScissor()

  if #lines > g.rows then
    local track_h = g.ta_h - 8
    local thumb_h = math.max(16, track_h * g.rows / #lines)
    local max_scroll = #lines - g.rows
    local thumb_y = g.ta_y + 4 + (track_h - thumb_h) * (S.scroll / max_scroll)
    love.graphics.setColor(0.5, 0.5, 0.6, 0.8)
    love.graphics.rectangle("fill", g.ta_x + g.ta_w - 9, thumb_y, 5, thumb_h, 2, 2)
  end

  love.graphics.setFont(g.small)
  if S.words >= S.min_words then
    love.graphics.setColor(0.5, 0.9, 0.5, 1)
  else
    love.graphics.setColor(0.95, 0.75, 0.3, 1)
  end
  local counter = ("%d / %d words"):format(S.words, S.min_words)
  if S.attempts > 0 then counter = counter .. ("   |   Attempt %d"):format(S.attempts + 1) end
  love.graphics.print(counter, g.ta_x, g.footer_y)

  if S.feedback_bad then
    love.graphics.setColor(1, 0.45, 0.45, 1)
  else
    love.graphics.setColor(0.75, 0.75, 0.8, 1)
  end
  love.graphics.printf(S.feedback, g.ta_x, g.footer_y + g.small:getHeight() + 2,
    g.ta_w - g.btn_w - g.pad, "left")

  local mx, my = love.mouse.getPosition()
  local hover = mx >= g.btn_x and mx <= g.btn_x + g.btn_w and my >= g.btn_y and my <= g.btn_y + g.btn_h
  love.graphics.setColor(hover and 0.95 or 0.85, hover and 0.40 or 0.30, hover and 0.40 or 0.30, 1)
  love.graphics.rectangle("fill", g.btn_x, g.btn_y, g.btn_w, g.btn_h, 8, 8)
  love.graphics.setFont(g.body)
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.printf("Submit (Ctrl+Enter)", g.btn_x, g.btn_y + (g.btn_h - g.lh) / 2, g.btn_w, "center")

  love.graphics.pop()
end


function M.install()
  if installed then return end
  installed = true

  -- Swallow input while the essay is open. mousereleased is left alone so
  -- Balatro never misses the release of a click that started before opening.
  local function wrap(name, handler)
    local orig = love[name]
    love[name] = function(...)
      if M.active then
        if handler then handler(...) end
        return
      end
      if orig then return orig(...) end
    end
  end

  wrap("keypressed", on_keypressed)
  wrap("textinput", on_textinput)
  wrap("mousepressed", on_mousepressed)
  wrap("wheelmoved", on_wheelmoved)
  wrap("gamepadpressed", nil)

  -- Draw right before the frame is presented. Hooking love.draw conflicts
  -- with other code that re-wraps it (cat_jokers.lua), so we stay out of it.
  local present_ref = love.graphics.present
  ---@diagnostic disable-next-line: duplicate-set-field
  love.graphics.present = function(...)
    if M.active then
      local ok, err = pcall(M.draw)
      if not ok then
        pcall(love.graphics.pop)
        print("[Essay] draw error: " .. tostring(err))
        M.close()
      end
    end
    return present_ref(...)
  end
end

return M
