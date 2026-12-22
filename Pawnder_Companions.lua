-- Pawnder: your companion pet. Only yours: other players' companions are
-- left alone.
-- * Your hunter pet notices your companion when you summon it, and gets
--   jealous when you fuss over it.
-- * Your companion reacts when you or other players /pet, /hug, /kiss...
--   it. Those lines go to chat (it has no bubble), by your Reactions setting.
local _, NS = ...
local A, EV = NS.api, NS.events
if not A or not EV then return end
local hooks, Pick, IsSecret = A.hooks, A.Pick, A.IsSecret
local Say, E = EV.Say, EV.E
local function Str(v) return type(v) == "string" and not IsSecret(v) and v or nil end
local function DB() return A.db() end

---------------------------------------------------------------------------
-- Classic companions by name.
---------------------------------------------------------------------------
local COMPANIONS = {
    ["Orange Tabby"] = "cat", ["Silver Tabby"] = "cat", ["Bombay"] = "cat", ["Cornish Rex"] = "cat",
    ["Siamese"] = "cat", ["White Kitten"] = "cat", ["Black Tabby"] = "cat",
    ["Hawk Owl"] = "bird", ["Great Horned Owl"] = "bird", ["Cockatiel"] = "bird", ["Senegal"] = "bird",
    ["Green Wing Macaw"] = "bird", ["Hyacinth Macaw"] = "bird", ["Ancona Chicken"] = "chicken",
    ["Prairie Dog"] = "rodent", ["Whiskers the Rat"] = "rodent", ["Snowshoe Rabbit"] = "rabbit",
    ["Brown Snake"] = "snake", ["Black Kingsnake"] = "snake", ["Crimson Snake"] = "snake",
    ["Wood Frog"] = "frog", ["Tree Frog"] = "frog", ["Cockroach"] = "bug",
    ["Mechanical Squirrel"] = "mech", ["Mechanical Chicken"] = "mech", ["Pet Bombling"] = "mech", ["Lil' Smoky"] = "mech",
    ["Tiny Crimson Whelpling"] = "whelp", ["Tiny Emerald Whelpling"] = "whelp", ["Azure Whelpling"] = "whelp",
    ["Dark Whelpling"] = "whelp", ["Sprite Darter"] = "whelp", ["Hippogryph Hatchling"] = "bird",
    ["Smolderweb Hatchling"] = "spider", ["Worg Pup"] = "dog", ["Disgusting Oozeling"] = "ooze",
    ["Panda Cub"] = "bear", ["Mini Diablo"] = "demon", ["Zergling"] = "demon", ["Jubling"] = "frog",
    ["Mr. Wiggles"] = "pig", ["Speedy"] = "turtle", ["Murky"] = "murloc", ["Lurky"] = "murloc", ["Gurky"] = "murloc",
    ["Tiny Snowman"] = "snowman", ["Winter Reindeer"] = "deer", ["Father Winter's Helper"] = "elf",
    ["Winter's Little Helper"] = "elf", ["Baby Crocolisk"] = "croc", ["Baby Raptor"] = "raptor", ["Crab"] = "crab",
}
-- known companions by name; anything else by a word in its name
local KIND_WORDS = {
    { "crocolisk", "croc" }, { "croc", "croc" }, { "gator", "croc" }, { "raptor", "raptor" }, { "crab", "crab" },
    { "skunk", "skunk" }, { "calf", "farm" }, { "cow", "farm" }, { "lamb", "farm" }, { "sheep", "farm" }, { "fawn", "deer" },
    { "hare", "rabbit" }, { "penguin", "bird" }, { "hatchling", "bird" }, { "chick", "chicken" }, { "fox", "dog" },
    { "wolf", "dog" }, { "panda", "bear" }, { "moth", "bug" }, { "snail", "bug" }, { "scorpid", "bug" }, { "lizard", "croc" },
    { "kitten", "cat" }, { "cat", "cat" }, { "tabby", "cat" }, { "owl", "bird" }, { "parrot", "bird" }, { "macaw", "bird" },
    { "cockatiel", "bird" }, { "bird", "bird" }, { "chicken", "chicken" }, { "frog", "frog" }, { "toad", "frog" },
    { "snake", "snake" }, { "rabbit", "rabbit" }, { "bunny", "rabbit" }, { "whelp", "whelp" }, { "dragon", "whelp" },
    { "squirrel", "rodent" }, { "rat", "rodent" }, { "mouse", "rodent" }, { "prairie", "rodent" }, { "mech", "mech" },
    { "spider", "spider" }, { "pup", "dog" }, { "dog", "dog" }, { "ooze", "ooze" }, { "cub", "bear" }, { "turtle", "turtle" },
    { "murloc", "murloc" }, { "roach", "bug" }, { "beetle", "bug" }, { "pig", "pig" }, { "snowman", "snowman" },
}
local function KindOf(name)
    if not name then return nil end
    if COMPANIONS[name] then return COMPANIONS[name] end
    local low = name:lower()
    for _, w in ipairs(KIND_WORDS) do if low:find(w[1], 1, true) then return w[2] end end
end

---------------------------------------------------------------------------
-- How companions react: by kind, and by how they were treated.
---------------------------------------------------------------------------
local VERB_MOOD = {
    pet = "nice", pat = "nice", hug = "nice", cuddle = "nice", kiss = "nice", blow = "nice", love = "nice",
    tickle = "nice", praise = "nice", scratch = "nice", comfort = "nice", soothe = "nice", snuggle = "nice",
    nuzzle = "nice", wave = "hi", greet = "hi", bow = "hi", salute = "hi", welcome = "hi", beckon = "hi",
    dance = "party", cheer = "party", applaud = "party", clap = "party", laugh = "party", sing = "party",
    poke = "rude", slap = "rude", glare = "rude", growl = "rude", roar = "rude", bite = "rude", tease = "rude",
    chicken = "rude", threaten = "rude", spit = "rude", kick = "rude", rude = "rude",
}

local REACT = {
    cat = { nice = { "*purrs and rubs against %p's leg.*", "*flops over and shows its belly.*", "*kneads the air happily.*" },
            hi = { "*blinks slowly at %p.*" }, party = { "*bats at %p's flailing hands.*" },
            rude = { "*hisses and puffs up.*", "*swats %p with a paw.*" } },
    bird = { nice = { "*fluffs up its feathers happily.*", "*nibbles %p's finger.*" }, hi = { "*bobs its head at %p.*" },
             party = { "*bobs and whistles along.*" }, rude = { "*squawks indignantly.*", "*pecks %p.*" } },
    chicken = { nice = { "*clucks contentedly.*" }, hi = { "*clucks at %p.*" }, party = { "*flaps around in circles.*" },
                rude = { "*bawks and flaps away.*" } },
    rodent = { nice = { "*squeaks happily.*", "*sniffs %p's fingers for snacks.*" }, hi = { "*sits up on its hind legs.*" },
               party = { "*chitters excitedly.*" }, rude = { "*squeaks and hides.*" } },
    rabbit = { nice = { "*wiggles its nose happily.*", "*binkies in a little circle.*" }, hi = { "*twitches its ears at %p.*" },
               party = { "*hops in circles.*" }, rude = { "*thumps its foot angrily.*" } },
    snake = { nice = { "*coils around %p's wrist.*", "*flicks its tongue curiously.*" }, hi = { "*raises its head.*" },
              party = { "*sways side to side.*" }, rude = { "*hisses.*" } },
    frog = { nice = { "*ribbits contentedly.*" }, hi = { "*blinks at %p.*" }, party = { "*hops up and down.*" },
             rude = { "*croaks rudely.*" } },
    bug = { nice = { "*waves its antennae.*", "*skitters in a happy little circle.*" }, hi = { "*waves an antenna.*" },
            party = { "*skitters around wildly.*" }, rude = { "*plays dead.*" } },
    mech = { nice = { "*whirs happily.*", "*emits a pleased little beep.*" }, hi = { "*beeps twice.*" },
             party = { "*spins in place, gears clicking.*" }, rude = { "*sparks and buzzes angrily.*" } },
    whelp = { nice = { "*puffs a tiny smoke ring.*", "*chirps and nuzzles %p.*" }, hi = { "*flaps its little wings.*" },
              party = { "*does a wobbly loop in the air.*" }, rude = { "*sneezes a tiny spark at %p.*" } },
    spider = { nice = { "*clicks happily.*" }, hi = { "*raises a leg at %p.*" }, party = { "*taps all eight feet.*" },
               rude = { "*rears up, fangs out.*" } },
    dog = { nice = { "*wags its whole body.*", "*licks %p's hand.*" }, hi = { "*yips at %p.*" }, party = { "*chases its tail.*" },
            rude = { "*growls a tiny growl.*" } },
    ooze = { nice = { "*jiggles happily.*", "*leaves a slimy trail of affection.*" }, hi = { "*wobbles.*" },
             party = { "*bounces.*" }, rude = { "*gloops sadly.*" } },
    bear = { nice = { "*rolls over, delighted.*", "*hugs %p's leg.*" }, hi = { "*waves a paw.*" }, party = { "*tumbles over.*" },
             rude = { "*sits down and pouts.*" } },
    demon = { nice = { "*looks pleased, in a menacing sort of way.*" }, hi = { "*cackles.*" }, party = { "*does an evil little jig.*" },
              rude = { "*glares with burning eyes.*" } },
    pig = { nice = { "*oinks happily.*" }, hi = { "*snorts at %p.*" }, party = { "*wiggles its curly tail.*" },
            rude = { "*squeals and trots off.*" } },
    turtle = { nice = { "*stretches its neck out, slowly.*" }, hi = { "*blinks. Eventually.*" }, party = { "*shuffles. Very slowly.*" },
               rude = { "*pulls into its shell.*" } },
    murloc = { nice = { "*gurgles happily. Mrgle!*" }, hi = { "*waves a flipper. Mrglglgl!*" }, party = { "*dances a murloc dance.*" },
               rude = { "*gurgles angrily.*" } },
    snowman = { nice = { "*beams a coal smile.*" }, hi = { "*waves a twig arm.*" }, party = { "*spins and sheds a little snow.*" },
                rude = { "*drops its carrot nose.*" } },
    elf = { nice = { "*giggles.*" }, hi = { "*waves merrily.*" }, party = { "*jingles all the way.*" }, rude = { "*sticks out its tongue.*" } },
    deer = { nice = { "*nuzzles %p's hand.*" }, hi = { "*lifts its head.*" }, party = { "*prances.*" }, rude = { "*bolts.*" } },
    farm = { nice = { "*leans into %p.*" }, hi = { "*stares placidly.*" }, party = { "*chews thoughtfully.*" }, rude = { "*ignores %p.*" } },
    skunk = { nice = { "*raises its tail happily. Uh oh.*" }, hi = { "*sniffs %p.*" }, party = { "*stamps its feet.*" },
              rude = { "*raises its tail. Run.*" } },
    crab = { nice = { "*clacks its claws happily.*" }, hi = { "*waves a claw.*" }, party = { "*scuttles side to side.*" },
             rude = { "*pinches %p.*" } },
    other = { nice = { "*seems to like that.*" }, hi = { "*looks at %p as if THEY need a bath.*" }, party = { "*watches curiously.*" },
              rude = { "*backs away from %p.*" } },
}

---------------------------------------------------------------------------
-- What your hunter pet makes of them (lines adapt to its body as usual)
---------------------------------------------------------------------------
E.companionOwn = { group = "social", direct = true, chance = 0.9, cd = 120, icons = { "m_question2", "m_eye" },
    lines = { "*sniffs the %x. They'll be friends. Probably.*", "*circles the %x slowly.*", "*nudges the %x, curious.*" },
    wary = { "*keeps well away from the %x.*" },
    devoted = { "*lies down next to the %x, sharing %p.*" } }
E.jealous = { group = "social", chance = 0.8, cd = 90, traitChance = { diva = 2, sweet = 0.6, shy = 0.6 }, icons = { "m_heartdown", "m_huff" },
    lines = { "*watches %p fuss over the %x, ears back.*", "*sighs loudly at %p and the %x.*" },
    devoted = { "*shoves its head between %p and the %x. Jealous.*", "*nudges %p's hand away from the %x. Pet ME.*" },
    wary = { "*doesn't care about %p and the %x. Or pretends not to.*" } }
---------------------------------------------------------------------------
-- Watching
---------------------------------------------------------------------------
local ownCompanion -- the name of the companion you summoned last
-- on a flight path the game stows your companion; Pawnder keeps it with you
-- (Pawboy, the widget and its care carry on) and lets it out again after
local riding, landed -- landed = { name, time }
local function OnTaxi() return UnitOnTaxi and UnitOnTaxi("player") end
local Summoned, CheckJournal

---------------------------------------------------------------------------
-- What Pawnder remembers about your companions (for their page in the
-- Pawnder window): when you got it, how often it's out, who fusses over it.
---------------------------------------------------------------------------
local KIND_LABEL = {
    cat = "Cat", bird = "Bird", chicken = "Chicken", rodent = "Critter", rabbit = "Rabbit", snake = "Snake",
    frog = "Frog", bug = "Bug", mech = "Mechanical", whelp = "Whelpling", spider = "Spider", dog = "Pup",
    ooze = "Ooze", bear = "Cub", demon = "Little demon", pig = "Pig", turtle = "Turtle", murloc = "Murloc",
    snowman = "Snowman", elf = "Winter helper", deer = "Reindeer", other = "Companion",
    croc = "Crocolisk", raptor = "Raptor", crab = "Crab", skunk = "Skunk", farm = "Farm friend",
}
local function CharKey()
    return (Str(UnitName("player")) or "?") .. "-" .. (GetRealmName and Str(GetRealmName()) or "?")
end
local function Comp(name, create)
    local db = DB()
    if not db or not name then return nil end
    db.companions = db.companions or {}
    local char = CharKey()
    db.companions[char] = db.companions[char] or {}
    local c = db.companions[char][name]
    if not c and create then
        c = { since = time(), summons = 0, fromYou = 0, fromOthers = 0, jealous = 0, fans = {},
              kind = KindOf(name), moments = { { t = time(), icon = "m_pawheart", text = "Joined your adventures" } } }
        db.companions[char][name] = c
    end
    return c
end
local function CompMoment(c, icon, text)
    if not c then return end
    table.insert(c.moments, 1, { t = time(), icon = icon, text = text })
    for i = #c.moments, 11, -1 do c.moments[i] = nil end
    if hooks.windowChanged then pcall(hooks.windowChanged) end
end
-- companion care (the game part: needs, moods, care, the widget and Pawboy)
-- can be switched off (Settings, welcome screen). Companions themselves stay:
-- their pages, reactions, moments and friendships, just like hunter pets.
local function CareOn() local db = DB(); return not (db and db.careOff) end
NS.careOn = CareOn
-- switching it on or off (Settings, the welcome screen, /pawnder care on|off)
NS.setCare = function(on)
    local db = DB()
    if not db then return end
    db.careOff = not on or nil
    if not on then
        local pb = _G.PawnderPawboy
        if pb and pb:IsShown() then pb:Hide() end
    end
    for _, h in ipairs({ "widgetChanged", "windowChanged" }) do
        if hooks[h] then pcall(hooks[h]) end
    end
    if A.UpdateMacros then pcall(A.UpdateMacros, "macroPawboy") end
end
NS.companions = {
    Get = function(name) return Comp(name) end,
    List = function()
        local db = DB()
        local list = db and db.companions and db.companions[CharKey()] or {}
        local names = {}
        for n in pairs(list) do names[#names + 1] = n end
        table.sort(names, function(a, b) return (list[a].since or 0) < (list[b].since or 0) end)
        return names, list
    end,
    -- "pets" -> "nice": what an emote verb means (for petting hunters' pets too)
    VerbMood = function(w)
        w = type(w) == "string" and w:lower() or ""
        return VERB_MOOD[w] or VERB_MOOD[(w:gsub("es$", ""))] or VERB_MOOD[(w:gsub("s$", ""))]
    end,
    KindLabel = function(kind) return KIND_LABEL[kind or "other"] or "Companion" end,
    Current = function() return ownCompanion end,
    Riding = function() return riding and OnTaxi() and ownCompanion or nil end,
    Moment = function(c, icon, text) CompMoment(c, icon, text) end,
    Kind = function(name) return KindOf(name) end,
}

-- Nicknames: Forever's Pet Journal can't rename companions, so Pawnder keeps one. The journal name stays
-- the key (its memories are filed under it); the nickname is what you see, and what other Pawnder users
-- see when it says hello. Letters, spaces, ' and -, up to 24.
local NICK_MAX = 24
local function CleanNick(s)
    if type(s) ~= "string" then return nil end
    s = s:gsub("[^%a %'%-]", ""):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    if #s > NICK_MAX then s = s:sub(1, NICK_MAX):gsub("%s+$", "") end
    return s ~= "" and s or nil
end
NS.companions.CleanNick = CleanNick
NS.companions.Nick = function(name)
    local c = name and Comp(name)
    return c and type(c.nick) == "string" and c.nick ~= "" and c.nick or nil
end
-- the name to show: its nickname if it has one
NS.companions.Display = function(name)
    return NS.companions.Nick(name) or name
end
NS.companions.SetNick = function(name, nick)
    local c = name and Comp(name)
    if not c then return end
    local clean = CleanNick(nick)
    if clean == name then clean = nil end -- (its own name again: no nickname)
    local was = c.nick
    c.nick = clean
    if clean then A.Print(("%s is called %s now."):format(was or name, clean))
    elseif was then A.Print(("%s goes by %s again."):format(was, name)) end
    for _, h in ipairs({ "widgetChanged", "windowChanged", "pawboyChanged" }) do
        if hooks[h] then pcall(hooks[h]) end
    end
    if hooks.companionRenamed then pcall(hooks.companionRenamed, name) end
end
-- ask for a nickname: the UI kit's question box (Pawnder's own, not Blizzard's popups, which addons
-- can't use without the game blaming them for what Blizzard's code does next)
NS.companions.AskRename = function(name)
    name = name or ownCompanion
    if not name or not Comp(name) then A.Print("take a companion out first.") return end
    NS.kit.Prompt({
        title = "A nickname for " .. NS.companions.Display(name) .. "?",
        note = "Other Pawnder users will see it too.",
        value = NS.companions.Nick(name) or "", maxLetters = NICK_MAX,
        onSave = function(text) NS.companions.SetNick(name, text) end,
        onReset = function() NS.companions.SetNick(name, nil) end,
    })
end

local function CompanionReact(who, verb, target)
    local kind = KindOf(target) or "other"
    local c = Comp(target, true)
    local you = who == Str(UnitName("player"))
    local LIFE = NS.companionLife
    if c and (not c.kind or c.kind == "other") then c.kind = KindOf(c.species) or KindOf(target) or c.kind end
    if c and VERB_MOOD[verb] ~= "rude" then
        if you then
            c.fromYou = c.fromYou + 1
        else
            c.fromOthers = c.fromOthers + 1
            if not c.fans[who] and not LIFE then CompMoment(c, "m_twohearts", "Met " .. who) end
            c.fans[who] = (c.fans[who] or 0) + 1
        end
    end
    local mood = VERB_MOOD[verb] or "nice"
    -- its personality, its mood today and who's doing it (Pawnder_CompanionLife.lua)
    if LIFE and c then
        if you and hooks.companionCare then pcall(hooks.companionCare, target, mood) end
        LIFE.React(who, verb, mood, target, c, you)
        return
    end
    local lines = REACT[kind] and REACT[kind][mood] or REACT.other[mood]
    -- (not Lines.Fill: that fits lines to your hunter pet's body, not theirs)
    local text = Pick(lines):gsub("%%p", (tostring(who):gsub("%%", "%%%%")))
    -- your own fussing is care (Pawnder_Care): that says its own line instead
    -- your own /hug, /dance... at it also count as care (Pawnder_Care, quietly);
    -- its reaction goes out like any other, by your Reactions setting
    if who == Str(UnitName("player")) and hooks.companionCare then pcall(hooks.companionCare, target, mood) end
    if hooks.echo then pcall(hooks.echo, "chatter:social:companion", text, NS.companions.Display(target)) end
end

-- you summoned a companion (by its spell, the pet journal, or targeting it)
local lastSummon = 0
Summoned = function(name, spellID, icon, species, displayID)
    if not name then return end
    local again = name == ownCompanion and GetTime() - lastSummon < 30
    -- back out after a flight: the same trip, not a new one
    if landed and landed[1] == name and GetTime() - landed[2] < 120 then again = true end
    landed = nil
    local prev = ownCompanion
    ownCompanion = name
    local c = Comp(name, true)
    if prev ~= name then
        if prev and hooks.companionGone then pcall(hooks.companionGone, prev, name) end
        if hooks.companionOut then pcall(hooks.companionOut, name) end
    end
    if spellID then c.spellID = spellID end
    if icon then c.icon = icon end
    if displayID then c.displayID = displayID end
    if species then c.species = species end
    if not c.kind then c.kind = KindOf(species) or KindOf(name) end
    if again then return end
    lastSummon = GetTime()
    c.summons = c.summons + 1
    if c.summons == 10 or c.summons == 50 or c.summons == 100 then CompMoment(c, "m_star", "Out with you " .. c.summons .. " times") end
    if hooks.windowChanged then pcall(hooks.windowChanged) end
    C_Timer.After(1.5, function() Say("companionOwn", { x = name:lower() }) end)
end

-- the pet journal, where the game has one: which companion is out right now
local journalOut
CheckJournal = function()
    if not (C_PetJournal and C_PetJournal.GetSummonedPetGUID) then return end
    local ok, guid = pcall(C_PetJournal.GetSummonedPetGUID)
    if not ok or not guid or (IsSecret and IsSecret(guid)) then
        -- stowed for a flight: it's still with you
        if ownCompanion and OnTaxi() then riding = true return end
        -- landed and it didn't come back out by itself: it's put away, by the game
        local byGame = riding
        if riding then
            riding = nil
            landed = { ownCompanion, GetTime() }
            journalOut = journalOut or true
        end
        -- put away: the journal says nothing is out any more
        if journalOut then
            journalOut = nil
            local was = ownCompanion
            ownCompanion = nil
            if was and hooks.companionGone then pcall(hooks.companionGone, was, nil, byGame) end
            if hooks.windowChanged then pcall(hooks.windowChanged) end
        end
        return
    end
    riding = nil -- (it came back out by itself after the flight)
    if guid == journalOut then return end
    journalOut = guid
    local ok2, _, custom, _, _, _, displayID, _, name, icon = pcall(C_PetJournal.GetPetInfoByPetID, guid)
    if not ok2 then return end
    local n = Str(custom) or Str(name)
    if n and n ~= "" then
        local c = Comp(n, true)
        if c then c.petGUID = guid end
        Summoned(n, nil, icon, Str(name), type(displayID) == "number" and displayID or nil)
    end
end

-- targeting your own companion also tells us it's out ("<Cletus Everglade's Companion>")
local function CheckTarget()
    if not UnitExists("target") or Str(UnitCreatureType("target")) ~= "Non-combat Pet" then return end
    local name = Str(UnitName("target"))
    if not name or name == ownCompanion or not (C_TooltipInfo and C_TooltipInfo.GetUnit) then return end
    local ok, data = pcall(C_TooltipInfo.GetUnit, "target")
    local me = Str(UnitName("player"))
    if not ok or type(data) ~= "table" or not me then return end
    for _, line in ipairs(data.lines or {}) do
        local t = Str(line.leftText)
        if t and t:find(me, 1, true) and (t:find("Companion", 1, true) or t:find("Pet", 1, true)) then
            Summoned(name)
            return
        end
    end
end

NS.companions.CheckJournal = function() pcall(CheckJournal) end

local f = CreateFrame("Frame")
for _, e in ipairs({ "UNIT_SPELLCAST_SUCCEEDED", "CHAT_MSG_TEXT_EMOTE", "COMPANION_UPDATE", "PET_JOURNAL_LIST_UPDATE",
                     "PLAYER_TARGET_CHANGED", "PLAYER_ENTERING_WORLD" }) do
    pcall(f.RegisterEvent, f, e)
end
f:SetScript("OnEvent", function(_, e, a1, a2, a3)
    local db = DB()
    -- (the thoughts switch is a hunter setting: non-hunters can't see it)
    if not db or (not db.enabled and NS.isHunter()) then return end
    if e == "COMPANION_UPDATE" or e == "PET_JOURNAL_LIST_UPDATE" then
        C_Timer.After(0.5, CheckJournal)
    elseif e == "UNIT_SPELLCAST_SUCCEEDED" then
        if a1 ~= "player" then return end
        local name = A.SpellName(a3)
        if not name then return end
        -- old-style companions: the spell is the companion ("Orange Tabby", or "Summon Orange Tabby")
        local plain = name:gsub("^Summon ", "")
        if COMPANIONS[plain] then
            Summoned(plain, a3)
        else
            C_Timer.After(1, CheckJournal) -- a pet journal summon, maybe
        end
    elseif e == "PLAYER_TARGET_CHANGED" then
        pcall(CheckTarget)
    elseif e == "PLAYER_ENTERING_WORLD" then
        C_Timer.After(3, CheckJournal)
    elseif e == "CHAT_MSG_TEXT_EMOTE" then
        local text = Str(a1)
        if not text then return end
        local pet = NS.isHunter() and Str(UnitName("pet"))
        if pet and text:find(pet, 1, true) then return end -- your hunter pet: gestures handle it
        -- find the verb; whoever comes before it is the actor (names can be two words)
        local who, verb, rest
        local init = 1
        while true do
            local st, en, word = text:find(" (%a+)", init)
            if not st then break end
            local w = word:lower()
            local base = w
            if VERB_MOOD[w:gsub("s$", "")] then base = w:gsub("s$", "") elseif VERB_MOOD[w:gsub("es$", "")] then base = w:gsub("es$", "") end
            if VERB_MOOD[base] and st > 1 then
                who, verb, rest = text:sub(1, st - 1), base, text:sub(en + 2)
                break
            end
            init = en + 1
        end
        if not who or not rest then return end
        local you = who == "You"
        -- only your own companion
        local target = ownCompanion
        if not target or not rest:find(target, 1, true) then return end
        -- other players fussing over it: only if it reacts to other people (Personality & Chat)
        if not you and db.react and db.react.social == false then return end
        local actor = you and (Str(UnitName("player")) or "you") or who
        C_Timer.After(0.15, function()
            CompanionReact(actor, verb, target)
            -- and your hunter pet has opinions about you fussing over someone else
            if you and VERB_MOOD[verb] == "nice" and NS.isHunter() and A.HasLivePet() then
                C_Timer.After(1.2, function()
                    if Say("jealous", { x = target:lower() }) then
                        local c = Comp(target)
                        if c then
                            c.jealous = c.jealous + 1
                            if c.jealous == 1 then CompMoment(c, "m_huff", "Made " .. (Str(UnitName("pet")) or "your pet") .. " jealous") end
                        end
                    end
                end)
            end
        end)
    end
end)
