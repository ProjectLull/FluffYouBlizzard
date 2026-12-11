-- FluffYouBlizzard: word data.
--
-- Three kinds of entry:
--   pej      a word that attacks. pos drives what it is swapped for, so the
--            sentence keeps its shape: an adjective becomes an adjective.
--   target   a word that means "another person". A mild pej only counts as an
--            attack when one of these is nearby, which is what stops
--            "bad luck" and "trash pull" being rewritten.
--   selfword "me". If the nearest person-word is one of these the line is
--            self-directed and is left alone, so "my dps is terrible" stands.
--
-- Nothing is ever refused. Single words are swapped from the pool for their
-- part of speech; the multi-word nastiness in swapPhrases has a hand-written
-- replacement each, so the sentence keeps its shape.

local _, ns = ...
if type(ns) ~= "table" then ns = nil end
local M = {}

M.POS = { ADJ = "adj", NOUN = "noun", VERB = "verb", EXCL = "excl" }

-- scope decides when a word counts:
--   targeted  only with another person nearby  ("the pally is useless")
--   person    anywhere, unless it is aimed at yourself ("im a noob" stands)
--   always    profanity, which is not about anyone
M.SCOPE = { TARGETED = "targeted", PERSON = "person", ALWAYS = "always" }

M.pej = {}

local function add(words, pos, scope, sev)
  for _, w in ipairs(words) do
    M.pej[w] = { pos = pos, scope = scope or M.SCOPE.TARGETED, sev = sev or 1 }
  end
end

-- Mild, context-dependent: need a person nearby to count as an attack.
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

-- Class and role slurs: an attack on their own, no target word needed.
add({ "huntard","retadin","noobadin","shamwow","locktard","roguetard",
      "warriortard","priesttard","druidtard","mageling","healtard","tanktard" },
    M.POS.NOUN, M.SCOPE.PERSON)

-- Direct personal insults: fire regardless of target.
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

-- Multi-word, each with its own replacement so the grammar survives.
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

-- Phrases you add yourself with /fyb swap <phrase>, replaced with this.
M.userSwap = {}
M.userSwapDefault = "bless your heart"

-- Words meaning "another person".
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

-- Phrases that contain a flagged word but attack nobody.
M.safePhrase = {
  "bad luck","my bad","not bad","too bad","bad pull","bad rng","bad night",
  "trash pull","trash pulls","trash mobs","the trash","trash first",
  "that sucks","this sucks","it sucks","sucks to be","sucks that",
  "damn good","damn fine","hot damn","holy shit that","shit happens",
  "no worries","garbage pull","throw a","throw the",
}

-- Friendly swaps, by part of speech. Same shape in, same shape out.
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

-- Keep verb tense sensible rather than picking at random.
M.verbMap = {
  suck = "sparkle", sucks = "sparkles", sucked = "sparkled",
  blow = "boogie", blows = "boogies",
  throw = "twirl", throwing = "twirling", threw = "twirled",
  grief = "serenade", griefing = "serenading",
  afking = "napping", ninja = "borrow", ninjaed = "borrowed",
}

if ns then ns.Lexicon = M end
return M
