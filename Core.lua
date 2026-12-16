local ADDON, ns = ...
local Filter = ns.Filter
local Lex = ns.Lexicon

local C = {}
ns.Core = C

local DEFAULTS = {
  enabled = true,
  announce = true,
  selfMute = false,
  window = 4,
  channels = {
    SAY = true, YELL = true, PARTY = true, PARTY_LEADER = true,
    RAID = true, RAID_LEADER = true, RAID_WARNING = true,
    INSTANCE_CHAT = true, INSTANCE_CHAT_LEADER = true,
    GUILD = true, OFFICER = true, WHISPER = true, CHANNEL = true,
    EMOTE = false, AFK = false, DND = false,
  },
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
function C.say(fmt, ...)
  local msg = select("#", ...) > 0 and fmt:format(...) or fmt
  local frame = DEFAULT_CHAT_FRAME or ChatFrame1
  frame:AddMessage(PREFIX .. msg)
end

function C.cfg()
  return FluffYouBlizzardDB
end

function C.scanCfg()
  local db = FluffYouBlizzardDB
  return {
    window = db.window,
    extraPej = db.extraPej,
    extraSafe = db.extraSafe,
    userSwap = db.userSwap,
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

local original

local function filtered(message, chatType, language, target)
  local db = FluffYouBlizzardDB
  if not db or not db.enabled then return message end
  if chatType and db.channels[chatType] == false then return message end

  local action, result, hits = Filter.scan(message, C.scanCfg())
  if action == "swap" then
    if db.announce then C.say("softened (%s)", describe(hits)) end
    return result
  end
  return message
end

function C.installHook()
  if original then return end
  original = SendChatMessage
  SendChatMessage = function(message, chatType, language, target, ...)
    local db = FluffYouBlizzardDB
    if db and db.selfMute then
      C.say("self-mute is on, nothing sent.")
      return
    end
    local out = message
    local ok, res = pcall(filtered, message, chatType, language, target)
    if ok then
      out = res
    else
      C.say("|cffff6060error while filtering, message sent unchanged.|r")
    end
    if out == nil then out = message end
    return original(out, chatType, language, target, ...)
  end
end


-- Typing in the chat box does not reach the global SendChatMessage on every
-- client, so hook the edit box's own send path as well. This is the one that
-- catches what you type; the SendChatMessage hook catches other addons.
local origSendText

local CHAT_SLASH = {
  ["/s"] = true, ["/say"] = true, ["/y"] = true, ["/yell"] = true,
  ["/p"] = true, ["/party"] = true, ["/g"] = true, ["/guild"] = true,
  ["/gc"] = true, ["/ra"] = true, ["/raid"] = true, ["/rw"] = true,
  ["/i"] = true, ["/instance"] = true, ["/o"] = true, ["/officer"] = true,
  ["/e"] = true, ["/emote"] = true, ["/me"] = true,
  ["/w"] = true, ["/whisper"] = true, ["/t"] = true, ["/tell"] = true,
}

-- Returns the part of a typed line that is actually speech, plus whatever
-- prefix has to be put back in front of it.
local function speechPart(text)
  if text:sub(1, 1) ~= "/" then return text, "" end
  local cmd, rest = text:match("^(/%a+)%s+(.*)$")
  if not cmd or not CHAT_SLASH[cmd:lower()] then return nil, nil end
  if cmd:lower() == "/w" or cmd:lower() == "/whisper"
     or cmd:lower() == "/t" or cmd:lower() == "/tell" then
    local who, said = rest:match("^(%S+)%s+(.*)$")
    if not who then return nil, nil end
    return said, cmd .. " " .. who .. " "
  end
  return rest, cmd .. " "
end

function C.installEditHook()
  if origSendText then return true end
  if type(ChatEdit_SendText) ~= "function" then return false end
  origSendText = ChatEdit_SendText
  ChatEdit_SendText = function(editBox, addHistory)
    local db = FluffYouBlizzardDB
    local ok = pcall(function()
      if not (db and db.enabled and editBox and editBox.GetText) then return end
      if db.selfMute then return end
      local text = editBox:GetText()
      if type(text) ~= "string" or text == "" then return end
      local said, prefix = speechPart(text)
      if not said or said == "" then return end
      local action, result, hits = Filter.scan(said, C.scanCfg())
      if action == "swap" then
        editBox:SetText(prefix .. result)
        if db.announce then C.say("softened (%s)", describe(hits)) end
      end
    end)
    if not ok then C.say("|cffff6060error while filtering, sent unchanged.|r") end
    return origSendText(editBox, addHistory)
  end
  return true
end

function C.hookStatus()
  return (original ~= nil), (origSendText ~= nil), (type(ChatEdit_SendText) == "function")
end

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:SetScript("OnEvent", function(_, _, name)
  if name ~= ADDON then return end
  FluffYouBlizzardDB = FluffYouBlizzardDB or {}
  deepFill(FluffYouBlizzardDB, DEFAULTS)
  C.installHook()
  if not C.installEditHook() then
    -- the chat frame may not exist yet on some clients; try again shortly
    if C_Timer and C_Timer.After then
      C_Timer.After(2, function() C.installEditHook() end)
    end
  end
  C.say("loaded. |cffffd100/fyb|r for options.")
end)

local function addWord(word)
  word = (word or ""):lower():gsub("[^%a'%-]", "")
  if word == "" then return false end
  FluffYouBlizzardDB.extraPej[word] = { pos = Lex.POS.ADJ, scope = Lex.SCOPE.PERSON, sev = 1 }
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
  "|cffffd100/fyb mute|r toggle sending anything at all",
  "|cffffd100/fyb status|r show current settings",
  "|cffffd100/fyb debug|r show whether the chat hooks are in place",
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
    C.say("stopped watching '%s'.", rest:lower())
  elseif cmd == "safe" and rest ~= "" then
    table.insert(db.extraSafe, rest:lower())
    C.say("'%s' will be left alone.", rest:lower())
  elseif cmd == "swap" and rest ~= "" then
    table.insert(db.userSwap, rest:lower())
    C.say("'%s' will be swapped for '%s'.", rest:lower(), Lex.userSwapDefault)
  elseif cmd == "mute" then
    db.selfMute = not db.selfMute
    C.say("self-mute %s.", db.selfMute and "ON, nothing will send" or "off")
  elseif cmd == "debug" then
    local a, b, present = C.hookStatus()
    C.say("SendChatMessage hooked: %s", tostring(a))
    C.say("ChatEdit_SendText hooked: %s (function present: %s)", tostring(b), tostring(present))
    if not b then
      C.say("|cffff9040typed chat is not being intercepted.|r Tell the author which client this is.")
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
