local ADDON, ns = ...
if type(ns) ~= "table" then ns = nil end
local Filter = (ns and ns.Filter) or require("Filter")

local T = {}

T.cases = {
  { "useless pally",              "swap",  "pally",  "useless" },
  { "the pally is useless again", "swap",  "pally",  "useless" },
  { "that trash healer again",    "swap",  "healer", "trash" },
  { "your dps is terrible",       "swap",  "dps",    "terrible" },
  { "he is clueless",             "swap",  "he",     "clueless" },
  { "you suck",                   "swap",  "you",    "suck" },
  { "you are a clown",            "swap",  "you",    "clown" },
  { "you absolute moron",         "swap",  "you",    "moron" },
  { "what a clown",               "swap",  nil,      "clown" },
  { "huntard",                    "swap",  nil,      "huntard" },
  { "stupid",                     "swap",  nil,      "stupid" },
  { "wtf",                        "swap",  nil,      "wtf" },
  { "this is shit",               "swap",  nil,      "shit" },
  { "im fucking done",            "swap",  nil,      "fucking" },
  { "USELESS PALLY",              "swap",  "PALLY",  "USELESS" },
  { "Useless pally",              "swap",  "pally",  "Useless" },
  { "my dps is terrible",         "pass" },
  { "our tank is bad",            "pass" },
  { "we are bad at this",         "pass" },
  { "i suck",                     "pass" },
  { "im a noob",                  "pass" },
  { "im so stupid",               "pass" },
  { "not bad",                    "pass" },
  { "bad luck mate",              "pass" },
  { "trash pull guys",            "pass" },
  { "the trash first then boss",  "pass" },
  { "lol that sucks",             "pass" },
  { "the tank is doing great",    "pass" },
  { "nice one healer",            "pass" },
  { "gg everyone",                "pass" },
  { "useless",                    "pass" },
  { "dumb potato me",             "swap", "potato", "dumb" },
  { "useless pally and me",       "swap", "pally",  "useless" },
  { "kys",                        "swap", "hugs",  "kys" },
  { "just kill yourself",         "swap", "treat", "kill" },
  { "go die",                     "swap", "shine", "die" },
  { "shut up",                    "swap", "sing",  "shut" },
}

function T.Check(cfg)
  local pass, fails = 0, {}
  for _, c in ipairs(T.cases) do
    local text, want, keep, gone = c[1], c[2], c[3], c[4]
    local action, result = Filter.scan(text, cfg)
    local ok = (action == want)
    if ok and action == "swap" then
      if keep and not result:find(keep, 1, true) then ok = false end
      if gone and result:find(gone, 1, true) then ok = false end
    end
    if ok then pass = pass + 1 else fails[#fails + 1] = text end
  end
  return pass, #T.cases, fails
end

function T.Run()
  local C = ns and ns.Core
  local say = C and C.say or function(fmt, ...) print(fmt:format(...)) end
  local pass, total, fails = T.Check(C and C.scanCfg() or nil)
  if pass == total then
    say("self-test |cff40ff40%d/%d passed|r.", pass, total)
  else
    say("self-test |cffff6060%d/%d passed|r.", pass, total)
    for _, f in ipairs(fails) do say("  failed: %s", f) end
  end
  return pass, total
end

if ns then ns.Tests = T end
return T
