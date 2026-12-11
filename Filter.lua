-- FluffYouBlizzard: the whole decision, with no WoW API in it so it can be run and
-- tested outside the game.

local _, ns = ...
if type(ns) ~= "table" then ns = nil end
local Lex = (ns and ns.Lexicon) or require("Lexicon")
local M = { Lexicon = Lex }

local DEFAULT_WINDOW = 4

local function hash(s)
  local h = 5381
  for i = 1, #s do h = (h * 33 + s:byte(i)) % 2147483647 end
  return h
end

local function pick(pool, seed)
  return pool[(seed % #pool) + 1]
end

local function matchCase(orig, repl)
  if #orig > 1 and orig == orig:upper() and orig ~= orig:lower() then
    return repl:upper()
  end
  local head = orig:sub(1, 1)
  if head == head:upper() and head ~= head:lower() then
    return repl:sub(1, 1):upper() .. repl:sub(2)
  end
  return repl
end

local function tokenize(s)
  local toks, i = {}, 1
  while true do
    local a, b = s:find("[%a][%a'%-]*", i)
    if not a then break end
    toks[#toks + 1] = { s = a, e = b, raw = s:sub(a, b), low = s:sub(a, b):lower() }
    i = b + 1
  end
  return toks
end

-- Character ranges that belong to escape sequences and hyperlinks. An item
-- called "Trash Heap" must survive untouched.
local function linkRanges(s)
  local r, i = {}, 1
  while true do
    local a, b = s:find("|%a", i)
    if not a then break end
    local code = s:sub(a + 1, a + 1)
    local stop
    if code == "H" then
      stop = s:find("|h", a + 2, true)
      stop = stop and (s:find("|h", stop + 2, true) or stop) or nil
      stop = stop and stop + 1 or #s
    elseif code == "T" then
      stop = s:find("|t", a + 2, true)
      stop = stop and stop + 1 or #s
    else
      stop = a + 1
    end
    r[#r + 1] = { a, stop }
    i = stop + 1
  end
  return r
end

local function words(phrase)
  local out = {}
  for w in phrase:gmatch("[%a'%-]+") do out[#out + 1] = w:lower() end
  return out
end

local function phraseAt(toks, i, pw)
  for k = 1, #pw do
    local t = toks[i + k - 1]
    if not t or t.low ~= pw[k] then return false end
  end
  return true
end

local function markSafe(toks, phrases)
  for _, p in ipairs(phrases) do
    local pw = words(p)
    if #pw > 0 then
      for i = 1, #toks - #pw + 1 do
        if phraseAt(toks, i, pw) then
          for k = 0, #pw - 1 do toks[i + k].safe = true end
        end
      end
    end
  end
end

local function phraseMatches(toks, phrase)
  local pw = words(phrase)
  local out = {}
  if #pw == 0 then return out, 0 end
  for i = 1, #toks - #pw + 1 do
    if phraseAt(toks, i, pw) then out[#out + 1] = i end
  end
  return out, #pw
end

-- A target word owned by the speaker ("my dps", "our tank") is not a target.
local function isTarget(toks, j)
  if not Lex.target[toks[j].low] then return false end
  local prev = toks[j - 1]
  if prev and Lex.selfword[prev.low] then return false end
  return true
end

-- Walk outwards; the first person-word found decides. Self means leave it be.
local function nearestPerson(toks, i, window)
  for d = 1, window do
    for _, j in ipairs({ i - d, i + d }) do
      local t = toks[j]
      if t then
        if Lex.selfword[t.low] then return "self" end
        if isTarget(toks, j) then return "other" end
      end
    end
  end
  return nil
end

local function negated(toks, i)
  for d = 1, 2 do
    local t = toks[i - d]
    if t and Lex.negator[t.low] then return true end
  end
  return false
end

function M.scan(text, cfg)
  cfg = cfg or {}
  local window = cfg.window or DEFAULT_WINDOW
  local pej = Lex.pej
  local hits = {}

  if type(text) ~= "string" or text == "" then return "pass", text, hits end

  local toks = tokenize(text)
  if #toks == 0 then return "pass", text, hits end

  for _, range in ipairs(linkRanges(text)) do
    for _, t in ipairs(toks) do
      if t.s >= range[1] and t.e <= range[2] then t.safe = true end
    end
  end

  markSafe(toks, Lex.safePhrase)
  markSafe(toks, cfg.extraSafe or {})

  local seed = hash(text)
  local edits = {}

  -- Phrase swaps run first, longest phrase first so "shut the fuck up" wins
  -- over "shut up". Tokens they consume are skipped by the word pass.
  local phrases = {}
  for phrase, repl in pairs(Lex.swapPhrases) do
    phrases[#phrases + 1] = { phrase, repl }
  end
  for _, phrase in ipairs(Lex.userSwap) do
    phrases[#phrases + 1] = { phrase, Lex.userSwapDefault }
  end
  for _, phrase in ipairs(cfg.userSwap or {}) do
    phrases[#phrases + 1] = { phrase, cfg.userSwapDefault or Lex.userSwapDefault }
  end
  table.sort(phrases, function(a, b) return #a[1] > #b[1] end)

  for _, pr in ipairs(phrases) do
    local starts, n = phraseMatches(toks, pr[1])
    for _, i in ipairs(starts) do
      local clean = true
      for k = 0, n - 1 do
        if toks[i + k].safe or toks[i + k].done then clean = false end
      end
      if clean then
        for k = 0, n - 1 do toks[i + k].done = true end
        local a, b = toks[i], toks[i + n - 1]
        edits[#edits + 1] = { s = a.s, e = b.e, text = matchCase(a.raw, pr[2]) }
        hits[#hits + 1] = { word = pr[1], into = pr[2], pos = "phrase" }
      end
    end
  end

  for i, t in ipairs(toks) do
    local e = pej[t.low] or (cfg.extraPej and cfg.extraPej[t.low])
    if e and not t.safe and not t.done then
      local fire = not negated(toks, i)
      if fire then
        local scope = e.scope or Lex.SCOPE.TARGETED
        if scope ~= Lex.SCOPE.ALWAYS then
          local who = nearestPerson(toks, i, window)
          if scope == Lex.SCOPE.TARGETED then
            fire = (who == "other")
          else
            fire = (who ~= "self")
          end
        end
      end
      if fire then
        local repl
        if Lex.wordSwap[t.low] then
          repl = Lex.wordSwap[t.low]
        elseif e.pos == Lex.POS.VERB and Lex.verbMap[t.low] then
          repl = Lex.verbMap[t.low]
        else
          local pool = Lex.friendly[e.pos] or Lex.friendly.adj
          repl = pick(pool, seed + i * 7919)
        end
        repl = matchCase(t.raw, repl)
        edits[#edits + 1] = { s = t.s, e = t.e, text = repl }
        hits[#hits + 1] = { word = t.raw, into = repl, pos = e.pos }
      end
    end
  end

  if #edits == 0 then return "pass", text, hits end

  local out = text
  for k = #edits, 1, -1 do
    local ed = edits[k]
    out = out:sub(1, ed.s - 1) .. ed.text .. out:sub(ed.e + 1)
  end
  return "swap", out, hits
end

if ns then ns.Filter = M end
return M
