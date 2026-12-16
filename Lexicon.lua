
local _, ns = ...
if type(ns) ~= "table" then ns = nil end
local M = {}

M.POS = { ADJ = "adj", NOUN = "noun", VERB = "verb", EXCL = "excl" }

-- targeted: needs another person nearby. person: unless aimed at yourself.
-- always: profanity, which is about nobody.
M.SCOPE = { TARGETED = "targeted", PERSON = "person", ALWAYS = "always" }

M.pej = {}

local function add(words, pos, scope, sev)
  for _, w in ipairs(words) do
    M.pej[w] = { pos = pos, scope = scope or M.SCOPE.TARGETED, sev = sev or 1 }
  end
end

add({ "useless","worthless","garbage","trash","terrible","awful","pathetic",
      "incompetent","clueless","hopeless","braindead","brain-dead","dogshit",
      "dreadful","abysmal","atrocious","inept","talentless","overrated",
      "washed","boosted","carried","bad","trashy","weak","lazy","selfish",
      "greedy","toxic","cringe","delusional","pitiful","sorry","sad" },
    M.POS.ADJ, M.SCOPE.TARGETED)

add({ "noob","nub","scrub","bot","baddie","clown","joke","liability","deadweight",
      "parasite","leech","troll","degenerate","disgrace","embarrassment" },
    M.POS.NOUN, M.SCOPE.PERSON)

add({ "suck","sucks","sucked","blow","blows","throw","throwing","threw",
      "grief","griefing","afking","ninja","ninjaed" },
    M.POS.VERB, M.SCOPE.TARGETED)

add({ "huntard","retadin","noobadin","shamwow","locktard","roguetard",
      "warriortard","priesttard","druidtard","mageling","healtard","tanktard" },
    M.POS.NOUN, M.SCOPE.PERSON)

add({ "idiot","moron","imbecile","cretin","halfwit","dimwit","dumbass",
      "asshole","arsehole","jackass","bastard","prick","wanker","tosser",
      "loser","freak","creep","weirdo","simp","incel","neckbeard","virgin",
      "manchild","mongoloid","spastic","spaz" },
    M.POS.NOUN, M.SCOPE.PERSON)

add({ "stupid","dumb","idiotic","moronic","retarded","smoothbrain" },
    M.POS.ADJ, M.SCOPE.PERSON)

add({ "shitty","crappy","fucking","fuckin","bloody","goddamn","damned" },
    M.POS.ADJ, M.SCOPE.ALWAYS)

add({ "shit","fuck","crap","damn","bollocks","bullshit","piss","arse","ass",
      "wtf","stfu","gtfo","ffs" },
    M.POS.EXCL, M.SCOPE.ALWAYS)

add({ "kys","kysself" }, M.POS.EXCL, M.SCOPE.ALWAYS)
M.wordSwap = { kys = "hugs", kysself = "hugs" }

M.swapPhrases = {
  ["kill yourself"]     = "treat yourself",
  ["kill urself"]       = "treat urself",
  ["kill your self"]    = "treat your self",
  ["neck yourself"]     = "hug yourself",
  ["neck urself"]       = "hug urself",
  ["hang yourself"]     = "high-five yourself",
  ["end yourself"]      = "pamper yourself",
  ["end your life"]     = "enjoy your life",
  ["off yourself"]      = "spoil yourself",
  ["uninstall and die"] = "uninstall and thrive",
  ["go die"]            = "go shine",
  ["i hope you die"]    = "i hope you thrive",
  ["hope you die"]      = "hope you thrive",
  ["drink bleach"]      = "drink lemonade",
  ["swallow bleach"]    = "swallow lemonade",
  ["shut up"]           = "sing out",
  ["shut the fuck up"]  = "sing out loud",
}

M.userSwap = {}
M.userSwapDefault = "bless your heart"

M.target = {}
local function tgt(words) for _, w in ipairs(words) do M.target[w] = true end end
tgt({ "you","u","ur","youre","your","yours","yall","y'all","ya",
      "he","him","his","she","her","hers","they","them","their","theyre",
      "guys","dude","dudes","mate","lads","team","raid","group","party",
      "everyone","somebody","someone","anybody","people","players","pugs","pug" })
tgt({ "pally","paladin","pala","pal","ret","prot","holy",
      "lock","warlock","hunter","hunt","rogue","rog","mage","priest",
      "shaman","sham","druid","boomkin","boomy","feral","resto","warrior",
      "warr","war","dk","deathknight","monk","demonhunter","dh","evoker" })
tgt({ "tank","tanks","healer","healers","heals","healz","dps","dd","melee",
      "ranged","caster","leader","rl","gm","officer" })

M.selfword = {}
for _, w in ipairs({ "i","im","i'm","me","my","mine","myself","we","us","our","ours" }) do
  M.selfword[w] = true
end

M.negator = {}
for _, w in ipairs({ "not","isnt","isn't","arent","aren't","aint","ain't","never",
                     "no","dont","don't","didnt","didn't","wasnt","wasn't",
                     "cant","can't","couldnt","couldn't","hardly","barely" }) do
  M.negator[w] = true
end

M.safePhrase = {
  "bad luck","my bad","not bad","too bad","bad pull","bad rng","bad night",
  "trash pull","trash pulls","trash mobs","the trash","trash first",
  "that sucks","this sucks","it sucks","sucks to be","sucks that",
  "damn good","damn fine","hot damn","holy shit that","shit happens",
  "no worries","garbage pull","throw a","throw the",
}

M.friendly = {
  adj = { "delightful","splendid","lovely","charming","sparkly","wholesome",
          "radiant","cuddly","magnificent","peachy","dazzling","nifty",
          "marvellous","chipper","sunny","darling","top-notch","bonny",
          "cheerful","plucky","dapper","snazzy","jolly","winsome" },
  noun = { "sweetheart","cupcake","sunbeam","muffin","champion","buttercup",
           "treasure","noodle","biscuit","dumpling","poppet","pumpkin",
           "marshmallow","sunflower","honeybun","scholar","legend","sausage" },
  verb = { "sparkle","sparkles","sparkled","shine","shines","boogie","boogies",
           "frolic","frolics","waltz","waltzes","twirl","twirls" },
  excl = { "fiddlesticks","bananas","biscuits","crumbs","fudge","snickerdoodles",
           "gosh","heavens","jiminy","custard","pickles","hogwash","baloney" },
}

M.verbMap = {
  suck = "sparkle", sucks = "sparkles", sucked = "sparkled",
  blow = "boogie", blows = "boogies",
  throw = "twirl", throwing = "twirling", threw = "twirled",
  grief = "serenade", griefing = "serenading",
  afking = "napping", ninja = "borrow", ninjaed = "borrowed",
}

local function split(phrase)
  local out = {}
  for w in phrase:gmatch("[%a'%-]+") do out[#out + 1] = w:lower() end
  return out
end
M.split = split

M.safeWords = {}
for _, p in ipairs(M.safePhrase) do M.safeWords[#M.safeWords + 1] = split(p) end

M.swapList = {}
for phrase, repl in pairs(M.swapPhrases) do
  M.swapList[#M.swapList + 1] = { words = split(phrase), repl = repl, phrase = phrase }
end
table.sort(M.swapList, function(a, b) return #a.words > #b.words end)

if ns then ns.Lexicon = M end
return M
