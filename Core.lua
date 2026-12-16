local ADDON, ns = ...
local Filter = ns.Filter
local Lex = ns.Lexicon

local C = {}
ns.Core = C

local DEFAULTS = {
  enabled = true,
  announce = false,
  selfMute = false,
  window = 4,
  channels = {
    SAY = true, YELL = true, PARTY = true, PARTY_LEADER = true,
    RAID = true, RAID_LEADER = true, RAID_WARNING = true,
    INSTANCE_CHAT = true, INSTANCE_CHAT_LEADER = true,
    GUILD = true, OFFICER = true, WHISPER = true, CHANNEL = true,
    BATTLEGROUND = true, BATTLEGROUND_LEADER = true,
    EMOTE = false, AFK = false, DND = false,
  },
  legacyHooks = false,
  extraPej = {},
  extraSafe = {},
  userSwap = {},
}

local function deepFill(dst, src)
  for k, v in pairs(src) do
    if type(v) == "table" then
      if type(dst[k]) ~= "table" then dst[k] = {} end
      deepFill(dst[k], v)
    elseif dst[k] == nil then
      dst[k] = v
    end
  end
end

local PREFIX = "|cff7fd4ffFYB|r: "
local lastNag = {}
function C.say(fmt, ...)
  local msg = select("#", ...) > 0 and fmt:format(...) or fmt
  local frame = DEFAULT_CHAT_FRAME or ChatFrame1
  frame:AddMessage(PREFIX .. msg)
end

function C.nag(key, fmt, ...)
  local now = (GetTime and GetTime()) or 0
  if lastNag[key] and now - lastNag[key] < 60 then return end
  lastNag[key] = now
  C.say(fmt, ...)
end

function C.cfg()
  return FluffYouBlizzardDB
end

local function touch()
  local db = FluffYouBlizzardDB
  if db then db.revision = (db.revision or 0) + 1 end
end
C.touch = touch

function C.scanCfg()
  local db = FluffYouBlizzardDB
  return {
    window = db.window,
    extraPej = db.extraPej,
    extraSafe = db.extraSafe,
    userSwap = db.userSwap,
    revision = db.revision or 0,
  }
end

function C.preview(text)
  local action, result, hits = Filter.scan(text, C.scanCfg())
  return action, result, hits
end

local function describe(hits)
  local parts = {}
  for _, h in ipairs(hits) do
    parts[#parts + 1] = ("%s>%s"):format(h.word, h.into or "?")
  end
  return table.concat(parts, ", ")
end

-- Counters only. Nothing typed is ever stored.
local function bump(key)
  local db = FluffYouBlizzardDB
  if not db then return end
  db.stats = db.stats or {}
  db.stats[key] = (db.stats[key] or 0) + 1
end
C.bump = bump

local clock = debugprofilestop or function() return ((GetTime and GetTime()) or 0) * 1000 end

local function timedScan(text)
  local t0 = clock()
  local action, result, hits = Filter.scan(text, C.scanCfg())
  local db = FluffYouBlizzardDB
  if db then
    db.stats = db.stats or {}
    db.stats.scanMs = (db.stats.scanMs or 0) + (clock() - t0)
    db.stats.scans = (db.stats.scans or 0) + 1
  end
  return action, result, hits
end

local original

local function filtered(message, chatType, language, target)
  local db = FluffYouBlizzardDB
  if not db or not db.enabled then return message end
  if chatType and db.channels[chatType] == false then return message end

  bump("seen_chatmsg")
  local action, result, hits = timedScan(message)
  if action == "swap" then
    if db.announce then C.say("softened (%s)", describe(hits)) end
    return result
  end
  return message
end

function C.installHook()
  local db = FluffYouBlizzardDB
  if db and not db.legacyHooks then return end
  if original then return end
  original = SendChatMessage
  SendChatMessage = function(message, chatType, language, target, ...)
    local db = FluffYouBlizzardDB
    if db and db.selfMute then
      C.nag("mute", "self-mute is on, nothing sent.")
      return
    end
    local out = message
    local ok, res = pcall(filtered, message, chatType, language, target)
    if ok then
      out = res
    else
      C.nag("err", "|cffff6060error while filtering, message sent unchanged.|r")
    end
    if out == nil then out = message end
    return original(out, chatType, language, target, ...)
  end
end

local registryHooked = false

function C.probe()
  local build, iface = "?", 0
  if GetBuildInfo then
    local v, _, _, i = GetBuildInfo()
    build, iface = v or "?", tonumber(i) or 0
  end
  local boxes = 0
  for i = 1, math.max(NUM_CHAT_WINDOWS or 10, 20) do
    if _G["ChatFrame" .. i .. "EditBox"] then boxes = boxes + 1 end
  end
  return {
    SendChatMessage = type(SendChatMessage),
    ChatEdit_SendText = type(ChatEdit_SendText),
    ChatEdit_OnEnterPressed = type(ChatEdit_OnEnterPressed),
    ChatEdit_ParseText = type(ChatEdit_ParseText),
    ChatEdit_GetActiveWindow = type(ChatEdit_GetActiveWindow),
    C_ChatInfo = type(C_ChatInfo),
    EventRegistry = type(EventRegistry),
    registryHook = registryHooked,
    editBoxes = boxes,
    build = build,
    iface = iface,
  }
end

-- The chat box does not call the global SendChatMessage on every client, so
-- typed chat is caught by hooking ChatEdit_SendText and the box widget too.
local origSendText

local SLASH_TYPE = {
  ["/s"] = "SAY", ["/say"] = "SAY", ["/y"] = "YELL", ["/yell"] = "YELL",
  ["/p"] = "PARTY", ["/party"] = "PARTY",
  ["/g"] = "GUILD", ["/guild"] = "GUILD", ["/gc"] = "GUILD",
  ["/ra"] = "RAID", ["/raid"] = "RAID", ["/rw"] = "RAID_WARNING",
  ["/i"] = "INSTANCE_CHAT", ["/instance"] = "INSTANCE_CHAT",
  ["/bg"] = "BATTLEGROUND", ["/battleground"] = "BATTLEGROUND",
  ["/bgleader"] = "BATTLEGROUND_LEADER",
  ["/o"] = "OFFICER", ["/officer"] = "OFFICER",
  ["/e"] = "EMOTE", ["/emote"] = "EMOTE", ["/me"] = "EMOTE",
  ["/w"] = "WHISPER", ["/whisper"] = "WHISPER",
  ["/t"] = "WHISPER", ["/tell"] = "WHISPER",
}

local CHAT_SLASH = {
  ["/s"] = true, ["/say"] = true, ["/y"] = true, ["/yell"] = true,
  ["/p"] = true, ["/party"] = true, ["/g"] = true, ["/guild"] = true,
  ["/gc"] = true, ["/ra"] = true, ["/raid"] = true, ["/rw"] = true,
  ["/i"] = true, ["/instance"] = true, ["/o"] = true, ["/officer"] = true,
  ["/e"] = true, ["/emote"] = true, ["/me"] = true,
  ["/bg"] = true, ["/battleground"] = true, ["/bgleader"] = true,
  ["/w"] = true, ["/whisper"] = true, ["/t"] = true, ["/tell"] = true,
}

local function speechPart(text)
  if text:sub(1, 1) ~= "/" then return text, "", nil end
  local cmd, rest = text:match("^(/%a+)%s+(.*)$")
  if not cmd then return nil, nil, nil end
  local lower = cmd:lower()
  if not CHAT_SLASH[lower] then return nil, nil, nil end
  local kind = SLASH_TYPE[lower]
  if kind == "WHISPER" then
    local who, said = rest:match("^(%S+)%s+(.*)$")
    if not who then return nil, nil, nil end
    return said, cmd .. " " .. who .. " ", kind
  end
  return rest, cmd .. " ", kind
end

-- Rewriting taints the send. The game only refuses a tainted send while it is
-- restricted, which is a PvP instance, so rewrite everywhere else and keep
-- hands off in there rather than have the message silently dropped.
local function restricted()
  if not GetInstanceInfo then return false end
  local ok, _, kind = pcall(GetInstanceInfo)
  if not ok then return false end
  return kind == "pvp" or kind == "arena"
end
C.restricted = restricted

function C.softenBox(editBox, path)
  local db = FluffYouBlizzardDB
  if not (db and db.enabled and editBox and editBox.GetText) then return end
  if db.selfMute then return end
  local text = editBox:GetText()
  if type(text) ~= "string" or text == "" then return end
  local said, prefix, kind = speechPart(text)
  bump("seen_" .. path)
  if not said or said == "" then bump("skipped") return end
  if not kind and editBox.GetAttribute then
    kind = editBox:GetAttribute("chatType")
  end
  if kind and db.channels[kind] == false then bump("offchannel") return end
  local action, result, hits = timedScan(said)
  if action == "swap" then
    if restricted() then
      bump("heldback")
      C.nag("pvp", "|cffff9040this line has a flagged word and cannot be softened in"
        .. " a battleground.|r It was sent as typed. Watch your language in here.")
      return
    end
    editBox:SetText(prefix .. result)
    bump("swaps")
    if db.announce then C.say("softened (%s)", describe(hits)) end
  else
    bump("nochange")
  end
end

local boxHooked = {}
local boxPrev = {}
local boxWrapper = {}
local wrapperInner = setmetatable({}, { __mode = "k" })
-- Only ever chain onto an existing handler: replacing a box that has none
-- would swallow the keypress. Prefer the live ChatEdit_OnEnterPressed at call
-- time over the handler captured at hook time, because the client rebuilds
-- its chat frames and a captured copy goes stale.
function C.installBoxHooks()
  local db = FluffYouBlizzardDB
  if db and not db.legacyHooks then return 0 end
  local n = 0
  for i = 1, math.max(NUM_CHAT_WINDOWS or 10, 20) do
    local box = _G["ChatFrame" .. i .. "EditBox"]
    if box and box.GetScript and box.SetScript and not boxHooked[box] then
      local prev = box:GetScript("OnEnterPressed")
      local guard = 0
      while prev and wrapperInner[prev] and guard < 10 do
        prev = wrapperInner[prev]
        guard = guard + 1
      end
      if type(prev) == "function" then
        local wrapper = function(self, ...)
          pcall(C.softenBox, self, "widget")
          local live = ChatEdit_OnEnterPressed
          if type(live) == "function" and not wrapperInner[live] then
            return live(self, ...)
          end
          return prev(self, ...)
        end
        wrapperInner[wrapper] = prev
        box:SetScript("OnEnterPressed", wrapper)
        boxHooked[box] = true
        boxPrev[box] = prev
        boxWrapper[box] = wrapper
        n = n + 1
        bump("rehooks")
      end
    end
  end
  return n
end

-- If something else has replaced the handler since we hooked, the one we
-- saved is dead. Forget it and chain onto whatever is there now; never put
-- our saved copy back over a newer handler.
function C.refreshBoxHooks()
  for box, wrapper in pairs(boxWrapper) do
    local cur = box.GetScript and box:GetScript("OnEnterPressed")
    if cur ~= wrapper then
      boxHooked[box] = nil
      boxPrev[box] = nil
      boxWrapper[box] = nil
    end
  end
  return C.installBoxHooks()
end

function C.removeBoxHooks()
  local n = 0
  for box, prev in pairs(boxPrev) do
    local cur = box.GetScript and box:GetScript("OnEnterPressed")
    if box.SetScript and cur == boxWrapper[box] then
      box:SetScript("OnEnterPressed", prev)
      n = n + 1
    end
    boxHooked[box] = nil
    boxPrev[box] = nil
    boxWrapper[box] = nil
  end
  return n
end

-- Blizzard's own hook point for addons that edit outgoing text. Registrants
-- are dispatched through securecallfunction, so taint stops at this closure
-- and never reaches the protected send. Replacing SendChatMessage or writing
-- to an edit box from a widget hook does taint it, which is why chat is
-- silently dropped in a battleground: messaging is in lockdown there and a
-- tainted caller is refused.
function C.installRegistryHook()
  if registryHooked then return true end
  if not (EventRegistry and EventRegistry.RegisterCallback) then return false end
  local handler = function(a, b)
    local box = (type(b) == "table" and b.GetText and b)
             or (type(a) == "table" and a.GetText and a)
    if box then C.softenBox(box, "registry") end
  end
  local ok = pcall(function()
    EventRegistry:RegisterCallback("ChatFrame.OnEditBoxPreSendText", handler, C)
  end)
  registryHooked = ok and true or false
  return registryHooked
end

function C.installEditHook()
  local db = FluffYouBlizzardDB
  if db and not db.legacyHooks then return false end
  if origSendText then return true end
  if type(ChatEdit_SendText) ~= "function" then return false end
  origSendText = ChatEdit_SendText
  ChatEdit_SendText = function(editBox, addHistory)
    if not pcall(C.softenBox, editBox, "sendtext") then
      C.nag("err", "|cffff6060error while filtering, sent unchanged.|r")
    end
    return origSendText(editBox, addHistory)
  end
  return true
end

function C.hookStatus()
  local boxes = 0
  for _ in pairs(boxHooked) do boxes = boxes + 1 end
  return (original ~= nil), (origSendText ~= nil), boxes
end

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("UPDATE_CHAT_WINDOWS")
f:RegisterEvent("UPDATE_FLOATING_CHAT_WINDOWS")
f:RegisterEvent("ZONE_CHANGED_NEW_AREA")
f:RegisterEvent("GROUP_ROSTER_UPDATE")
f:SetScript("OnEvent", function(_, event, name)
  if event ~= "ADDON_LOADED" then
    C.installRegistryHook()
    C.refreshBoxHooks()
    C.installEditHook()
    return
  end
  if name ~= ADDON then
    -- another addon loading can replace the handler we chained onto
    if FluffYouBlizzardDB then C.refreshBoxHooks() end
    return
  end
  FluffYouBlizzardDB = FluffYouBlizzardDB or {}
  deepFill(FluffYouBlizzardDB, DEFAULTS)
  if not FluffYouBlizzardDB.taintSafeOnce then
    FluffYouBlizzardDB.legacyHooks = false
    FluffYouBlizzardDB.noWidgetHook = nil
    FluffYouBlizzardDB.hookSendChatMessage = nil
    FluffYouBlizzardDB.hookEditSendText = nil
    FluffYouBlizzardDB.taintSafeOnce = true
  end
  if not FluffYouBlizzardDB.quietedOnce then
    FluffYouBlizzardDB.announce = false
    FluffYouBlizzardDB.quietedOnce = true
  end
  C.installRegistryHook()
  C.installHook()
  C.installBoxHooks()
  if not C.installEditHook() then
    if C_Timer and C_Timer.After then
      C_Timer.After(2, function() C.installEditHook() end)
    end
  end

  -- Quiet mode hides what it changed, but "it is not running at all" is state
  -- you need to know, so that one line is always said.
  if not FluffYouBlizzardDB.enabled then
    C.say("|cffff9040filtering is OFF.|r |cffffd100/fyb on|r to turn it back on.")
  end

  -- Anything can rebuild a chat frame, so rather than trying to name every
  -- cause, reconcile on a slow tick. A pass is twenty global lookups.
  if C_Timer and C_Timer.NewTicker then
    C_Timer.NewTicker(3, function()
      C.installRegistryHook()
      C.refreshBoxHooks()
      C.installEditHook()
    end)
  end

end)

local function addWord(word)
  word = (word or ""):lower():gsub("[^%a'%-]", "")
  if word == "" then return false end
  FluffYouBlizzardDB.extraPej[word] = { pos = Lex.POS.ADJ, scope = Lex.SCOPE.PERSON, sev = 1 }
  touch()
  return true
end

local HELP = {
  "|cffffd100/fyb|r options panel",
  "|cffffd100/fyb on|off|r enable or disable",
  "|cffffd100/fyb try <text>|r show what would be sent, send nothing",
  "|cffffd100/fyb selftest|r run the built-in checks",
  "|cffffd100/fyb add <word>|r treat a word as an attack",
  "|cffffd100/fyb drop <word>|r undo an add",
  "|cffffd100/fyb safe <phrase>|r never touch this phrase",
  "|cffffd100/fyb swap <phrase>|r replace a whole phrase wherever it appears",
  "|cffffd100/fyb quiet|loud|r hide or show the 'softened' notices",
  "|cffffd100/fyb mute|r toggle sending anything at all",
  "|cffffd100/fyb status|r show current settings",
  "|cffffd100/fyb debug|r show whether the chat hooks are in place",
  "|cffffd100/fyb legacy|r use the old hooks if the supported one never fires",
  "|cffffd100/fyb resetstats|r clear the counters",
  "|cffffd100/fyb panic|r release every hook right now and stop filtering",
}

SLASH_FYB1 = "/fyb"
SLASH_FYB2 = "/fluff"
SlashCmdList.FYB = function(input)
  local cmd, rest = (input or ""):match("^(%S*)%s*(.-)$")
  cmd = (cmd or ""):lower()
  local db = FluffYouBlizzardDB

  if cmd == "" then
    if ns.Options then ns.Options.Toggle() else C.say("options panel not loaded.") end
  elseif cmd == "on" or cmd == "off" then
    db.enabled = (cmd == "on")
    C.say("filtering %s.", db.enabled and "on" or "off")
  elseif cmd == "try" and rest ~= "" then
    local action, result, hits = C.preview(rest)
    if action == "swap" then
      C.say("would send: %s", result)
      C.say("changed: %s", describe(hits))
    else
      C.say("would send unchanged.")
    end
  elseif cmd == "selftest" then
    if ns.Tests then ns.Tests.Run() else C.say("test module not loaded.") end
  elseif cmd == "add" and rest ~= "" then
    C.say(addWord(rest) and ("now watching '%s'."):format(rest:lower()) or "no word given.")
  elseif cmd == "drop" and rest ~= "" then
    db.extraPej[rest:lower()] = nil
    touch()
    C.say("stopped watching '%s'.", rest:lower())
  elseif cmd == "safe" and rest ~= "" then
    table.insert(db.extraSafe, rest:lower())
    touch()
    C.say("'%s' will be left alone.", rest:lower())
  elseif cmd == "swap" and rest ~= "" then
    table.insert(db.userSwap, rest:lower())
    touch()
    C.say("'%s' will be swapped for '%s'.", rest:lower(), Lex.userSwapDefault)
  elseif cmd == "resetstats" then
    db.stats = {}
    C.say("counters cleared.")
  elseif cmd == "legacy" then
    db.legacyHooks = not db.legacyHooks
    if db.legacyHooks then
      C.say("|cffff9040legacy hooks ON (%d box(es)).|r They can taint chat, which the"
        .. " game drops during PvP. Only use these if registry=false in /fyb debug.",
        C.installBoxHooks())
      C.installHook()
      C.installEditHook()
    else
      C.say("legacy hooks off, %d box(es) restored.", C.removeBoxHooks())
    end
  elseif cmd == "panic" then
    local n = C.removeBoxHooks()
    db.legacyHooks = false
    db.enabled = false
    C.say("|cffff9040hooks released (%d) and filtering off.|r", n)
    C.say("Taint cannot be undone in place: |cffffd100/reload|r for a clean state,"
      .. " or log out if chat is unresponsive.")
  elseif cmd == "quiet" or cmd == "loud" then
    db.announce = (cmd == "loud")
    C.say("announcements %s.", db.announce and "on" or "off")
  elseif cmd == "mute" then
    db.selfMute = not db.selfMute
    C.say("self-mute %s.", db.selfMute and "ON, nothing will send" or "off")
  elseif cmd == "debug" then
    local a, b, boxes = C.hookStatus()
    C.say("hooks: EventRegistry=%s SendChatMessage=%s ChatEdit_SendText=%s editboxes=%d",
      tostring(C.probe().registryHook), tostring(a), tostring(b), boxes)
    local pr = C.probe()
    C.say("client has: SendText=%s OnEnterPressed=%s ParseText=%s boxes=%d",
      pr.ChatEdit_SendText, pr.ChatEdit_OnEnterPressed, pr.ChatEdit_ParseText, pr.editBoxes)
    if pr.editBoxes > boxes then
      C.say("|cffff9040%d chat box(es) are not hooked.|r Chat typed there is not filtered.",
        pr.editBoxes - boxes)
    end
    local st = db.stats or {}
    C.say("counters: registry=%d widget=%d sendtext=%d chatmsg=%d swaps=%d unchanged=%d off=%d pvpheld=%d",
      st.seen_registry or 0, st.seen_widget or 0, st.seen_sendtext or 0,
      st.seen_chatmsg or 0, st.swaps or 0, st.nochange or 0, st.offchannel or 0,
      st.heldback or 0)
    C.say("in a restricted instance right now: %s", tostring(C.restricted()))
    C.say("boxes hooked since login: %d (a climbing number means something keeps replacing them)",
      st.rehooks or 0)
    if (st.scans or 0) > 0 then
      C.say("time in filter: %.3f ms per message over %d scans",
        (st.scanMs or 0) / st.scans, st.scans)
    else
      C.say("time in filter: nothing measured yet")
    end
    if (st.seen_widget or 0) + (st.seen_sendtext or 0) == 0 then
      C.say("|cffff9040nothing you typed has reached the filter.|r")
    end
  elseif cmd == "status" then
    local on = {}
    for k, v in pairs(db.channels) do if v then on[#on + 1] = k end end
    table.sort(on)
    C.say("enabled %s | announce %s | self-mute %s | window %d",
      tostring(db.enabled), tostring(db.announce), tostring(db.selfMute), db.window)
    C.say("channels: %s", table.concat(on, " "))
    local n = 0
    for _ in pairs(db.extraPej) do n = n + 1 end
    C.say("your words: %d | safe phrases: %d | your phrases: %d",
      n, #db.extraSafe, #db.userSwap)
  else
    for _, line in ipairs(HELP) do C.say(line) end
  end
end
