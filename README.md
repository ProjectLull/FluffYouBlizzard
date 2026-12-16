# FluffYouBlizzard

Softens what **you** send. An insult aimed at another player is swapped for
something friendly that still fits the sentence, so nobody receives the barb.

    useless pally          ->  winsome pally
    you suck               ->  you sparkle
    that trash healer      ->  that cuddly healer
    what a clown           ->  what a treasure

By **John Liberalism**.

## Why it isn't just a word list

Every other outgoing filter replaces words from a flat list, which means it
either misses most insults or mangles ordinary sentences. This one does three
things differently.

**It swaps like for like.** Every entry is tagged with a part of speech, and the
replacement comes from the matching pool. An adjective becomes an adjective, so
the grammar survives: *useless pally* becomes *winsome pally*, not *pally pally*.

**It works out who you mean.** Most attack words are only attacks when they are
pointed at a person, so each word has a scope:

| scope | fires when | example |
|---|---|---|
| `targeted` | another person is within a few words | *the pally is useless* |
| `person` | anywhere, unless you aimed it at yourself | *what a clown* |
| `always` | profanity, which is not about anyone | *wtf* |

A target word owned by you is not a target, which is why **my dps is terrible**
and **our tank is bad** go through untouched while **your dps is terrible** does
not. A self word only excuses the line when it comes *before* the insult, so
**i suck** is left alone but **dumb potato me** is not. Negations are respected, so **not bad** stays as it is. Multi-word safe
phrases are protected, so **bad luck**, **trash pull** and **that sucks** survive.
So do item links: an item called *Trash Heap* is never rewritten.

**Nothing is ever refused.** Multi-word nastiness gets a hand-written
replacement of its own, so the sentence still goes out and still reads:

    kys                    ->  hugs
    just kill yourself     ->  just treat yourself
    go die                 ->  go shine
    shut the fuck up noob  ->  sing out loud poppet

Longer phrases win over shorter ones, so *shut the fuck up* beats *shut up*.

## Commands

    /fyb                  options panel
    /fyb on | off         enable or disable
    /fyb try <text>       show what would be sent, send nothing
    /fyb selftest         run the built-in checks
    /fyb add <word>       treat a word as an attack
    /fyb drop <word>      undo an add
    /fyb safe <phrase>    never touch this phrase
    /fyb swap <phrase>    replace a whole phrase wherever it appears
    /fyb quiet | loud     hide or show the "softened" notices
    /fyb mute             toggle sending anything at all
    /fyb status           show current settings
    /fyb debug            hooks, client capabilities, counters, time per message
    /fyb legacy           use the old hooks if the supported one never fires
    /fyb resetstats       clear the counters

`/fluff` works as well.

## Options

Filtering on, announce changes, self-mute, how far it looks for who you mean
(2-8 words), and a per-channel list. It is silent by default: it says nothing
on load and nothing when it softens a line, so turn announcements on only if
you want to see what it changed. Emotes are off by default. There is a
"try a line" box that shows the result and sends nothing.

## How it hooks, and why that matters

Blizzard provides `ChatFrame.OnEditBoxPreSendText` through `EventRegistry`
precisely so addons can make final edits to outgoing text. Registrants are
dispatched through `securecallfunction`, so taint stops at the addon's closure
and never reaches the protected send. That is the path this addon uses.

The two obvious alternatives are both taint sources:

- **Replacing the global `SendChatMessage`** makes the addon a tainted caller
  of a protected function.
- **Writing to an edit box from a widget hook** taints the execution context,
  and the edit box's `chatType` attribute is then written while tainted.

Either way the send is refused while chat messaging is in lockdown, which
happens during PvP matches, encounters and communication-restricted maps. The
symptom is chat that works fine until you enter a battleground and is then
silently dropped, including in say afterwards. This addon hit exactly that,
which is why the older hooks ship disabled behind one switch:

    /fyb legacy      use the old hooks anyway

Only turn that on if `/fyb debug` shows the registry callback never fires on
your client, and expect dropped messages in battlegrounds if you do.

## What it cannot do

It changes words, not intent. A sentence that is hostile in structure stays
hostile with friendlier adjectives in it. What it does guarantee is that the
barb itself never leaves your client.

The slur list ships empty on purpose: a slur dictionary is not something this
project publishes. Add your own with `/fyb swap <phrase>` and they are replaced
like anything else, stored per account.

## Compatibility

Built and tested for **WoW Forever** (interface 16001). The TOC also declares
the Classic Era, TBC, Wrath, Cataclysm, MoP and retail interface numbers; the
only API it touches is `SendChatMessage`, which exists everywhere.

The filter has no WoW API in it at all, so it is tested outside the game as
well as by `/fyb selftest` inside it.

## What the tests cannot check

The filter has no WoW API in it, so its decisions are tested outside the game
and by `/fyb selftest` inside it. The hook layer is tested against stubbed
globals, which covers whether a keypress is swallowed, whether a handler is
reached and whether the channel settings apply.

It cannot cover taint. Taint is a client-side security mechanism with no
equivalent in a bare Lua runtime, so a stub will happily accept a hook that the
real client refuses during a PvP match. This addon shipped a tainting
`SendChatMessage` replacement through nine releases with a green test suite the
whole way. Anything that writes to a frame or replaces a global has to be
reasoned about against Blizzard's own documentation rather than proven by a
test here.

## Licence

MIT. See LICENSE.

## Releasing to CurseForge

`packaging/release.yml` is a ready-made GitHub Actions workflow using the
BigWigs packager. It is parked outside `.github/workflows/` because the token
that created this repo lacks the `workflow` scope. To enable it:

    gh auth refresh -s workflow
    mkdir -p .github/workflows
    git mv packaging/release.yml .github/workflows/release.yml
    git commit -am "Add release workflow" && git push

Then add a `CF_API_KEY` repository secret and put the CurseForge project id in
the TOC as `## X-Curse-Project-ID`. After that, `git tag v1.1.0 && git push --tags`
builds the zip and uploads it.
