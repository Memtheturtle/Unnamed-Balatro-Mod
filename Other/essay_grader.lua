local M = {}

M.PASS_SCORE = 7
M.MIN_WORDS = 100

M.PROMPTS = {
  { text = "Is a hot dog a sandwich? Defend your answer.",
    keywords = { "hot", "dog", "sandwich", "bread", "bun", "meat" } },
  { text = "Should pineapple be allowed on pizza?",
    keywords = { "pineapple", "pizza", "topping", "sweet", "cheese" } },
  { text = "Is gambling ever a good idea? Use Balatro as evidence.",
    keywords = { "gambling", "risk", "luck", "odds", "balatro", "cards" } },
  { text = "Describe why the printing press changed the world.",
    keywords = { "printing", "press", "books", "knowledge", "literacy", "information" } },
  { text = "Argue for or against homework.",
    keywords = { "homework", "students", "school", "learning", "teachers" } },
  { text = "What makes a game fun?",
    keywords = { "game", "fun", "player", "challenge", "reward", "choices" } },
  { text = "Should cats or dogs be considered the better pet?",
    keywords = { "cats", "dogs", "pet", "owner", "animal", "companion" } },
  { text = "Is cereal a soup? Defend your answer.",
    keywords = { "cereal", "soup", "milk", "bowl", "liquid", "spoon" } },
  { text = "Would you rather fight one horse-sized duck or a hundred duck-sized horses?",
    keywords = { "duck", "ducks", "horse", "horses", "fight", "size" } },
  { text = "Argue that a straw has either one hole or two.",
    keywords = { "straw", "hole", "holes", "tube", "topology", "one", "two" } },
  { text = "Is water wet?",
    keywords = { "water", "wet", "liquid", "surface", "molecules", "touch" } },
  { text = "Should socks be sold individually instead of in pairs?",
    keywords = { "socks", "sock", "pairs", "pair", "feet", "lost", "drawer" } },
  { text = "Is it ever acceptable to put ketchup on a steak?",
    keywords = { "ketchup", "steak", "sauce", "chef", "flavor", "meat" } },
  { text = "Make the case for or against the existence of Monday.",
    keywords = { "monday", "week", "weekend", "work", "calendar", "days" } },
  { text = "Is a Pop-Tart a ravioli?",
    keywords = { "pop", "tart", "ravioli", "pastry", "filling", "dough" } },
  { text = "Is a flush better than a straight? Argue using strategy.",
    keywords = { "flush", "straight", "hand", "hands", "chips", "strategy", "odds" } },
  { text = "Should Jokers be considered fair business partners?",
    keywords = { "joker", "jokers", "partner", "business", "cards", "deal" } },
  { text = "Explain why the house always wins, and whether that is fair.",
    keywords = { "house", "casino", "odds", "wins", "edge", "gambling", "fair" } },
  { text = "Is it smarter to play it safe or go all in?",
    keywords = { "safe", "risk", "reward", "all", "gamble", "choice", "outcome" } },
  { text = "Is difficulty or accessibility more important in game design?",
    keywords = { "difficulty", "accessibility", "design", "players", "challenge", "game" } },
  { text = "Are roguelikes addictive by design, and is that a problem?",
    keywords = { "roguelike", "roguelikes", "addictive", "runs", "players", "design", "loop" } },
  { text = "Does luck or skill matter more in a card game?",
    keywords = { "luck", "skill", "cards", "game", "random", "strategy", "player" } },
  { text = "Describe a skill everyone should learn and why.",
    keywords = { "skill", "learn", "everyone", "life", "practice", "useful", "important" } },
  { text = "Is failure the best teacher?",
    keywords = { "failure", "mistakes", "learn", "teacher", "success", "lesson", "experience" } },
  { text = "What is the most underrated invention in history?",
    keywords = { "invention", "history", "invented", "people", "world", "technology", "changed" } },
  { text = "Is it better to be a generalist or a specialist?",
    keywords = { "generalist", "specialist", "skills", "expert", "career", "broad", "focus" } },
  { text = "Does money buy happiness?",
    keywords = { "money", "happiness", "wealth", "happy", "rich", "income", "life" } },
  { text = "Is nostalgia a good thing or a trap?",
    keywords = { "nostalgia", "past", "memories", "present", "childhood", "remember", "future" } },
  { text = "Should you always tell the truth, even when it hurts?",
    keywords = { "truth", "honesty", "lie", "lying", "hurt", "trust", "feelings" } },
  { text = "Describe the perfect day, then explain why it would not stay perfect if repeated.",
    keywords = { "perfect", "day", "repeat", "repeated", "boring", "novelty", "enjoy" } },
}

local STOP = {}
for w in ([[the a an and or but of to in on at for with as is are was were be been it
this that these those i you he she we they not have has had do does did so if then
than there their from by about which who what when where why how can could would
should will just more most very also my your our its his her them]]):gmatch("%a+") do
  STOP[w] = true
end

local TRANSITIONS = {
  "however", "therefore", "moreover", "furthermore", "although", "because",
  "consequently", "meanwhile", "instead", "similarly", "nevertheless",
  "ultimately", "additionally", "thus", "whereas", "despite", "overall", "finally",
}

function M.random_prompt()
  return M.PROMPTS[math.random(#M.PROMPTS)]
end

local function tokenize(text)
  local words = {}
  for w in text:lower():gmatch("[%a']+") do
    words[#words + 1] = w
  end
  return words
end

local function split_sentences(text)
  local out = {}
  for s in text:gmatch("[^%.!%?]+[%.!%?]*") do
    local trimmed = s:match("^%s*(.-)%s*$")
    local count = 0
    for _ in trimmed:gmatch("[%a']+") do count = count + 1 end
    if count > 0 then
      out[#out + 1] = { text = trimmed, words = count }
    end
  end
  return out
end

local function count_paragraphs(text)
  local n = 0
  for line in text:gmatch("[^\n]+") do
    if line:match("%S") then n = n + 1 end
  end
  return n
end

local function stddev(values, mean)
  local sum = 0
  for _, v in ipairs(values) do sum = sum + (v - mean) ^ 2 end
  return math.sqrt(sum / #values)
end

function M.grade(text, prompt)
  text = text or ""
  local words = tokenize(text)
  local n = #words
  local fails = {}
  local score = 0

  local function fail(msg) fails[#fails + 1] = msg end

  if n < M.MIN_WORDS then
    return {
      pass = false, score = 0,
      feedback = ("Too short. %d/%d words. Develop your ideas."):format(n, M.MIN_WORDS),
      details = { words = n },
    }
  end

  local stop_hits, letters = 0, 0
  for _, w in ipairs(words) do
    if STOP[w] then stop_hits = stop_hits + 1 end
    letters = letters + #w
  end
  local stop_ratio = stop_hits / n
  local avg_word_len = letters / n
  if stop_ratio < 0.2 or stop_ratio > 0.65 or avg_word_len < 3 or avg_word_len > 8 then
    return {
      pass = false, score = 0,
      feedback = "This doesn't read like an essay. Write real sentences.",
      details = { stop_ratio = stop_ratio, avg_word_len = avg_word_len },
    }
  end

  if n >= 150 then score = score + 2
  else score = score + 1; fail("Aim for 150+ words.") end

  local seen, unique, sample = {}, 0, math.min(n, 200)
  for i = 1, sample do
    if not seen[words[i]] then seen[words[i]] = true; unique = unique + 1 end
  end
  local ttr = unique / sample
  if ttr >= 0.55 then score = score + 2
  elseif ttr >= 0.45 then score = score + 1; fail("Vary your word choice.")
  else fail("Too repetitive. Vary your vocabulary.") end

  local sentences = split_sentences(text)
  local lens, total = {}, 0
  for _, s in ipairs(sentences) do lens[#lens + 1] = s.words; total = total + s.words end
  local avg = total / math.max(#sentences, 1)
  if #sentences >= 5 and avg >= 8 and avg <= 28 then
    score = score + 1
  else
    fail("Your sentences are too few, too choppy, or run-on.")
  end
  if #sentences >= 3 and stddev(lens, avg) / avg >= 0.3 then
    score = score + 1
  else
    fail("Vary your sentence length.")
  end

  local caps_ok = 0
  for _, s in ipairs(sentences) do
    local first = s.text:match("^(%a)")
    if first and first:match("%u") then caps_ok = caps_ok + 1 end
  end
  if count_paragraphs(text) >= 2 and caps_ok / math.max(#sentences, 1) >= 0.7 then
    score = score + 1
  else
    fail("Use paragraphs and capitalize your sentences.")
  end

  local lower, found = text:lower(), 0
  for _, t in ipairs(TRANSITIONS) do
    if lower:find("%f[%a]" .. t .. "%f[%A]") then found = found + 1 end
  end
  if found >= 2 then score = score + 1
  else fail("Connect your ideas with transitions like 'however' or 'therefore'.") end

  if prompt and prompt.keywords then
    local hits = 0
    local wordset = {}
    for _, w in ipairs(words) do wordset[w] = true end
    for _, k in ipairs(prompt.keywords) do
      if wordset[k] then hits = hits + 1 end
    end
    if hits >= 2 then score = score + 1
    else fail("Stay on topic.") end
  else
    score = score + 1
  end

  local freq, max_freq = {}, 0
  for _, w in ipairs(words) do
    if not STOP[w] then
      freq[w] = (freq[w] or 0) + 1
      if freq[w] > max_freq then max_freq = freq[w] end
    end
  end
  local tri, tri_max = {}, 0
  for i = 1, n - 2 do
    local key = words[i] .. " " .. words[i + 1] .. " " .. words[i + 2]
    tri[key] = (tri[key] or 0) + 1
    if tri[key] > tri_max then tri_max = tri[key] end
  end
  if max_freq / n <= 0.06 and tri_max < 3 then
    score = score + 1
  else
    fail("You're repeating yourself.")
  end

  local passed = score >= M.PASS_SCORE
  local feedback
  if passed then
    feedback = ("Score %d/10. Acceptable. You may proceed."):format(score)
  else
    feedback = ("Score %d/10 (need %d). %s"):format(score, M.PASS_SCORE, fails[1] or "Try again.")
  end

  return {
    pass = passed, score = score, feedback = feedback,
    details = {
      words = n, ttr = ttr, sentences = #sentences, avg_sentence = avg,
      transitions = found, fails = fails,
    },
  }
end

return M
