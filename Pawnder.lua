-- Pawnder: thought bubbles for your hunter pet.
-- Target: WoW: Forever (interface 16001).
-- Pawnder draws its own pet frame and the pet's thoughts pop out of the
-- portrait. Values the client may hide in combat are guarded, so a hidden
-- value means "no bubble", never an error.

local ADDON, NS = ...
local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"

---------------------------------------------------------------------------
-- Settings
---------------------------------------------------------------------------
local DEFAULTS = {
    enabled      = true,
    showText     = false, -- short caption beside the bubble
    chatter      = true,  -- idle/random chatter
    chatterRate  = 60,    -- average seconds between chatter lines
    scale        = 1.0,   -- bubble size
    frameScale   = 1.0,   -- pet frame size
    style        = "full", -- full | mini | portrait
    barTextAlways = false, -- bar numbers only on hover unless this is on
    -- where lines go: off (pet frame only) | self (your chat, only you) | public (your emote, on your next key press or button)
    chatChatter   = "self", -- its own lines: things it notices, stories, its life
    chatReactions = "self", -- reactions to people: /pet, /hug, /kiss, other players and their pets
    windowAlpha  = 0.85, -- the Pawnder window's background
    windowBorder = "pawnder", -- pawnder | classic
    talk         = "normal", -- quiet | calm | normal | chatty: how often the pet speaks up on its own
    dungeonTalk  = "paused", -- paused | spaced | normal: its own chatter in dungeons and raids
    react        = { life = true, actions = true, world = true, social = true, memory = true },
    tools        = { stanceGuard = true, macroFeed = true, macroStance = true, macroPet = true, macroWindow = true, macroPawboy = true },
    tip          = { happiness = true, loyalty = true, tp = true, xp = true, diet = true },
    duration     = 4.0,   -- seconds a bubble stays up
    theme        = "pawnder", -- pawnder | modern | blizzard
    matchBlizzard = true, -- 100% = Blizzard pet frame size, following Edit Mode
}

local db
local ResetCharSettings -- (below, with Init)

local function CopyDefaults(src, dst)
    for k, v in pairs(src) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then dst[k] = {} end
            CopyDefaults(v, dst[k])
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
end

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function IsSecret(v)
    return issecretvalue ~= nil and issecretvalue(v)
end

local function SafeNumber(v)
    if v == nil or IsSecret(v) or type(v) ~= "number" then return nil end
    return v
end

local function SpellName(id)
    if id == nil or IsSecret(id) then return nil end
    if C_Spell and C_Spell.GetSpellName then
        local ok, name = pcall(C_Spell.GetSpellName, id)
        if ok then return name end
    elseif GetSpellInfo then
        local ok, name = pcall(GetSpellInfo, id)
        if ok then return name end
    end
end

local function Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c, d = pcall(fn, ...)
    if ok then return a, b, c, d end
end

local function Pick(t) return t[math.random(#t)] end

---------------------------------------------------------------------------
-- Pet info. WoW: Forever keeps these in C_PetInfo (older clients had
-- globals). The exact return shapes aren't documented, so each reader
-- accepts a number, text or a table and digs out what it needs.
---------------------------------------------------------------------------
local function PetAPI(name)
    local fn = C_PetInfo and C_PetInfo[name]
    if type(fn) ~= "function" then fn = _G[name] end
    return type(fn) == "function" and fn or nil
end

local function Raw(name)
    local fn = PetAPI(name)
    if not fn then return nil end
    local r = { pcall(fn) }
    if not r[1] or r[2] == nil then
        local r2 = { pcall(fn, "pet") }
        if r2[1] and r2[2] ~= nil then r = r2 end
    end
    if not r[1] then return nil end
    table.remove(r, 1)
    return r
end

local function Field(t, keys, kind)
    for _, k in ipairs(keys) do
        local v = t[k]
        if type(v) == kind and not IsSecret(v) then return v end
    end
end

local HAPPY_WORDS = { unhappy = 1, content = 2, happy = 3 }

-- 1 unhappy, 2 content, 3 happy; plus damage % when given
local function PetHappiness()
    local r = Raw("GetPetHappiness")
    if not r then return nil end
    local a, b = r[1], r[2]
    if a == nil or IsSecret(a) then return nil end
    if type(a) == "table" then
        local h = Field(a, { "happiness", "happinessLevel", "level", "state", "value", "index" }, "number")
        if not h then
            local w = Field(a, { "name", "text", "state", "label" }, "string")
            h = w and HAPPY_WORDS[w:lower()]
        end
        return h, Field(a, { "damagePercentage", "damagePercent", "damage", "damageModifier" }, "number")
    elseif type(a) == "string" then
        return HAPPY_WORDS[a:lower()], SafeNumber(b)
    end
    return SafeNumber(a), SafeNumber(b)
end

-- loyalty level (number) and a display text
-- loyalty can come back as just its name
local LOYALTY_NAMES = { rebellious = 1, unruly = 2, submissive = 3, dependable = 4, faithful = 5, ["best friend"] = 6 }
local function LoyaltyFromText(t)
    if type(t) ~= "string" or IsSecret(t) then return nil end
    local n = tonumber(t:match("(%d+)"))
    if n then return n end
    local low = t:lower()
    for word, lvl in pairs(LOYALTY_NAMES) do if low:find(word, 1, true) then return lvl end end
end
local function PetLoyalty()
    local r = Raw("GetPetLoyalty")
    if not r then return nil end
    local a, b = r[1], r[2]
    if a == nil or IsSecret(a) then return nil end
    if type(a) == "table" then
        local lvl = Field(a, { "loyaltyLevel", "level", "rank", "value" }, "number")
        local name = Field(a, { "name", "text", "loyaltyText", "label" }, "string")
        return lvl or LoyaltyFromText(name), name
    elseif type(a) == "string" then
        return LoyaltyFromText(a) or LoyaltyFromText(b), a
    elseif type(a) == "number" then
        return a, type(b) == "string" and not IsSecret(b) and b or nil
    end
end

local function PetTrainingPoints()
    local r = Raw("GetPetTrainingPoints")
    if not r then return nil end
    local a, b = r[1], r[2]
    if type(a) == "table" then
        local free = Field(a, { "available", "unspent", "remaining", "points" }, "number")
        if free then return free end
        local total, spent = Field(a, { "total", "totalPoints" }, "number"), Field(a, { "spent", "spentPoints" }, "number")
        if total then return total - (spent or 0) end
        return nil
    end
    local total, spent = SafeNumber(a), SafeNumber(b)
    if total and spent and spent > 0 and spent <= total then return total - spent end
    return total
end

local function PetExperience()
    local r = Raw("GetPetExperience")
    if not r then return nil end
    local a, b = r[1], r[2]
    if type(a) == "table" then
        return Field(a, { "current", "currentXP", "xp", "value" }, "number"), Field(a, { "max", "maxXP", "nextLevelXP", "total" }, "number")
    end
    return SafeNumber(a), SafeNumber(b)
end

-- food names (lowercase), whatever form the client hands them over in
local function FoodName(v)
    if type(v) == "string" and not IsSecret(v) then return v:lower() end
    if type(v) == "table" then
        local n = Field(v, { "name", "foodType", "type", "text" }, "string")
        if n then return n:lower() end
        local id = Field(v, { "id", "foodTypeID", "type", "value" }, "number")
        if id then v = id end
    end
    if type(v) == "number" and not IsSecret(v) and type(Enum) == "table" then
        for ename, e in pairs(Enum) do
            if type(ename) == "string" and ename:find("Food") and type(e) == "table" then
                for k, val in pairs(e) do
                    if val == v and type(k) == "string" then return k:lower() end
                end
            end
        end
    end
end

local function PetFoodTypes()
    local r = Raw("GetPetFoodTypes")
    local out = {}
    if not r then return out end
    local list = r
    if #r == 1 and type(r[1]) == "table" and not IsSecret(r[1]) then list = r[1] end
    for _, v in ipairs(list) do
        local n = FoodName(v)
        if n then out[#out + 1] = n end
    end
    return out
end

-- /pawnder petinfo: show exactly what the client returns
local function Dump(v, depth)
    depth = depth or 0
    if IsSecret(v) then return "<hidden>" end
    if type(v) ~= "table" then return tostring(v) end
    if depth > 1 then return "{...}" end
    local parts = {}
    for k, val in pairs(v) do parts[#parts + 1] = tostring(k) .. "=" .. Dump(val, depth + 1) end
    return "{" .. table.concat(parts, ", ") .. "}"
end
local function PetInfoReport()
    for _, n in ipairs({ "GetPetHappiness", "GetPetLoyalty", "GetPetTrainingPoints", "GetPetFoodTypes", "GetPetExperience" }) do
        local fn = PetAPI(n)
        if not fn then
            print("  " .. n .. ": not available")
        else
            local r = Raw(n) or {}
            local parts = {}
            for i = 1, #r do parts[i] = Dump(r[i]) end
            print("  " .. n .. ": " .. (#parts > 0 and table.concat(parts, ", ") or "nothing"))
        end
    end
    local h = PetHappiness(); local l, lt = PetLoyalty()
    print(("  Pawnder reads: happiness %s, loyalty %s (%s), TP %s, foods %s"):format(
        tostring(h), tostring(l), tostring(lt), tostring(PetTrainingPoints()), table.concat(PetFoodTypes(), "/")))
end

local function Print(msg)
    print("|cffe8b04aPawnder|r: " .. msg)
end

local function HasLivePet()
    return UnitExists("pet") and not UnitIsDeadOrGhost("pet")
end

local hooks = {} -- filled in later by the pet frame

-- Pawnder comes in two modes. Hunters get everything. Everyone else gets
-- companion pets and making friends with hunters' pets, and never sees the
-- hunter side (no pet frame, thoughts, hunter macros or settings).
local function IsHunter()
    local _, class = UnitClass("player")
    return class == "HUNTER"
end
NS.isHunter = IsHunter
-- what a non-hunter keeps: only these macros
local COMPANION_MACROS = { macroWindow = true, macroPawboy = true }

local function InCombat()
    return UnitAffectingCombat("player") or UnitAffectingCombat("pet")
end

---------------------------------------------------------------------------
-- What the pet can think
-- prio: higher interrupts lower. cd: seconds before the same thought repeats.
---------------------------------------------------------------------------
local WARN, GOOD, CHAT, BAD = { 1, .82, .3 }, { .55, 1, .45 }, { .95, .9, .8 }, { 1, .4, .35 }

-- icon = one picture, icons = pick one at random, diet = a food bubble
-- matching what this pet eats ("" plain, "_urgent", "_sad").
local THOUGHTS = {
    -- mood / needs
    hungry    = { diet = "",        prio = 3, cd = 120, color = WARN, lines = { "I could eat...", "Is that a snack?", "*tummy rumbles*", "Feed me?" } },
    hungrier  = { diet = "_urgent", prio = 4, cd = 200, color = WARN, lines = { "FOOD. NOW.", "So... hungry...", "I'd eat anything right now." } },
    unhappy   = { diet = "_sad",    prio = 5, cd = 60,  color = BAD,  lines = { "You never feed me...", "I'm SO hungry.", "Thinking about running away..." } },
    eating    = { icons = { "m_heart", "m_hearts_pink", "m_pawheart", "m_sparkleheart" }, prio = 4, cd = 5, color = GOOD, lines = { "Nom nom nom!", "*crunch crunch*", "Delicious!" } },
    happy     = { icons = { "happy", "m_heart", "m_sun", "m_sparklepaw", "m_hearts_pink", "m_glowpaw" }, prio = 3, cd = 60, color = GOOD, lines = { "I'm so happy!", "Best. Master. Ever.", "<3" } },
    content   = { icons = { "content", "m_heart2" }, prio = 2, cd = 60, color = WARN, lines = { "I'm okay...", "Could be better." } },
    -- health
    heal      = { icon = "heal",      prio = 4, cd = 15,  color = WARN, lines = { "Heal me!", "Ow, ow, ow!", "A little help here?" } },
    critical  = { icon = "critical",  prio = 6, cd = 10,  color = BAD,  lines = { "I'm dying here!", "HELP!", "Not like this!" } },
    mended    = { icons = { "mended", "m_pawheart" }, prio = 4, cd = 8, color = GOOD, lines = { "Ahh, much better.", "Thanks!", "Good as new!" } },
    dead      = { icon = "ghost",     prio = 7, cd = 5,   color = CHAT, lines = { "Tell my story...", "Avenge me...", "Revive me?" } },
    revived   = { icons = { "levelup", "m_rainbow" }, prio = 5, cd = 5, color = GOOD, lines = { "I'm back!", "What did I miss?" } },
    -- progress
    levelup   = { icons = { "levelup", "m_star", "m_crown" }, prio = 6, cd = 2, color = GOOD, lines = { "Level up!", "I feel stronger!", "Ding!" } },
    loyalty   = { icons = { "loyalty", "m_twohearts", "m_sparkleheart", "m_purplehearts" }, prio = 6, cd = 2, color = GOOD, lines = { "I trust you more!", "Loyal to the end!", "We're a real team now." } },
    progress  = { icons = { "follow", "m_bulb" }, prio = 1, cd = 30, color = CHAT, lines = { "Getting stronger...", "Almost there!", "Learning lots!" } },
    -- combat
    alert     = { icons = { "alert", "m_bang", "m_bangbang" }, prio = 2, cd = 25, color = WARN, lines = { "Danger!", "Enemy!", "Look out!" } },
    attack    = { icon = "combat",    prio = 2, cd = 20,  color = BAD,  lines = { "Get 'em!", "For the pack!", "Rrrraah!" } },
    claws     = { icons = { "claws", "m_anger" }, prio = 1, cd = 25, color = CHAT, lines = { "Rawr!", "*slash*", "Take that!" } },
    howl      = { icon = "howl",      prio = 3, cd = 15,  color = WARN, lines = { "AROOOO!", "*growl*", "Back off!" } },
    rage      = { icons = { "m_fire", "m_anger", "howl" }, prio = 3, cd = 15, color = BAD, lines = { "RAAAGH!", "Now I'm angry!" } },
    dash      = { icon = "dash",      prio = 2, cd = 15,  color = CHAT, lines = { "Zoom!", "Gotta go fast!", "Wheee!" } },
    shell     = { icon = "shell",     prio = 3, cd = 15,  color = CHAT, lines = { "Nope.", "Turtle time.", "Can't touch this." } },
    dizzy     = { icons = { "dizzy", "m_tornado" }, prio = 3, cd = 20, color = WARN, lines = { "Master?! Snap out of it!", "Everything's spinning...", "Seeing stars..." } },
    victory   = { icons = { "paw", "m_thumbsup", "m_bone", "m_star" }, prio = 1, cd = 40, color = GOOD, lines = { "Good hunt!", "Easy.", "Who's next?", "Can I eat that?" } },
    -- stances / commands
    passive   = { icons = { "passive", "m_huff" }, prio = 2, cd = 5, color = CHAT, lines = { "Fine, I'll just watch.", "No fighting. Got it." } },
    defensive = { icon = "defensive", prio = 2, cd = 5,   color = CHAT, lines = { "I've got your back.", "Guarding you." } },
    aggressive= { icon = "target",    prio = 2, cd = 5,   color = BAD,  lines = { "Everything is prey.", "Let me at 'em!" } },
    follow    = { icons = { "paw", "m_pawprints" }, prio = 1, cd = 10, color = CHAT, lines = { "Right behind you!", "Coming!" } },
    stay      = { icons = { "sleep", "m_dots" }, prio = 1, cd = 10, color = CHAT, lines = { "I'll... stay.", "Waiting here." } },
    -- hunter spells
    mark      = { icon = "target",    prio = 2, cd = 20,  color = BAD,  lines = { "That one?", "Target locked." } },
    feign     = { icons = { "blind", "m_interrobang" }, prio = 3, cd = 15, color = WARN, lines = { "Wait... where'd you go?", "Are you... dead?", "MASTER?!" } },
    eyes      = { icons = { "eye", "m_eye" }, prio = 3, cd = 15, color = CHAT, lines = { "Hey, get out of my head!", "Seeing through my eyes, huh?" } },
    tracking  = { icons = { "search", "m_magnify", "m_bulb" }, prio = 1, cd = 30, color = CHAT, lines = { "*sniff sniff*", "I smell something..." } },
    summoned  = { icons = { "paw", "m_bangbang", "m_glowpaw" }, prio = 3, cd = 10, color = GOOD, lines = { "Ready!", "Reporting for duty!", "Did you miss me?" } },
    -- idle
    sleepy    = { icons = { "sleep", "m_zzz" }, prio = 1, cd = 240, color = CHAT, lines = { "Zzz...", "*yawn*", "Five more minutes..." } },
}

-- Random out-of-combat chatter, chosen by mood.
-- mood: any | happy (happiness 3) | fed (2 or 3) | hungry (2) | unhappy (1)
local CHATTER = {
    -- idle / bored
    { mood = "any",     icons = { "m_dots", "m_question", "m_pawquestion", "confused" }, lines = { "...", "What's that noise?", "Where are we going?", "Why are we here?" } },
    { mood = "any",     icons = { "m_leaf" },      lines = { "*watches a leaf blow by*", "Ooh, a breeze." } },
    -- curious / observant
    { mood = "any",     icons = { "m_eye", "eye", "m_magnify", "search", "m_question2", "m_pawprints" }, lines = { "*sniff sniff*", "Something's out there.", "Tracks! Fresh ones.", "Keeping watch." } },
    { mood = "any",     icons = { "m_butterfly" }, lines = { "Butterfly!", "Must... not... chase..." } },
    -- environmental interest
    { mood = "any",     icons = { "m_rabbit" },    lines = { "Smells like rabbit...", "Rabbit. RABBIT." } },
    { mood = "any",     icons = { "m_squirrel" },  lines = { "Is that a squirrel?", "I'm watching you, squirrel." } },
    { mood = "any",     icons = { "m_bird" },      lines = { "Was that a bird?!", "Birds. Taunting me." } },
    { mood = "any",     icons = { "m_grass" },     lines = { "Nice grass.", "*rolls in the grass*" } },
    -- happy / content / playful / affectionate
    { mood = "happy",   icons = { "m_heart", "m_sun", "m_sparklepaw", "m_hearts_pink", "m_glowpaw", "m_rainbow" }, lines = { "I love adventures!", "What a day!", "*happy noises*" } },
    { mood = "happy",   icons = { "m_bone", "m_bangbang", "m_ham", "m_fish" }, lines = { "Play with me!", "Fetch? FETCH?", "Treat?" } },
    { mood = "happy",   icons = { "m_heart2", "m_twohearts", "m_pawheart", "m_sparkleheart", "m_purplehearts", "m_heartsparkle" }, lines = { "You're the best.", "Love you, master.", "*nuzzles*" } },
    { mood = "happy",   icons = { "m_crown", "m_thumbsup", "m_star" }, lines = { "We're the best team.", "Nailed it.", "I'm a good pet." } },
    -- getting peckish
    { mood = "hungry",  icons = { "m_whereham", "m_ham", "m_fish" }, lines = { "Smells like dinner...", "Is it snack time?" } },
    { mood = "hungry",  diet = "",                 lines = { "Thinking about food...", "Snack?" } },
    -- unhappy: sad and grumpy
    { mood = "unhappy", icons = { "m_broken", "m_rain", "m_tear", "m_heartdown", "m_whereham" }, lines = { "*sigh*", "Nobody feeds me.", "*sad whimper*" } },
    { mood = "unhappy", icons = { "m_anger", "m_huff", "m_tornado", "m_fire" }, lines = { "Hmph.", "*grumbles*", "Don't talk to me." } },
}

-- Spell names -> thought keys (English client names).
local PLAYER_SPELLS = {
    ["Feed Pet"] = "eating", ["Mend Pet"] = "mended", ["Feign Death"] = "feign",
    ["Eyes of the Beast"] = "eyes", ["Hunter's Mark"] = "mark", ["Bestial Wrath"] = "rage",
    ["Intimidation"] = "howl", ["Track Beasts"] = "tracking", ["Track Humanoids"] = "tracking",
    ["Track Undead"] = "tracking", ["Track Demons"] = "tracking", ["Track Elementals"] = "tracking",
    ["Track Giants"] = "tracking", ["Track Dragonkin"] = "tracking", ["Track Hidden"] = "tracking",
}
local PET_SPELLS = {
    ["Growl"] = "howl", ["Furious Howl"] = "howl", ["Dash"] = "dash", ["Dive"] = "dash",
    ["Shell Shield"] = "shell", ["Claw"] = "claws", ["Bite"] = "claws", ["Screech"] = "howl",
    ["Charge"] = "dash", ["Prowl"] = "eyes", ["Scorpid Poison"] = "claws", ["Lightning Breath"] = "howl",
}

---------------------------------------------------------------------------
-- The Pawnder pet frame
-- Built from the Pawnder art: an empty frame, a ring overlay that changes
-- colour with the pet's state, and bars/icons laid into its slots. The
-- layout is in art pixels; ApplySkin places everything.
-- It's a secure unit button for "pet": left-click targets your pet,
-- right-click opens its menu, and the game shows/hides it with your pet.
---------------------------------------------------------------------------
local TEX = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"

local VANILLA_MOODS = {
    mood_happy = "vmood_smile", mood_content = "vmood_heart", mood_unhappy = "vmood_broken",
    mood_heartbroken = "vmood_broken", mood_heartdown = "vmood_broken", mood_sad = "vmood_broken",
    mood_loved = "vmood_heart", mood_healed = "vmood_heart", mood_levelup = "vmood_smile",
    mood_sleep = "vmood_zzz", mood_angry = "vmood_anger", mood_alert = "vmood_bang",
    mood_confused = "vmood_question", mood_dizzy = "vmood_question",
    mood_fight = "vst_aggressive", mood_hungry = "@food",
}

-- Layouts, in pixels of each style's art. Anything a style leaves out is hidden.
local SKINS = {
    full = {
        label = "Full", width = 180, art = { 755, 275 },
        bg = { "van_bg", 186 / 256 }, ringPrefix = "van_ring_", ring = { 0, 0, 250, 275, 170 / 256, 186 / 256 },
        barPrefix = "van_bar_", stancePrefix = "vst_", foodPrefix = "vfood_", moodMap = VANILLA_MOODS,
        portrait = { 128, 118, 98 },
        level = { 53, 224, 9 },
        name = { 262, 68, 300, 10 }, family = 725, familyFont = 8, infoFont = 8,
        stance = { 700, 230, 40 },
        bars = { x = 265, w = 454, { y = 102, h = 23 }, { y = 137, h = 23 }, { y = 171, h = 23 }, font = 8, percent = true },
        mood = { 262, 230, 38 },
        info = { 290, 231, 325 },
        food = { { 638, 230 }, size = 36 }, -- one slot; cycles through the diet
        bubble = { -40, -10 },
    },
    mini = {
        label = "Mini", width = 151, art = { 395, 147 }, -- widened so names fit ~10 characters
        bg = { "mini_bg", 191 / 256 }, ringPrefix = "mini_ring_", ring = { 0, 0, 395, 147, 1, 191 / 256 },
        barPrefix = "van_bar_", stancePrefix = "vst_", foodPrefix = "vfood_", moodMap = VANILLA_MOODS,
        portrait = { 65, 65, 50 },
        level = { 32, 115, 8 },
        name = { 142, 40, 162, 9 },
        stance = { 358, 62, 34 },
        bars = { x = 140, w = 184, { y = 54, h = 14 }, { y = 76, h = 19 }, font = 7 },
        mood = { 314, 40, 20 },
        bubble = { -26, -6 },
    },
    portrait = { -- round portrait with straight bars underneath
        label = "Portrait", width = 110, art = { 260, 248 }, matchBy = "width",
        bg = { "por_bg", 244 / 256 }, ringPrefix = "por_ring_", ring = { 64, 8, 132, 133, 127 / 128, 1 },
        barPrefix = "van_bar_", stancePrefix = "vst_", foodPrefix = "vfood_", moodMap = VANILLA_MOODS,
        portrait = { 127, 69, 52 },
        level = { 89, 115, 9 },
        badge = { 165, 115, 38 },
        stance = { 165, 115, 26 },
        bars = { x = 13, w = 235, { y = 153, h = 24 }, { y = 185, h = 24 }, { y = 217, h = 24 }, font = 8, percent = true },
        bubble = { -30, -6 },
    },
}
local STYLE_ORDER = { "full", "mini", "portrait" }

-- Modern theme: same layouts, flat art
local WHITE = { 0.95, 0.95, 0.95 }
local MODERN = {
    -- square portraits with the level in a badge at the bottom-left corner
    full     = { bg = { "mod_bg", 186 / 256 }, ringPrefix = "mod_ring_", barPrefix = "mod_bar_", nameColor = WHITE, levelColor = WHITE,
                 portraitMask = "mod_mask_square", level = { 62, 198, 9 } },
    mini     = { bg = { "mod_mini_bg", 191 / 256 }, ringPrefix = "mod_mini_ring_", barPrefix = "mod_bar_", nameColor = WHITE, levelColor = WHITE,
                 portraitMask = "mod_mask_square", level = { 36, 101, 8 } },
    portrait = { bg = { "mod_por_bg", 244 / 256 }, ringPrefix = "mod_por_ring_", barPrefix = "mod_bar_", badgeFile = "mod_badge", levelColor = WHITE,
                 portraitMask = "mod_mask_square", level = { 95, 107, 9 } },
}
local SK -- the active style
local FONT_BOOST = 1     -- text grows a little when the frame is drawn small
local ApplyScale         -- defined with the frame placement code
local function UsingPawnder() return not PawnderCharDB or PawnderCharDB.theme ~= "blizzard" end
local K = 1
local function P(v) return v * K end -- art pixels -> screen pixels

local pf = CreateFrame("Button", "PawnderPetFrame", UIParent, "SecureUnitButtonTemplate")
pf:SetFrameStrata("LOW")
pf:SetAttribute("unit", "pet")
pf:SetAttribute("type1", "target")
pf:SetAttribute("type2", "togglemenu")
pf:RegisterForClicks("AnyUp")
pf:SetMovable(true)
pf:SetClampedToScreen(true)

local function Font(template, size, justify)
    local fs = pf:CreateFontString(nil, "OVERLAY", template)
    local font = fs:GetFont()
    if font then fs:SetFont(font, size, "") end
    fs:SetShadowOffset(0, 0)
    fs:SetJustifyH(justify or "LEFT")
    return fs
end
local function SetFontSize(fs, size)
    local font = fs:GetFont()
    if font then fs:SetFont(font, math.floor(size * FONT_BOOST + 0.5), "") end
    fs:SetShadowOffset(0, 0)
end

local bg = pf:CreateTexture(nil, "BACKGROUND")
local portrait = pf:CreateTexture(nil, "BORDER")
local mask = pf:CreateMaskTexture()
mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
mask:SetAllPoints(portrait)
portrait:AddMaskTexture(mask)
local badgeTex = pf:CreateTexture(nil, "ARTWORK", nil, 2)
local ring = pf:CreateTexture(nil, "ARTWORK", nil, 1)
local ringGlow = pf:CreateTexture(nil, "ARTWORK", nil, 2)
ringGlow:SetBlendMode("ADD")
ringGlow:SetAlpha(0)
local levelText = Font("GameFontNormal", 13, "CENTER")
local nameText = Font("GameFontNormal", 13)
nameText:SetWordWrap(false)
local familyText = Font("GameFontDisable", 10, "RIGHT")
local stanceIcon = pf:CreateTexture(nil, "ARTWORK", nil, 3)
local moodIcon = pf:CreateTexture(nil, "ARTWORK")
local infoText = Font("GameFontNormalSmall", 10)
infoText:SetWordWrap(false)
local foodSlots = { pf:CreateTexture(nil, "ARTWORK"), pf:CreateTexture(nil, "ARTWORK") }

local function Bar()
    local bar = CreateFrame("StatusBar", nil, pf)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    local mid = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    local right = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    right:SetPoint("RIGHT", bar, "RIGHT", -3, 0)
    bar.mid, bar.right = mid, right
    return bar
end
local hpBar, powerBar, xpBar = Bar(), Bar(), Bar()
local bars = { hpBar, powerBar, xpBar }

local hovering = false
local function UpdateBarText()
    local show = hovering or (db and db.barTextAlways) or false
    for _, bar in ipairs(bars) do
        bar.mid:SetShown(show)
        bar.right:SetShown(show and SK ~= nil and SK.bars ~= nil and SK.bars.percent == true)
    end
end

local function Place(t, x, y, w, h)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", pf, "TOPLEFT", P(x), -P(y))
    t:SetSize(P(w), P(h))
end
local function PlaceCentered(t, cx, cy, size) Place(t, cx - size / 2, cy - size / 2, size, size) end

local holder -- the bubble; created below, anchored by ApplySkin
local AnchorBubble

-- Bubble tail on the portrait of whichever pet frame is in use
function AnchorBubble()
    if not holder then return end
    holder:ClearAllPoints()
    if UsingPawnder() then
        holder:SetPoint("BOTTOMLEFT", portrait, "TOPRIGHT", P(SK.bubble[1]), P(SK.bubble[2]))
    else
        local bp = _G.PetPortrait or (PetFrame and (PetFrame.portrait or PetFrame.Portrait)) or PetFrame or UIParent
        holder:SetPoint("BOTTOMLEFT", bp, "TOPRIGHT", -8, -6)
    end
end

local function ApplySkin(name)
    local base = SKINS[name] or SKINS.full
    local over = PawnderCharDB and PawnderCharDB.theme == "modern" and MODERN[name] or nil
    SK = over and setmetatable(over, { __index = base }) or base
    local nc, lc = SK.nameColor or { 1, 0.82, 0 }, SK.levelColor or { 1, 0.82, 0 }
    nameText:SetTextColor(nc[1], nc[2], nc[3]); levelText:SetTextColor(lc[1], lc[2], lc[3])
    K = SK.width / SK.art[1]
    pf:SetSize(SK.width, P(SK.art[2]))

    Place(bg, 0, 0, SK.art[1], SK.art[2])
    bg:SetTexture(TEX .. SK.bg[1])
    bg:SetTexCoord(0, 1, 0, SK.bg[2])

    local p = SK.portrait
    PlaceCentered(portrait, p[1], p[2], p[3] * 2)
    mask:SetTexture(SK.portraitMask and (TEX .. SK.portraitMask) or "Interface\\CharacterFrame\\TempPortraitAlphaMask",
        "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    local rb = SK.ring
    for _, t in ipairs({ ring, ringGlow }) do
        Place(t, rb[1], rb[2], rb[3], rb[4])
        t:SetTexCoord(0, rb[5], 0, rb[6])
    end
    badgeTex:SetShown(SK.badge ~= nil)
    if SK.badge then
        badgeTex:SetTexture(TEX .. (SK.badgeFile or "por_badge"))
        PlaceCentered(badgeTex, SK.badge[1], SK.badge[2], SK.badge[3])
    end
    ringGlow:SetTexture(TEX .. SK.ringPrefix .. "gold")

    levelText:ClearAllPoints(); levelText:SetPoint("CENTER", pf, "TOPLEFT", P(SK.level[1]), -P(SK.level[2]))
    SetFontSize(levelText, SK.level[3])

    nameText:SetShown(SK.name ~= nil)
    if SK.name then
        nameText:ClearAllPoints(); nameText:SetPoint("LEFT", pf, "TOPLEFT", P(SK.name[1]), -P(SK.name[2]))
        nameText:SetWidth(P(SK.name[3])); SetFontSize(nameText, SK.name[4])
    end
    familyText:SetShown(SK.family ~= nil)
    if SK.familyFont then SetFontSize(familyText, SK.familyFont) end
    if SK.infoFont then SetFontSize(infoText, SK.infoFont) end
    if SK.family then familyText:ClearAllPoints(); familyText:SetPoint("RIGHT", pf, "TOPLEFT", P(SK.family), -P(SK.name[2])) end
    PlaceCentered(stanceIcon, SK.stance[1], SK.stance[2], SK.stance[3])

    local b = SK.bars
    for i, bar in ipairs(bars) do
        local slot = b and b[i]
        bar.active = slot ~= nil
        bar:SetShown(bar.active)
        if slot then
            bar:ClearAllPoints()
            bar:SetPoint("TOPLEFT", pf, "TOPLEFT", P(b.x), -P(slot.y))
            bar:SetSize(P(b.w), P(slot.h))
            SetFontSize(bar.mid, b.font); SetFontSize(bar.right, b.font)
            bar.mid:ClearAllPoints()
            bar.mid:SetPoint("CENTER", bar, "CENTER", b.percent and -P(30) or 0, 0)

        end
    end
    if b then
        hpBar:SetStatusBarTexture(TEX .. SK.barPrefix .. "green")
        powerBar:SetStatusBarTexture(TEX .. SK.barPrefix .. "blue")
        xpBar:SetStatusBarTexture(TEX .. SK.barPrefix .. "yellow")
    end

    UpdateBarText()

    moodIcon:SetShown(SK.mood ~= nil)
    if SK.mood then PlaceCentered(moodIcon, SK.mood[1], SK.mood[2], SK.mood[3]) end
    infoText:SetShown(SK.info ~= nil)
    if SK.info then
        infoText:ClearAllPoints(); infoText:SetPoint("LEFT", pf, "TOPLEFT", P(SK.info[1]), -P(SK.info[2]))
        infoText:SetWidth(P(SK.info[3]))
    end
    for i, t in ipairs(foodSlots) do
        local slot = SK.food and SK.food[i]
        t:SetShown(slot ~= nil)
        if slot then PlaceCentered(t, slot[1], slot[2], SK.food.size) end
    end

    AnchorBubble()
    if hooks.skin and not InCombatLockdown() then pcall(hooks.skin) end
end
ApplySkin("full")

local MOOD = {
    [1] = { "mood_unhappy", "Unhappy", { 1, 0.35, 0.3 } },
    [2] = { "mood_content", "Content", { 1, 0.85, 0.3 } },
    [3] = { "mood_happy",   "Happy",   { 0.45, 1, 0.45 } },
}

---------------------------------------------------------------------------
-- The bubble (its tail sits on the portrait)
---------------------------------------------------------------------------
local BASE_SIZE = 34

holder = CreateFrame("Frame", "PawnderBubble", UIParent)
holder:SetSize(BASE_SIZE, BASE_SIZE)
holder:SetFrameStrata("HIGH")
AnchorBubble()
holder:Hide()

local bubble = CreateFrame("Frame", nil, holder)
bubble:SetSize(BASE_SIZE, BASE_SIZE)
bubble:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT")

local icon = bubble:CreateTexture(nil, "ARTWORK")
icon:SetAllPoints()

local caption = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
caption:SetPoint("LEFT", holder, "RIGHT", 4, 0)
caption:SetShadowOffset(0, 0)
caption:SetJustifyH("LEFT")
caption:SetWordWrap(true)
do
    local font, size = caption:GetFont()
    if font then caption:SetFont(font, size or 10, "") end
end
-- simple dark backing behind captions
local SetCaption
do
local captionBg = holder:CreateTexture(nil, "ARTWORK")
captionBg:SetColorTexture(0.03, 0.03, 0.05, 0.72)
captionBg:SetPoint("TOPLEFT", caption, "TOPLEFT", -5, 4)
captionBg:SetPoint("BOTTOMRIGHT", caption, "BOTTOMRIGHT", 5, -4)
captionBg:Hide()
local CAPTION_MAX = 170

function SetCaption(text)
    if not text or text == "" then caption:SetText(""); captionBg:Hide(); return end
    caption:SetWidth(CAPTION_MAX)
    caption:SetText(text)
    local w = caption:GetStringWidth() or CAPTION_MAX
    if w < CAPTION_MAX then caption:SetWidth(math.ceil(w) + 1) end
    captionBg:Show()
end
end

-- Hover a bubble for a tooltip. Clicks pass through to whatever's beneath.
local ShowBubbleTip
local bubbleHover = false
holder:EnableMouse(true)
if holder.SetMouseClickEnabled then pcall(holder.SetMouseClickEnabled, holder, false) end
holder:SetScript("OnEnter", function() bubbleHover = true; if ShowBubbleTip then pcall(ShowBubbleTip) end end)
holder:SetScript("OnLeave", function() bubbleHover = false; GameTooltip:Hide() end)
holder:SetScript("OnHide", function() if bubbleHover then bubbleHover = false; GameTooltip:Hide() end end)

-- Animation: pop in from the tail, gentle bob, fade out.
local current       -- { key, prio, t, life }
local queue = {}
local POP, FADE = 0.25, 0.6

local lastThought -- the newest thought with words, for the Pawnder window
local function ShowNext()
    local nxt = table.remove(queue, 1)
    if nxt then
        nxt.t = 0
        current = nxt
        icon:SetTexture(MEDIA .. nxt.icon)
        SetCaption(db.showText and nxt.text or nil)
        caption:SetTextColor(unpack(nxt.color or CHAT))
        -- the chat line goes out the moment its bubble appears, so they match
        if hooks.echo then pcall(hooks.echo, nxt.key, nxt.text, nxt.petName) end
        -- and the Pawnder window's scene shows the same thought
        if nxt.text and nxt.text ~= "" then
            local pet = nxt.petName
            if not pet then
                local n = UnitName("pet")
                pet = type(n) == "string" and not IsSecret(n) and n or "Your pet"
            end
            lastThought = { raw = nxt.text, icon = nxt.icon, t = time(), pet = pet }
            if hooks.thought then pcall(hooks.thought, lastThought) end
        end
        holder:SetScale(db.scale)
        holder:SetAlpha(0)
        holder:Show()
        if bubbleHover and ShowBubbleTip then pcall(ShowBubbleTip) end
    else
        current = nil
        holder:Hide()
    end
end

holder:SetScript("OnUpdate", function(self, elapsed)
    if not current then self:Hide() return end
    current.t = current.t + elapsed
    if bubbleHover then -- stay up while you read the tooltip
        current.t = math.min(current.t, math.max(POP, current.life - FADE - 0.05))
    end
    local t, life = current.t, current.life

    local s = 1
    if t < POP then
        local k = t / POP
        s = 0.3 + 0.85 * k - 0.15 * k * k
    end
    bubble:SetScale(math.max(0.01, s))
    bubble:ClearAllPoints()
    bubble:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", 0, math.sin(t * 3) * 2)

    local a = 1
    if t < POP then a = t / POP
    elseif t > life - FADE then a = math.max(0, (life - t) / FADE) end
    self:SetAlpha(a)

    if t >= life then ShowNext() end
end)


---------------------------------------------------------------------------
-- Thinking
---------------------------------------------------------------------------
local lastShown = {}

---------------------------------------------------------------------------
-- Personality: lines by family, then type, then generic (Pawnder_Lines.lua)
---------------------------------------------------------------------------
local Lines = {} -- PickChatter, FamilyLine, Fill
do
local function FamilyData()
    local L = NS and NS.LINES
    if not L then return nil end
    local fam = UnitCreatureFamily("pet")
    if type(fam) ~= "string" or IsSecret(fam) then return nil, nil, L end
    local f = L.families[(fam:lower():gsub("[%s%-']", ""))]
    return f, f and L.types[f.type], L
end

local PRONOUNS = {
    male = { He = "He", he = "he", him = "him", hes = "he's", his = "his", His = "His", himself = "himself" },
    female = { He = "She", he = "she", him = "her", hes = "she's", his = "her", His = "Her", himself = "herself" },
    none = { He = "It", he = "it", him = "it", hes = "it's", his = "its", His = "Its", himself = "itself" },
}
local PLAYER_PRONOUNS = {
    male = { they = "he", them = "him", their = "his", theyre = "he's" },
    female = { they = "she", them = "her", their = "her", theyre = "she's" },
    they = { they = "they", them = "them", their = "their", theyre = "they're" },
}
local function FillLine(text, actor)
    if type(text) ~= "string" then return text end
    local pet, me = UnitName("pet") or "buddy", actor or UnitName("player") or "boss"
    if IsSecret(pet) then pet = "buddy" end
    -- its personality's way of saying it, then fit it to its body (no howling crocolisks)
    if hooks.voice then
        local ok, voiced = pcall(hooks.voice, text)
        if ok and voiced then text = voiced end
    end
    -- fit the line to the pet's body (no howling crocolisks)
    local L = NS and NS.LINES
    if L and L.Adapt then
        local f = FamilyData()
        local key
        local raw = UnitCreatureFamily("pet")
        if type(raw) == "string" and not IsSecret(raw) then key = raw:lower():gsub("[%s%-']", "") end
        local ok, adapted = pcall(L.Adapt, text, key, f and f.type)
        if ok and adapted then text = adapted end
    end
    -- pronouns: the pet's own (he / she, or it), and yours from your character
    local P = PRONOUNS[(hooks.petGender and hooks.petGender()) or "none"] or PRONOUNS.none
    text = text:gsub("{He}", P.He):gsub("{he}", P.he):gsub("{him}", P.him):gsub("{hes}", P.hes)
        :gsub("%f[%a]itself%f[%A]", P.himself):gsub("%f[%a]its%f[%A]", P.his):gsub("%f[%a]Its%f[%A]", P.His)
    local sex = UnitSex and UnitSex("player")
    local Y = (sex == 2 and PLAYER_PRONOUNS.male) or (sex == 3 and PLAYER_PRONOUNS.female) or PLAYER_PRONOUNS.they
    text = text:gsub("{pthey}", Y.they):gsub("{pthem}", Y.them):gsub("{ptheir}", Y.their):gsub("{ptheyre}", Y.theyre)
    return (text:gsub("%%n", (pet:gsub("%%", "%%%%"))):gsub("%%p", (me:gsub("%%", "%%%%"))))
end

local recentLines = {}
local function PickFresh(pool)
    for _ = 1, 6 do
        local e = Pick(pool)
        local t = type(e) == "table" and e[2] or e
        local seen = false
        for _, r in ipairs(recentLines) do if r == t then seen = true end end
        if not seen then
            table.insert(recentLines, 1, t)
            recentLines[9] = nil
            return e
        end
    end
    return Pick(pool)
end

-- A chatter line { icon, text } for the pet's family and mood
local function PickChatter(h)
    local fam, typ, L = FamilyData()
    if not L then return nil end
    local mood = (h == 3 and "happy") or (h == 1 and "unhappy") or "content"
    local pool = {}
    local function add(t, weight)
        if t then for _, e in ipairs(t) do for _ = 1, weight do pool[#pool + 1] = e end end end
    end
    if fam then add(fam[mood], 3); if mood ~= "unhappy" then add(fam.any, 3) end end
    local bond = hooks.bond and hooks.bond()
    if bond and L.bond then add(L.bond[bond], 3) end
    local trait = hooks.personality and hooks.personality()
    if trait then add(trait.chatter, 3) end
    local moodLines = hooks.moodChatter and hooks.moodChatter()
    if moodLines then add(moodLines, 2) end
    if typ then add(typ[mood], 2); if mood ~= "unhappy" then add(typ.any, 1) end end
    add(L.generic[mood], 1)
    if mood ~= "unhappy" then add(L.generic.any, 1) end
    if #pool == 0 then return nil end
    return PickFresh(pool)
end

-- Family flavour for victory / eating / hungry thoughts
local FLAVOUR_KEYS = { victory = "victory", eating = "eating", hungry = "hungry", hungrier = "hungry" }
local function FamilyLine(key)
    local k = FLAVOUR_KEYS[key]
    if not k then return nil end
    local fam = FamilyData()
    if fam and fam[k] and #fam[k] > 0 and math.random() < 0.7 then return FillLine(PickFresh(fam[k])) end
end
    -- "*leans into the pets*" reads as an emote; "*happy wiggle*" doesn't
    local function VerbAction(text)
        local inner = type(text) == "string" and text:match("^%*(.-)%*$")
        if not inner or inner:find("%*") then return nil end
        local first = inner:match("^(%a+)")
        if not first or not first:find("[^s]s$") then return nil end
        if inner:find("[%.!?]$") then return inner end
        return inner .. "."
    end
    Lines.PickChatter, Lines.FamilyLine, Lines.Fill, Lines.VerbAction = PickChatter, FamilyLine, FillLine, VerbAction
    Lines.FamilyData, Lines.PickFresh = FamilyData, PickFresh
end

-- Diet: which of meat / fish / fruit / fungus / bread / cheese this pet eats.
local DIET_KEYS = { "meat", "fish", "fruit", "fungus", "bread", "cheese" }
local petDiets = {}

local function RefreshDiets()
    petDiets = {}
    for _, food in ipairs(PetFoodTypes()) do
        for _, k in ipairs(DIET_KEYS) do
            if food:find(k, 1, true) then petDiets[#petDiets + 1] = k end
        end
    end
end

local function DietIcon(variant)
    if #petDiets == 0 then RefreshDiets() end
    if #petDiets == 0 then return variant == "_sad" and "unhappy" or "hungry" end
    return "diet_" .. Pick(petDiets) .. (variant or "")
end

local function ResolveIcon(def)
    if def.diet then return DietIcon(def.diet) end
    if def.icons then return Pick(def.icons) end
    return def.icon or "paw"
end

-- key: a THOUGHTS key, or a table { icon=, lines=, color=, prio= } for chatter.
local function Think(key, opts)
    if not db or not db.enabled then return end
    opts = opts or {}
    local def = type(key) == "table" and key or THOUGHTS[key]
    if not def then return end
    local id = type(key) == "table" and ("chatter:" .. tostring(def.id)) or key

    local now = GetTime()
    if not opts.force and def.cd and lastShown[id] and now - lastShown[id] < def.cd then return end
    if not opts.force and not UnitExists("pet") and key ~= "dead" then return end
    lastShown[id] = now
    if hooks.thought then pcall(hooks.thought, id) end

    if (key == "hungry" or key == "hungrier") and not opts.text and hooks.favoriteFood
        and math.random() < (hooks.favAsk and hooks.favAsk() or 0.4) then
        local fav = hooks.favoriteFood()
        if fav then
            opts.text = Pick({ "I could really go for some %f...", "Dreaming of %f.", "Got any %f?", "%f. Now, please." })
                :gsub("%%f", (fav:gsub("%%", "%%%%")))
        end
    end
    local entry = {
        key = id, icon = opts.icon or ResolveIcon(def), prio = def.prio or 1, color = def.color or CHAT,
        text = opts.text or Lines.FamilyLine(key) or Lines.Fill(Pick(def.lines)), life = opts.life or db.duration,
        tip = opts.tip or def.tip,
    }

    if entry.icon == "howl" then -- the howling-wolf picture is for wolves and hyenas only
        local f = Lines.FamilyData and Lines.FamilyData()
        if f and f.type ~= "canine" then entry.icon = "m_anger" end
    end
    entry.petName = opts.petName

    -- a reaction that follows up a thought already up (eating -> "devours its
    -- favourite") becomes that bubble, instead of a second, separate one
    if opts.follows then
        local function Matches(e)
            if not e then return false end
            for _, k in ipairs(opts.follows) do if e.key == k then return true end end
        end
        local target = Matches(current) and current or (Matches(queue[1]) and queue[1])
        if target then
            target.key, target.text, target.icon, target.tip = entry.key, entry.text, entry.icon, entry.tip or target.tip
            target.prio = math.max(target.prio, entry.prio)
            if target == current then
                icon:SetTexture(MEDIA .. target.icon)
                SetCaption(db.showText and target.text or nil)
                current.t = math.min(current.t, POP)
                if hooks.echo then pcall(hooks.echo, target.key, target.text, target.petName) end
            end
            return
        end
    end

    if not current then
        queue = { entry }
        ShowNext()
    elseif entry.prio > current.prio then
        -- interrupt: show now, keep the interrupted one only if it was important
        if current.prio >= 3 and current.t < current.life * 0.5 then
            current.t = 0
            table.insert(queue, 1, current)
        end
        table.insert(queue, 1, entry)
        ShowNext()
    elseif entry.prio >= 2 or opts.force then
        if #queue < 3 then table.insert(queue, entry) end
    end
    -- low-priority chatter is dropped while something else is on screen
end

---------------------------------------------------------------------------
-- Pet state tracking
---------------------------------------------------------------------------
local state = {}

local function ParseLoyalty()
    return (PetLoyalty())
end

local function Snapshot()
    RefreshDiets()
    state = {
        name      = UnitName("pet"),
        happiness = PetHappiness(),
        level     = SafeNumber(UnitLevel("pet")),
        loyalty   = ParseLoyalty(),
        tp        = PetTrainingPoints(),
        dead      = UnitIsDeadOrGhost("pet"),
        lowWarned = false, critWarned = false,
        mode      = nil,
    }
    local cur, max = PetExperience()
    cur, max = SafeNumber(cur), SafeNumber(max)
    state.xpBucket = (cur and max and max > 0) and math.floor(cur / max * 4) or nil
end

local function CheckHappiness()
    local h = PetHappiness()
    if not h or not UnitExists("pet") then return end
    local old = state.happiness
    state.happiness = h
    if old == nil or old == h then return end
    if h < old then
        Think(h == 1 and "unhappy" or "hungry")
    else
        Think(h == 3 and "happy" or "content")
    end
end

local function CheckLoyalty()
    local l = ParseLoyalty()
    if l and state.loyalty and l > state.loyalty then
        Think("loyalty")
    end
    if l then state.loyalty = l end
    local tp = PetTrainingPoints()
    if tp then state.tp = tp end
end

local function CheckXP()
    local cur, max = PetExperience()
    cur, max = SafeNumber(cur), SafeNumber(max)
    if not (cur and max and max > 0) then return end
    local b = math.floor(cur / max * 4)
    if state.xpBucket and b > state.xpBucket and b > 0 then
        Think("progress")
    end
    state.xpBucket = b
end

local function CheckLevel()
    local lvl = SafeNumber(UnitLevel("pet"))
    if lvl and state.level and lvl > state.level then
        Think("levelup")
        state.xpBucket = 0
    end
    if lvl then state.level = lvl end
end

local function CheckHealth()
    if not UnitExists("pet") then return end
    local dead = UnitIsDeadOrGhost("pet")
    if dead and not state.dead then
        state.dead = true
        Think("dead")
        return
    elseif not dead and state.dead then
        state.dead = false
        state.lowWarned, state.critWarned = false, false
        Think("revived")
        return
    end
    if dead then return end

    local hp, max = SafeNumber(UnitHealth("pet")), SafeNumber(UnitHealthMax("pet"))
    if not (hp and max and max > 0) then return end -- hidden in combat: stay quiet
    local pct = hp / max
    if pct <= 0.20 then
        if not state.critWarned then state.critWarned = true; Think("critical") end
    elseif pct <= 0.45 then
        if not state.lowWarned then state.lowWarned = true; Think("heal") end
    elseif pct >= 0.70 then
        state.lowWarned, state.critWarned = false, false
    end
end

local MODE_THOUGHT = {
    PET_MODE_PASSIVE = "passive", PET_MODE_DEFENSIVE = "defensive",
    PET_MODE_AGGRESSIVE = "aggressive", PET_MODE_ASSIST = "aggressive",
    PET_ACTION_FOLLOW = "follow", PET_ACTION_WAIT = "stay",
}

-- Stance buttons have different internal names across game versions
-- (e.g. PET_MODE_DEFENSIVEASSIST), so recognise them by keyword.
local function NormalizeMode(name)
    if type(name) ~= "string" or not name:find("^PET_MODE") then return nil end
    if name:find("PASSIVE") then return "PET_MODE_PASSIVE" end
    if name:find("DEFENSIVE") then return "PET_MODE_DEFENSIVE" end
    if name:find("AGGRESSIVE") then return "PET_MODE_AGGRESSIVE" end
    if name:find("ASSIST") then return "PET_MODE_ASSIST" end
end

local function CheckPetBar()
    if not GetPetActionInfo then return end
    local mode, cmd
    for i = 1, (NUM_PET_ACTION_SLOTS or 10) do
        local name, _, isToken, isActive = Call(GetPetActionInfo, i)
        if isToken and isActive and type(name) == "string" then
            local m = NormalizeMode(name)
            if m then mode = m
            elseif MODE_THOUGHT[name] then cmd = name end
        end
    end
    if mode and state.mode and mode ~= state.mode then Think(MODE_THOUGHT[mode]) end
    if cmd and state.cmd and cmd ~= state.cmd then Think(MODE_THOUGHT[cmd]) end
    state.mode = mode or state.mode
    state.cmd = cmd or state.cmd
end

---------------------------------------------------------------------------
-- Filling in the pet frame
---------------------------------------------------------------------------
local function SetBar(bar, value, max)
    -- StatusBars accept values the client hides in combat; only plain
    -- numbers are used for our own maths.
    pcall(bar.SetMinMaxValues, bar, 0, max or 1)
    pcall(bar.SetValue, bar, value or 0)
end

local function BarText(bar, value, max)
    local v, m = SafeNumber(value), SafeNumber(max)
    if v and m and m > 0 then
        bar.mid:SetFormattedText("%d / %d", v, m)
        bar.right:SetFormattedText("%d%%", math.floor(v / m * 100 + 0.5))
        return v / m
    end
    if not pcall(bar.mid.SetFormattedText, bar.mid, "%s / %s", value, max) then bar.mid:SetText("") end
    bar.right:SetText("")
end

local function UpdateHealth()
    if not UnitExists("pet") then return end
    if UnitIsDeadOrGhost("pet") then
        SetBar(hpBar, 0, 1)
        hpBar.mid:SetText("Dead"); hpBar.right:SetText("")
        return
    end
    local hp, max = UnitHealth("pet"), UnitHealthMax("pet")
    SetBar(hpBar, hp, max)
    local pct = BarText(hpBar, hp, max)
    if pct then
        if SK.barPrefix then hpBar:SetStatusBarTexture(TEX .. SK.barPrefix .. (pct < 0.3 and "red" or "green")) end
    end
end

local function UpdatePower()
    if not UnitExists("pet") then return end
    local p, max = UnitPower("pet"), UnitPowerMax("pet")
    SetBar(powerBar, p, max)
    BarText(powerBar, p, max)
end

-- XP bar, or "Eating..." while Feed Pet is working
local eatingUntil, EAT_TIME = 0, 20
local eatTicker

local function UpdateXP()
    local now = GetTime()
    if now < eatingUntil then
        SetBar(xpBar, eatingUntil - now, EAT_TIME)
        xpBar.mid:SetText("Eating...")
        xpBar.right:SetText("")
        xpBar:SetShown(xpBar.active)
        return
    end
    local cur, max = PetExperience()
    cur, max = SafeNumber(cur), SafeNumber(max)
    if cur and max and max > 0 then
        SetBar(xpBar, cur, max)
        xpBar.mid:SetText("XP")
        xpBar.right:SetFormattedText("%d%%", math.floor(cur / max * 100))
        xpBar:SetShown(xpBar.active)
    else
        xpBar:Hide() -- max level
    end
end

local function StartEating()
    eatingUntil = GetTime() + EAT_TIME
    if eatTicker then eatTicker:Cancel() end
    eatTicker = C_Timer.NewTicker(0.1, function(t)
        pcall(UpdateXP)
        if GetTime() >= eatingUntil then t:Cancel(); eatTicker = nil end
    end)
end

-- Stance / command icon in the top corner
local STANCE_ICON = {
    PET_MODE_PASSIVE = "st_passive", PET_MODE_DEFENSIVE = "st_defensive",
    PET_MODE_AGGRESSIVE = "st_aggressive", PET_MODE_ASSIST = "st_assist",
}
local function UpdateStance()
    local file = STANCE_ICON[state.mode] or "st_defensive"
    if state.cmd == "PET_ACTION_WAIT" then file = "st_stay" end
    stanceIcon:SetTexture(TEX .. SK.stancePrefix .. file:gsub("^st_", ""))
end

-- Mood slot: happiness by default; combat and recent events take over.
local petAttacking = false
local moodFlash, moodFlashUntil = nil, 0

local function UpdateMood()
    if not UnitExists("pet") then return end
    local file
    if UnitIsDeadOrGhost("pet") then file = "mood_sad"
    elseif GetTime() < moodFlashUntil then file = moodFlash
    elseif petAttacking then file = "mood_fight"
    elseif InCombat() then file = "mood_alert"
    else
        local h = PetHappiness()
        file = MOOD[h] and MOOD[h][1]
    end
    if file and SK.moodMap then
        file = SK.moodMap[file] or file
        if file == "@food" then file = SK.foodPrefix .. (petDiets[1] or "meat") end
    end
    if file and SK.mood then moodIcon:SetTexture(TEX .. file); moodIcon:Show() else moodIcon:Hide() end
end

local function FlashMood(file, seconds)
    moodFlash, moodFlashUntil = file, GetTime() + seconds
    UpdateMood()
    C_Timer.After(seconds + 0.05, function() pcall(UpdateMood) end)
end

-- thought -> mood icon and how long it stays
local MOOD_FOR_THOUGHT = {
    levelup = { "mood_levelup", 8 },   loyalty = { "mood_loved", 8 },
    mended = { "mood_healed", 6 },     eating = { "mood_loved", 20 },
    hungrier = { "mood_hungry", 10 },  hungry = { "mood_heartdown", 8 },
    unhappy = { "mood_heartbroken", 10 }, feign = { "mood_confused", 6 },
    rage = { "mood_angry", 8 },        howl = { "mood_angry", 4 },
    dizzy = { "mood_dizzy", 6 },       sleepy = { "mood_sleep", 30 },
    happy = { "mood_happy", 6 },       revived = { "mood_happy", 6 },
}
hooks.thought = function(key)
    local m = MOOD_FOR_THOUGHT[key]
    if m then FlashMood(m[1], m[2]) end
end

-- Ring colour = what the pet is doing right now
local function UpdateRing()
    local file = "ring_gold"
    if UnitExists("pet") and not UnitIsDeadOrGhost("pet") then
        local h = PetHappiness()
        if petAttacking then file = "ring_red"           -- attacking
        elseif InCombat() then file = "ring_silver"      -- defending
        elseif h and h < 3 then file = "ring_green"      -- hungry
        end
    end
    ring:SetTexture(TEX .. SK.ringPrefix .. file:gsub("^ring_", ""))
    UpdateMood()
end

-- Gold glow around the ring on level up
local glowT
local function GlowRing(seconds)
    glowT = 0
    pf:SetScript("OnUpdate", function(_, e)
        glowT = glowT + e
        if glowT >= seconds then ringGlow:SetAlpha(0); pf:SetScript("OnUpdate", nil) return end
        ringGlow:SetAlpha(0.35 + 0.35 * math.sin(glowT * 6))
    end)
end

-- Level-up sparkles: gold stars twinkling all over the frame
local sparkFrame = CreateFrame("Frame", nil, pf)
sparkFrame:SetAllPoints()
sparkFrame:SetFrameLevel((pf:GetFrameLevel() or 1) + 20)
local sparks = {}
for i = 1, 10 do
    local t = sparkFrame:CreateTexture(nil, "OVERLAY")
    t:SetTexture(TEX .. "sparkle")
    t:SetBlendMode("ADD")
    t:SetAlpha(0)
    sparks[i] = { tex = t }
end
local sparkEnd = 0

local function SeedSpark(sp, now)
    local w, h = pf:GetWidth() or 100, pf:GetHeight() or 50
    sp.x, sp.y = math.random() * w, -math.random() * h
    sp.size = 10 + math.random() * 12
    sp.start = now + math.random() * 0.5
    sp.life = 0.6 + math.random() * 0.5
end

sparkFrame:SetScript("OnUpdate", function(self)
    local now = GetTime()
    local busy = false
    for _, sp in ipairs(sparks) do
        local p = sp.start and (now - sp.start) / sp.life or 1 -- (not seeded yet: counts as done)
        if p >= 1 then
            if now < sparkEnd then SeedSpark(sp, now); busy = true else sp.tex:SetAlpha(0) end
        elseif p >= 0 then
            busy = true
            local k = math.sin(math.pi * p)
            local size = sp.size * (0.4 + 0.8 * k)
            sp.tex:ClearAllPoints()
            sp.tex:SetPoint("CENTER", self, "TOPLEFT", sp.x, sp.y)
            sp.tex:SetSize(size, size)
            if sp.tex.SetRotation then sp.tex:SetRotation(p * math.pi / 2) end
            sp.tex:SetAlpha(k)
        else
            busy = true
        end
    end
    if not busy then self:Hide() end
end)
sparkFrame:Hide()

local lastCelebrate = 0
local function Celebrate()
    local now = GetTime()
    if now - lastCelebrate < 1 or not UsingPawnder() then return end
    lastCelebrate = now
    GlowRing(3.5)
    sparkEnd = now + 3
    for _, sp in ipairs(sparks) do SeedSpark(sp, now) end
    sparkFrame:Show()
end

do -- the level-up thought (also /pawnder think levelup) sets off the sparkle
    local prev = hooks.thought
    hooks.thought = function(key)
        if prev then prev(key) end
        if key == "levelup" then Celebrate() end
    end
end

-- Food slots: two at a time, cycling if the pet eats more
local foodPage = 0
local function UpdateFood()
    if #petDiets == 0 then RefreshDiets() end
    local n = #petDiets
    local per = SK.food and #SK.food or 0
    if per == 0 then for _, t in ipairs(foodSlots) do t:Hide() end return end
    local pages = math.max(1, math.ceil(n / per))
    foodPage = foodPage % pages
    for i, t in ipairs(foodSlots) do
        local d = i <= per and petDiets[foodPage * per + i]
        if d and SK.food then t:SetTexture(TEX .. SK.foodPrefix .. d); t:Show() else t:Hide() end
    end
end

local function UpdateInfo()
    if not UnitExists("pet") then return end
    SetPortraitTexture(portrait, "pet")
    nameText:SetText(UnitName("pet") or "")
    local lvl = SafeNumber(UnitLevel("pet"))
    levelText:SetText(lvl and tostring(lvl) or "")
    familyText:SetText(UnitCreatureFamily("pet") or "")

    local parts = {}
    local loyal = ParseLoyalty()
    if loyal then parts[#parts + 1] = "Loyalty " .. loyal end
    local tp = PetTrainingPoints()
    if tp then parts[#parts + 1] = "TP " .. tp end
    infoText:SetText(table.concat(parts, "  |cff806040\194\183|r  "))

    UpdateFood()
    UpdateStance()
    UpdateRing()
end

local function UpdateAll()
    for _, fn in ipairs({ UpdateInfo, UpdateHealth, UpdatePower, UpdateXP }) do
        local ok, err = pcall(fn)
        if not ok and db and db.debug then Print("frame update: " .. tostring(err)) end
    end
end

local DIET_NAMES = { meat = "Meat", fish = "Fish", fruit = "Fruit", fungus = "Fungus", bread = "Bread", cheese = "Cheese" }

---------------------------------------------------------------------------
-- Bubble tooltips: what each thought means and what to do about it
---------------------------------------------------------------------------
local BUBBLE_TIPS = {
    hungry    = { "Getting hungry", "Happiness dropped to content. Feed your pet to keep it happy.", true },
    hungrier  = { "Hungry", "Still waiting for food. Content pets hit softer than happy ones.", true },
    unhappy   = { "Unhappy", "Unhappy pets deal less damage, lose loyalty and can run away. Feed it now!", true },
    eating    = { "Eating", "Feed Pet is working: happiness goes up while it eats." },
    happy     = { "Happy", "Full damage, and loyalty keeps growing." },
    content   = { "Content", "Doing okay, but a snack would make it happy.", true },
    heal      = { "Hurt", "Your pet's health is low. Mend Pet will help." },
    critical  = { "Nearly dead", "Heal it now or call it off the fight!" },
    mended    = { "Healed", "Mend Pet is patching your pet up." },
    dead      = { "Dead", "Use Revive Pet. Dying costs happiness, so feed it afterwards." },
    revived   = { "Back on its paws", "Dying cost some happiness. A meal will help.", true },
    levelup   = { "Level up!", "Your pet gained a level." },
    loyalty   = { "More loyal", "Loyalty went up. Higher loyalty means more training points for Beast Training." },
    progress  = { "Getting stronger", "Another quarter of the way to the next level." },
    alert     = { "Danger!", "You've entered combat." },
    attack    = { "Attacking", "Your pet is going after its target." },
    claws     = { "Fighting", "Your pet landed a hit." },
    howl      = { "Roar", "A growl, howl or Intimidation." },
    rage      = { "Enraged", "Bestial Wrath: your pet is in a frenzy." },
    dash      = { "Zoom", "Your pet used Dash or Dive." },
    shell     = { "Shell Shield", "Your pet pulled into its shell to take less damage." },
    dizzy     = { "Worried", "You've lost control of your character." },
    victory   = { "Good hunt", "The fight is over." },
    passive   = { "Passive", "Your pet won't attack, even if attacked." },
    defensive = { "Defensive", "Your pet attacks whatever attacks you or it." },
    aggressive= { "Aggressive", "Your pet attacks anything hostile nearby." },
    follow    = { "Following", "Your pet is following you." },
    stay      = { "Staying", "Your pet waits where you told it to." },
    mark      = { "Marked", "Hunter's Mark: your pet knows what to chase." },
    feign     = { "Confused", "You feigned death and your pet can't tell what happened." },
    eyes      = { "Eyes of the Beast", "You're seeing through your pet's eyes." },
    tracking  = { "Tracking", "You started tracking, so your pet is sniffing around too." },
    summoned  = { "Here!", "Your pet is ready to go." },
    sleepy    = { "Bored", "You haven't moved in a while." },
    chatter   = { "Just thinking", "Idle chatter. Make it rarer or turn it off in Options > AddOns > Pawnder." },
    guard     = { "Careful in here", "Your pet is on Aggressive or Assist in a dungeon or raid and may pull extra packs. Switch it to Defensive or Passive." },
    gesture   = { "Reacting to you", "Your pet noticed your emote. Try /pet, /hug, /dance or /praise with your pet targeted." },
}

function ShowBubbleTip()
    if not current then return end
    GameTooltip:SetOwner(holder, "ANCHOR_RIGHT")
    local key = current.tip or current.key
    if type(key) == "string" and key:find("^test:") then
        GameTooltip:SetText("Preview: " .. key:sub(6))
        GameTooltip:Show()
        return
    end
    local t = BUBBLE_TIPS[key] or (type(key) == "string" and key:find("^chatter") and BUBBLE_TIPS.chatter)
    local c = current.color or CHAT
    GameTooltip:SetText((UnitName("pet") or "Your pet") .. ": " .. (t and t[1] or "Thinking"), c[1], c[2], c[3])
    if current.text and current.text ~= "" then
        GameTooltip:AddLine("\"" .. current.text .. "\"", 0.8, 0.8, 0.8, true)
    end
    if t then GameTooltip:AddLine(t[2], 1, 1, 1, true) end
    if t and t[3] and #petDiets > 0 then
        local names = {}
        for _, d in ipairs(petDiets) do names[#names + 1] = DIET_NAMES[d] or d end
        GameTooltip:AddDoubleLine("Eats", table.concat(names, ", "), 1, 0.82, 0, 1, 1, 1)
    end
    GameTooltip:Show()
end

-- Full pet tooltip (hovering the portrait or anywhere without its own tip)
local STANCE_LABEL = { PET_MODE_PASSIVE = "Passive", PET_MODE_DEFENSIVE = "Defensive",
                       PET_MODE_AGGRESSIVE = "Aggressive", PET_MODE_ASSIST = "Assist" }

-- Pawnder's pet info lines; also added to Blizzard's pet frame tooltip
local function AddPetInfoLines(withStance)
    local h, dmg = PetHappiness()
    if MOOD[h] and db.tip.happiness then
        local c = MOOD[h][3]
        GameTooltip:AddLine(" ")
        GameTooltip:AddDoubleLine("Happiness", MOOD[h][2] .. (SafeNumber(dmg) and (" (" .. dmg .. "% damage)") or ""), 1, 1, 1, c[1], c[2], c[3])
    end
    local loyalLevel, loyaltyText = PetLoyalty()
    if db.tip.loyalty and (loyaltyText or loyalLevel) then
        GameTooltip:AddDoubleLine("Loyalty", loyaltyText or ("Level " .. loyalLevel), 1, 1, 1, 1, 1, 1)
        local bond = hooks.bondLabel and hooks.bondLabel()
        if bond then GameTooltip:AddDoubleLine("Bond", bond, 1, 1, 1, 1, 0.82, 0.5) end
        local pers = hooks.personalityName and hooks.personalityName()
        if pers then GameTooltip:AddDoubleLine("Personality", pers, 1, 1, 1, 1, 0.82, 0.5) end
    end
    local tp = PetTrainingPoints()
    if tp and db.tip.tp then GameTooltip:AddDoubleLine("Training points", tp, 1, 1, 1, 1, 1, 1) end
    local cur, max = PetExperience()
    cur, max = SafeNumber(cur), SafeNumber(max)
    if db.tip.xp and cur and max and max > 0 then
        GameTooltip:AddDoubleLine("Experience", ("%d / %d (%d%%)"):format(cur, max, math.floor(cur / max * 100)), 1, 1, 1, 0.7, 0.5, 1)
    end
    if db.tip.diet and #petDiets > 0 then
        local names = {}
        for _, d in ipairs(petDiets) do names[#names + 1] = DIET_NAMES[d] or d end
        GameTooltip:AddDoubleLine("Eats", table.concat(names, ", "), 1, 1, 1, 1, 1, 1)
        local fav = hooks.favoriteFood and hooks.favoriteFood()
        if fav then GameTooltip:AddDoubleLine("Favourite food", fav, 1, 1, 1, 1, 0.82, 0.5) end
    end
    if withStance and STANCE_LABEL[state.mode] then
        GameTooltip:AddDoubleLine("Stance", STANCE_LABEL[state.mode] .. (state.cmd == "PET_ACTION_WAIT" and " (staying)" or ""), 1, 1, 1, 1, 1, 1)
    end
end

local function PetTooltip()
    if not pcall(GameTooltip.SetUnit, GameTooltip, "pet") then GameTooltip:SetText(UnitName("pet") or "Pet") end
    AddPetInfoLines(false)
end

-- Blizzard theme: Pawnder's info goes into the game's own pet frame tooltip
local blizzTipHooked = false
local function HookBlizzardTooltip()
    if blizzTipHooked or not PetFrame then return end
    blizzTipHooked = true
    PetFrame:HookScript("OnEnter", function()
        if not db or db.theme ~= "blizzard" or not UnitExists("pet") then return end
        if not GameTooltip:IsShown() then
            GameTooltip:SetOwner(PetFrame, "ANCHOR_RIGHT")
            if not pcall(GameTooltip.SetUnit, GameTooltip, "pet") then GameTooltip:SetText(UnitName("pet") or "Pet") end
        end
        pcall(AddPetInfoLines, true)
        GameTooltip:Show()
    end)
end

-- Tooltips for each piece of the frame
local STANCE_NAMES = {
    PET_MODE_PASSIVE = { "Passive", "Won't attack, even if attacked." },
    PET_MODE_DEFENSIVE = { "Defensive", "Attacks whatever attacks you or it." },
    PET_MODE_AGGRESSIVE = { "Aggressive", "Attacks anything hostile nearby." },
    PET_MODE_ASSIST = { "Assist", "Attacks your target." },
}
local GREY = { 0.75, 0.75, 0.75 }

local function TipLine(text, c) c = c or GREY; GameTooltip:AddLine(text, c[1], c[2], c[3], true) end

local function BarTip(title, value, max, r, g, b)
    GameTooltip:SetText(title, r, g, b)
    local v, m = SafeNumber(value), SafeNumber(max)
    if v and m and m > 0 then
        GameTooltip:AddLine(("%d / %d (%d%%)"):format(v, m, math.floor(v / m * 100 + 0.5)), 1, 1, 1)
    else
        pcall(GameTooltip.AddLine, GameTooltip, ("%s / %s"):format(tostring(value), tostring(max)), 1, 1, 1)
    end
end

local PART_TIPS = {
    mood = function()
        local h, dmg = PetHappiness()
        local m = MOOD[h]
        GameTooltip:SetText("Mood")
        if m then
            GameTooltip:AddDoubleLine("Happiness", m[2], 1, 1, 1, m[3][1], m[3][2], m[3][3])
            if SafeNumber(dmg) then GameTooltip:AddDoubleLine("Damage", dmg .. "%", 1, 1, 1, 1, 1, 1) end
        end
        if UnitIsDeadOrGhost("pet") then TipLine("Your pet is dead. Revive it!")
        elseif petAttacking then TipLine("Fighting.")
        elseif InCombat() then TipLine("On guard: you're in combat.")
        elseif GetTime() < eatingUntil then TipLine("Eating.")
        end
        if h == 1 then TipLine("Unhappy pets deal less damage, lose loyalty and may run away. Feed it!", { 1, 0.5, 0.4 })
        elseif h == 2 then TipLine("Feed your pet to make it happy and hit harder.")
        elseif h == 3 then TipLine("Happy pets deal full damage and grow more loyal.") end
    end,
    info = function()
        local lvl, text = PetLoyalty()
        GameTooltip:SetText("Loyalty & training")
        if lvl or text then GameTooltip:AddDoubleLine("Loyalty", text or ("Level " .. lvl), 1, 1, 1, 1, 0.85, 0.3) end
        local tp = PetTrainingPoints()
        if tp then GameTooltip:AddDoubleLine("Training points", tp, 1, 1, 1, 1, 0.85, 0.3) end
        TipLine("Loyalty grows while your pet is happy and fights at your side. Higher loyalty gives more training points to spend in Beast Training.")
    end,
    food = function()
        GameTooltip:SetText("Diet")
        if #petDiets > 0 then
            local names = {}
            for _, d in ipairs(petDiets) do names[#names + 1] = DIET_NAMES[d] or d end
            GameTooltip:AddLine(table.concat(names, ", "), 1, 1, 1, true)
        end
        TipLine("Cast Feed Pet out of combat, then click one of these foods in your bags. Food close to your pet's level works best.")
    end,
    stance = function()
        local s = STANCE_NAMES[state.mode]
        GameTooltip:SetText("Stance: " .. (s and s[1] or "Unknown"))
        if s then TipLine(s[2]) end
        if state.cmd == "PET_ACTION_WAIT" then TipLine("Told to stay put.", { 1, 0.85, 0.3 }) end
    end,
    hp = function() if UnitIsDeadOrGhost("pet") then GameTooltip:SetText("Health: dead", 1, 0.3, 0.3) else BarTip("Health", UnitHealth("pet"), UnitHealthMax("pet"), 0.3, 1, 0.3) end end,
    power = function()
        local _, token = UnitPowerType("pet")
        BarTip((token and _G[token]) or "Focus", UnitPower("pet"), UnitPowerMax("pet"), 0.4, 0.6, 1)
    end,
    xp = function()
        if GetTime() < eatingUntil then
            GameTooltip:SetText("Eating", 1, 0.85, 0.3)
            TipLine(("%d seconds left."):format(math.ceil(eatingUntil - GetTime())))
            return
        end
        local cur, max = PetExperience()
        BarTip("Experience", cur, max, 0.7, 0.5, 1)
        TipLine("Pets earn experience when you kill things together.")
    end,
    level = function()
        local lvl = SafeNumber(UnitLevel("pet"))
        GameTooltip:SetText(("Level %s %s"):format(lvl or "?", UnitCreatureFamily("pet") or ""))
        TipLine("Pets can't be a higher level than you.")
    end,
}

local PARTS -- region -> tip, checked in this order
local function HoveredPart()
    PARTS = PARTS or {
        { moodIcon, "mood" }, { foodSlots[1], "food" }, { foodSlots[2], "food" }, { stanceIcon, "stance" },
        { badgeTex, "stance" }, { infoText, "info" }, { hpBar, "hp" }, { powerBar, "power" }, { xpBar, "xp" },
        { levelText, "level" },
    }
    for _, p in ipairs(PARTS) do
        local r = p[1]
        if r:IsVisible() and r:IsMouseOver() then return p[2] end
    end
    return "pet"
end

local function ShowTip(part)
    GameTooltip:SetOwner(pf, "ANCHOR_RIGHT")
    if not UnitExists("pet") then GameTooltip:SetText("Pawnder"); GameTooltip:Show(); return end
    local ok = pcall(part == "pet" and PetTooltip or PART_TIPS[part])
    if not ok then pcall(PetTooltip) end
    GameTooltip:Show()
end

-- while hovered, follow the cursor from piece to piece
local tipPoll = CreateFrame("Frame")
tipPoll:Hide()
local tipPart, tipT = nil, 0
tipPoll:SetScript("OnUpdate", function(_, e)
    tipT = tipT + e
    if tipT < 0.05 then return end
    tipT = 0
    local part = HoveredPart()
    if part ~= tipPart then tipPart = part; ShowTip(part) end
end)

pf:SetScript("OnEnter", function()
    hovering = true; UpdateBarText()
    tipPart = HoveredPart(); ShowTip(tipPart)
    tipPoll:Show()
end)
pf:SetScript("OnLeave", function()
    hovering = false; UpdateBarText()
    tipPoll:Hide(); tipPart = nil
    GameTooltip:Hide()
end)


-- Position: stored as an offset from your player frame (or the screen's
-- top-left when there isn't one), in screen units. The frame then follows
-- the player frame through window resizes, UI scale and Edit Mode moves.
local function AnchorFrame()
    local a = PlayerFrame
    if a and a.GetLeft and a:GetLeft() and a:IsVisible() then return a end
end

local function ScreenTopLeft()
    local l, t = pf:GetLeft(), pf:GetTop()
    if not (l and t) then return nil end
    local s = pf:GetEffectiveScale()
    return l * s, t * s
end

-- put the frame's top-left at screen point (sx, sy), anchored to the player frame
local function PlaceAtScreen(sx, sy)
    local s = pf:GetEffectiveScale()
    pf:ClearAllPoints()
    local a = AnchorFrame()
    if a then
        local as = a:GetEffectiveScale()
        pf:SetPoint("TOPLEFT", a, "TOPLEFT", (sx - a:GetLeft() * as) / s, (sy - a:GetTop() * as) / s)
    else
        local us = UIParent:GetEffectiveScale()
        pf:SetPoint("TOPLEFT", UIParent, "TOPLEFT", sx / s, (sy - UIParent:GetTop() * us) / s)
    end
end

-- remember where the frame is now (relative to the player frame)
local function SaveCorner()
    local sx, sy = ScreenTopLeft()
    if not sx then return end
    local ui = UIParent:GetEffectiveScale()
    local a = AnchorFrame()
    if a then
        local as = a:GetEffectiveScale()
        db.framePoint = { "PLAYER", (sx - a:GetLeft() * as) / ui, (sy - a:GetTop() * as) / ui }
    else
        db.framePoint = { "SCREEN", sx / ui, (sy - UIParent:GetTop() * UIParent:GetEffectiveScale()) / ui }
    end
    PlaceAtScreen(sx, sy)
end

local function PlaceFrame()
    if InCombatLockdown() then return end
    ApplyScale(false)
    if PlayerFrame and PlayerFrame.GetFrameStrata then pf:SetFrameStrata(PlayerFrame:GetFrameStrata()) end
    local p = db.framePoint
    local ui, s = UIParent:GetEffectiveScale(), pf:GetEffectiveScale()
    pf:ClearAllPoints()
    if p and p[1] == "PLAYER" and AnchorFrame() then
        pf:SetPoint("TOPLEFT", PlayerFrame, "TOPLEFT", p[2] * ui / s, p[3] * ui / s)
    elseif p and (p[1] == "PLAYER" or p[1] == "SCREEN") then
        pf:SetPoint("TOPLEFT", UIParent, "TOPLEFT", p[2] * ui / s, p[3] * ui / s)
    elseif p then
        -- older saves: screen corner position; convert to the new kind
        pf:SetPoint(p[1], UIParent, p[2], p[3], p[4])
        SaveCorner()
    elseif PetFrame and PetFrame.GetLeft and PetFrame:GetLeft() then
        -- first run: take over where Blizzard's pet frame was
        local ps = PetFrame:GetEffectiveScale()
        PlaceAtScreen(PetFrame:GetLeft() * ps, PetFrame:GetTop() * ps)
        SaveCorner()
    else
        pf:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 40, -130)
        SaveCorner()
    end
end

---------------------------------------------------------------------------
-- Blizzard's pet frame: hidden while Pawnder's frame is used, put back
-- (live) when you choose Blizzard's. Edit Mode and pet updates try to show
-- it again, so it's kept invisible whenever it tries (fully hidden out of
-- combat, see-through in combat).
---------------------------------------------------------------------------
local hiddenParent = CreateFrame("Frame")
hiddenParent:Hide()
local blizzParent -- where Blizzard normally keeps it
local blizzHooked = false

local function HideBlizzardPetFrame()
    if not db or not PetFrame or not UsingPawnder() then return end
    if not blizzHooked then
        blizzHooked = true
        PetFrame:HookScript("OnShow", function(self)
            if not UsingPawnder() then return end
            self:SetAlpha(0)
            if not InCombatLockdown() then self:Hide() end
        end)
        -- Edit Mode frame size for the pet frame: follow it
        hooksecurefunc(PetFrame, "SetScale", function()
            C_Timer.After(0, function() if db and db.matchBlizzard then pcall(ApplyScale, true) end end)
        end)
    end
    PetFrame:SetAlpha(0)
    if InCombatLockdown() then return end
    local parent = PetFrame:GetParent()
    if parent ~= hiddenParent then blizzParent = parent end
    pcall(PetFrame.SetParent, PetFrame, hiddenParent)
end

local function ShowBlizzardPetFrame()
    if not PetFrame or InCombatLockdown() then return end
    if blizzParent and PetFrame:GetParent() == hiddenParent then pcall(PetFrame.SetParent, PetFrame, blizzParent) end
    PetFrame:SetAlpha(1)
    if UnitExists("pet") then pcall(PetFrame.Show, PetFrame) end
    if PetFrame_Update then pcall(PetFrame_Update, PetFrame) end
end

-- Blizzard pet frame's on-screen size, including its Edit Mode frame size
local function BlizzardBox()
    if not PetFrame then return nil end
    local parent = blizzParent or PetFrame:GetParent() or UIParent
    if parent == hiddenParent then parent = UIParent end
    local s = (PetFrame:GetScale() or 1) * (parent:GetEffectiveScale() / UIParent:GetEffectiveScale())
    local w, h = PetFrame:GetWidth(), PetFrame:GetHeight()
    if not (w and h) or w < 10 or h < 10 then return nil end
    return w * s, h * s
end

local scaling = false
function ApplyScale(keepCorner)
    if scaling or not db or InCombatLockdown() then return end
    scaling = true
    local k = db.frameScale or 1
    if db.matchBlizzard then
        local bw, bh = BlizzardBox()
        local ow, oh = pf:GetWidth(), pf:GetHeight()
        if bw and ow and oh and ow > 0 and oh > 0 then
            local f = (SK.matchBy == "width") and (bw / ow) or (bh / oh)
            k = k * math.max(0.4, math.min(3, f))
        end
    end
    -- keep text readable when the frame is drawn small
    local boost = k < 1 and math.min(1.35, 1 / k) or 1
    if math.abs(boost - FONT_BOOST) > 0.01 then
        FONT_BOOST = boost
        ApplySkin(db.style)
    end
    local sx, sy = ScreenTopLeft()
    pf:SetScale(k)
    if keepCorner and sx then
        PlaceAtScreen(sx, sy)
        SaveCorner()
    end
    scaling = false
end

---------------------------------------------------------------------------
-- Layout editing: opens with WoW's Edit Mode (or /pawnder unlock).
-- Drag the frame, pick a style, resize, and choose tooltip lines.
---------------------------------------------------------------------------
local editing = false
local pendingWatch = false

-- Anchor by the top-left corner in screen terms, so size and style changes
-- grow and shrink the frame from that corner instead of moving it.

local function SetFrameScale(v)
    db.frameScale = v
    ApplyScale(true)
end

local EnterEdit, ExitEdit
do -- editor widgets live in this block
local overlay = CreateFrame("Frame", nil, pf, "BackdropTemplate")
overlay:SetAllPoints()
overlay:SetFrameLevel((pf:GetFrameLevel() or 1) + 30)
overlay:EnableMouse(true)
overlay:RegisterForDrag("LeftButton")
overlay:Hide()
if overlay.SetBackdrop then
    overlay:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 })
    overlay:SetBackdropColor(0.25, 0.55, 1, 0.18)
    overlay:SetBackdropBorderColor(0.35, 0.65, 1, 0.9)
end
local overlayLabel = overlay:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
overlayLabel:SetPoint("BOTTOM", overlay, "TOP", 0, 3)
overlayLabel:SetText("Pawnder Pet Frame")
overlay:SetScript("OnDragStart", function() if not InCombatLockdown() then pf:StartMoving() end end)
overlay:SetScript("OnDragStop", function()
    pf:StopMovingOrSizing()
    SaveCorner()
end)

-- the layout editor: the UI kit's panel, with the Pawnder header
local K = NS.kit
local panel = K.Panel("PawnderEditPanel", 240, 300, "Pawnder Pet Frame")
local body = panel.body

-- style picker
K.Label(body, 14, -10, "Style", 10)
local styleButtons = {}
local RefreshPanel
for i, key in ipairs(STYLE_ORDER) do
    local b = K.Button(body, SKINS[key].label, 66, false, function()
        if InCombatLockdown() then return end
        SaveCorner()
        db.style = key
        ApplySkin(key); ApplyScale(true); UpdateAll()
        RefreshPanel()
    end)
    b:SetPoint("TOPLEFT", 14 + (i - 1) * 72, -26)
    styleButtons[key] = b
end

-- size slider
local sizeLabel = K.Label(body, 14, -58, "", 10)
local slider = K.Slider(body, 212, 0.5, 2, 0.05, function(_, v)
    sizeLabel:SetText(("Size: %d%%"):format(math.floor(v * 100 + 0.5)))
    if not db or InCombatLockdown() then return end
    if math.abs((db.frameScale or 1) - v) > 0.001 then SetFrameScale(v) end
end)
slider:SetPoint("TOPLEFT", 14, -76)

-- tooltip lines
K.Label(body, 14, -104, "Show in tooltip", 10)
local TIP_LINES = { { "happiness", "Happiness" }, { "loyalty", "Loyalty" }, { "tp", "Training points" },
                    { "xp", "Experience" }, { "diet", "Diet" } }
local tipChecks = {}
for i, t in ipairs(TIP_LINES) do
    local cb = K.Check(body, t[2], function(self) db.tip[t[1]] = self:GetChecked() and true or false end)
    cb:SetPoint("TOPLEFT", 14 + ((i - 1) % 2) * 108, -122 - math.floor((i - 1) / 2) * 24)
    tipChecks[t[1]] = cb
end
local alwaysBars = K.Check(body, "Always show bar numbers", function(self)
    db.barTextAlways = self:GetChecked() and true or false; UpdateBarText()
end)
alwaysBars:SetPoint("TOPLEFT", 14, -198)

local done = K.Button(body, "Done", 84, true)
done:SetPoint("BOTTOM", panel, "BOTTOM", 0, 14)

function RefreshPanel()
    for key, b in pairs(styleButtons) do
        b:SetPicked(key == db.style)
    end
    slider:SetValue(db.frameScale)
    sizeLabel:SetText(("Size: %d%%"):format(math.floor(db.frameScale * 100 + 0.5)))
    for key, cb in pairs(tipChecks) do cb:SetChecked(db.tip[key]) end
    alwaysBars:SetChecked(db.barTextAlways)
end

-- Place the panel beside the frame once, when editing starts. It's pinned
-- to the screen (not the frame), so resizing never moves it; drag to move.
local function PositionPanel()
    panel:ClearAllPoints()
    local r, l, t = pf:GetRight(), pf:GetLeft(), pf:GetTop()
    if not (r and l and t) then panel:SetPoint("CENTER", UIParent, "CENTER", 200, 0) return end
    local k = pf:GetEffectiveScale() / UIParent:GetEffectiveScale()
    if r * k + 260 < UIParent:GetWidth() then
        panel:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", r * k + 16, t * k)
    else
        panel:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", l * k - 16, t * k)
    end
end

-- Like Blizzard's frames: in Edit Mode the frame shows its blue outline, and its settings
-- open when you click it (yellow while selected). /pawnder unlock and "Move frame..."
-- (no Edit Mode around it) open them straight away.
local selected, inEditMode = false, false
local function Select(on)
    selected = on and true or false
    if overlay.SetBackdrop then
        if selected then
            overlay:SetBackdropColor(1, 0.82, 0, 0.16); overlay:SetBackdropBorderColor(1, 0.85, 0.1, 1)
        else
            overlay:SetBackdropColor(0.25, 0.55, 1, 0.18); overlay:SetBackdropBorderColor(0.35, 0.65, 1, 0.9)
        end
    end
    if selected then
        RefreshPanel()
        if not panel:IsShown() then PositionPanel() end
        panel:Show()
        if hooks.editSelect then pcall(hooks.editSelect, "pet") end
    else
        panel:Hide()
    end
end
overlay:SetScript("OnMouseDown", function(_, button) if button == "LeftButton" then Select(true) end end)
-- picking one of Blizzard's frames (or the Companion Frame) lets go of ours
do
    local prev = hooks.editSelect
    hooks.editSelect = function(who)
        if prev then pcall(prev, who) end
        if who ~= "pet" and selected then Select(false) end
    end
end
if EditModeManagerFrame and hooksecurefunc then
    pcall(hooksecurefunc, EditModeManagerFrame, "SelectSystem", function() if selected then Select(false) end end)
end

function EnterEdit(fromEditMode)
    if editing or InCombatLockdown() or not db or not UsingPawnder() then return end
    editing = true
    inEditMode = fromEditMode and true or false
    pcall(UnregisterUnitWatch, pf)
    pf:Show() -- visible for editing even without a pet
    overlay:Show()
    Select(not inEditMode)
end

function ExitEdit()
    if not editing then return end
    editing = false
    inEditMode = false
    Select(false)
    overlay:Hide()
    if not UsingPawnder() then return end
    if InCombatLockdown() then pendingWatch = true else RegisterUnitWatch(pf) end
end
done:SetScript("OnClick", function() NS.uiSound("click"); if inEditMode then Select(false) else ExitEdit() end end)
end

-- Pawnder's frame or Blizzard's: switch live (out of combat)
local function ApplyFrameMode()
    if InCombatLockdown() or not db then return end
    if UsingPawnder() then
        HideBlizzardPetFrame()
        if not editing then RegisterUnitWatch(pf) end
        ApplyScale(false)
    else
        ExitEdit()
        pcall(UnregisterUnitWatch, pf)
        pf:Hide()
        ShowBlizzardPetFrame()
    end
    AnchorBubble()
end
local function SetTheme(theme)
    if InCombatLockdown() or not db then return end
    db.theme = theme
    if theme ~= "blizzard" then SaveCorner(); ApplySkin(db.style) end
    ApplyFrameMode()
    UpdateAll()
    if hooks.skin then pcall(hooks.skin) end
    Print("theme: " .. theme .. ".")
end

-- Follow WoW's own Edit Mode when it exists
if EventRegistry and EventRegistry.RegisterCallback then
    pcall(EventRegistry.RegisterCallback, EventRegistry, "EditMode.Enter", function() EnterEdit(true) end, panel)
    pcall(EventRegistry.RegisterCallback, EventRegistry, "EditMode.Exit", function()
        ExitEdit()
        C_Timer.After(0.2, function() -- Edit Mode re-applies its layout on exit
            HideBlizzardPetFrame()
            if db and db.matchBlizzard then pcall(ApplyScale, true) end
        end)
    end, panel)
end



---------------------------------------------------------------------------
-- Chatter / idle ticker
---------------------------------------------------------------------------
local lastMove, nextChatter = GetTime(), GetTime() + 30
local lastNag = 0

local function Tick()
    if not db.enabled or not HasLivePet() then return end
    local now = GetTime()

    local speed = SafeNumber((GetUnitSpeed("player"))) or 0
    if speed > 0 or IsMounted() then lastMove = now end

    if InCombat() then return end

    CheckHappiness() -- in case the client doesn't send happiness events
    -- periodic reminders while the pet is not happy
    local h = PetHappiness()
    if h == 1 and now - lastNag > 90 then
        lastNag = now; Think("unhappy")
    elseif h == 2 and now - lastNag > 240 then
        lastNag = now; Think("hungrier")
    end

    CheckLoyalty()

    if now - lastMove > 90 then Think("sleepy") end

    if db.chatter and now >= nextChatter and not (hooks.quiet and hooks.quiet()) then
        nextChatter = now + db.chatterRate * (0.6 + math.random() * 0.8)
        local line = Lines.PickChatter(h)
        if line then
            Think({ id = "line", icon = line[1], lines = { Lines.Fill(line[2]) }, prio = 0, cd = 0, color = CHAT })
        else -- no lines file: the built-in chatter
            local pool = {}
            for i, c in ipairs(CHATTER) do
                local ok = c.mood == "any" or (c.mood == "happy" and h == 3)
                    or (c.mood == "hungry" and h == 2) or (c.mood == "unhappy" and h == 1)
                if ok then c.id = i; pool[#pool + 1] = c end
            end
            if #pool > 0 then
                local c = Pick(pool)
                Think({ id = c.id, icons = c.icons, diet = c.diet, lines = c.lines, prio = 0, cd = 0, color = CHAT })
            end
        end
    end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local f = CreateFrame("Frame")

local function OnSpell(unit, spellID)
    local name = SpellName(spellID)
    if not name then return end
    local key = (unit == "pet" and PET_SPELLS or PLAYER_SPELLS)[name]
    if not key then return end
    if key == "claws" and math.random() > 0.35 then return end -- don't spam every bite
    if key == "eating" then StartEating() end
    Think(key)
end

local handlers = {}

function handlers.UNIT_PET(unit)
    if unit ~= "player" then return end
    local had = state.name ~= nil
    if UnitExists("pet") then
        local same = UnitName("pet") == state.name
        if not same or not had then
            Snapshot()
            C_Timer.After(0.6, function() if HasLivePet() then Think("summoned") end end)
        end
        CheckPetBar()
    else
        state.name = nil
        queue = {}; current = nil; holder:Hide()
    end
end

function handlers.UNIT_HAPPINESS() CheckHappiness() end
function handlers.UNIT_HEALTH() CheckHealth() end
function handlers.UNIT_MAXHEALTH() CheckHealth() end
function handlers.UNIT_LEVEL()
    local old = state.level
    CheckLevel()
    if old and state.level and state.level > old then Celebrate() end
end
function handlers.UNIT_PET_EXPERIENCE() CheckXP(); CheckLoyalty() end
function handlers.PET_UI_UPDATE() CheckHappiness(); CheckLoyalty(); CheckLevel() end
function handlers.PET_BAR_UPDATE() CheckPetBar(); UpdateStance() end
function handlers.PET_ATTACK_START() petAttacking = true; UpdateRing(); Think("attack") end
function handlers.PET_ATTACK_STOP() petAttacking = false; UpdateRing() end
function handlers.PLAYER_REGEN_DISABLED() ExitEdit(); UpdateRing(); if HasLivePet() then Think("alert") end end
function handlers.LOSS_OF_CONTROL_ADDED() if HasLivePet() then Think("dizzy") end end

function handlers.PLAYER_REGEN_ENABLED()
    petAttacking = false
    UpdateRing()
    C_Timer.After(1.5, function()
        if HasLivePet() and not InCombat() and math.random() < 0.5 then Think("victory") end
    end)
end

function handlers.UNIT_SPELLCAST_SUCCEEDED(unit, _, spellID)
    OnSpell(unit, spellID)
end

function handlers.PLAYER_ENTERING_WORLD()
    HideBlizzardPetFrame()
    if UnitExists("pet") then Snapshot(); CheckPetBar() end
end

---------------------------------------------------------------------------
-- Settings page (logo + toggles) and Addon Compartment button
---------------------------------------------------------------------------
---------------------------------------------------------------------------
-- Gestures: your /emotes aimed at your pet (Pawnder_Lines.lua)
---------------------------------------------------------------------------
do
    -- true if the emote is aimed at the pet; second value: was anything targeted
    local function TargetsPet(target)
        if type(target) == "string" and target ~= "" then
            local pn = UnitName("pet")
            return target:lower() == "pet" or (pn ~= nil and target:lower() == pn:lower()), true
        end
        if UnitExists("target") then
            local ok, same = pcall(UnitIsUnit, "target", "pet")
            return ok and same == true, true
        end
        return false, false
    end

    local lastToken, lastAt = nil, 0
    local function OnEmote(token, target, actor)
        if not db or type(token) ~= "string" then return end
        if not db.enabled or not HasLivePet() then
            if db.debug then Print("  skipped: " .. (not db.enabled and "thoughts are off" or "no live pet out")) end
            return
        end
        if db.debug then Print(("emote %s at %s by %s"):format(tostring(token), tostring(target), tostring(actor or "you"))) end
        if not actor then
            if token:upper() == lastToken and GetTime() - lastAt < 1.5 then return end
            lastToken, lastAt = token:upper(), GetTime()
        end
        local L = NS and NS.LINES
        if not (L and L.gestures) then return end
        token = token:upper()
        local g = L.gestures[token]
        if not g then
            if db.debug then Print("  no reaction for " .. token) end
            return
        end
        if not actor then -- your own emote: must be aimed at the pet (or a solo emote)
            local atPet, hadTarget = TargetsPet(target)
            if not atPet and (hadTarget or not g.solo or math.random() > g.solo) then
                if db.debug then Print("  not aimed at your pet, skipped") end
                return
            end
        end
        -- one pool of every line that fits (the more specific, the more copies),
        -- picked without repeating what it said lately
        local pool = {}
        local function Add(list, w)
            for _, l in ipairs(list or {}) do for _ = 1, w do pool[#pool + 1] = l end end
        end
        local fam = UnitCreatureFamily("pet")
        local fl = L.gestureFamilies and type(fam) == "string" and not IsSecret(fam)
            and L.gestureFamilies[(fam:lower():gsub("[%s%-']", ""))]
        local bond = hooks.bond and hooks.bond() or "friendly"
        local tier, rude = "stranger", false
        if actor and hooks.friend then tier, rude = hooks.friend(actor, token) end
        local gf = L.gestureFriend or {}
        if PetHappiness() == 1 and g.unhappy then
            Add(g.unhappy, 1)
        elseif actor and tier == "disliked" and gf.disliked then
            Add(gf.disliked, 1) -- it remembers people, and how they treated it
        elseif actor and rude and (tier == "friend" or tier == "best") and gf.hurt then
            Add(gf.hurt, 1)
        else
            Add(g.lines, 1)
            Add(fl and fl[token], 2)
            local trait = hooks.personality and hooks.personality()
            if trait then
                local NICE_TOKENS = { PET = 1, PAT = 1, HUG = 1, CUDDLE = 1, KISS = 1, LOVE = 1, SCRATCH = 1, TICKLE = 1, PRAISE = 1 }
                local RUDE_TOKENS = { POKE = 1, GLARE = 1, TEASE = 1, SLAP = 1, BITE = 1, ROAR = 1, GROWL = 1, CHICKEN = 1 }
                if NICE_TOKENS[token] then Add(trait.nice, 2) elseif RUDE_TOKENS[token] then Add(trait.rude, 2) end
            end
            if not actor then
                Add(L.gestureBond and L.gestureBond[token] and L.gestureBond[token][bond], 2) -- its bond with you
            elseif not rude and (tier == "best" or tier == "friend") then
                Add(gf[tier], tier == "best" and 4 or 3)
            elseif tier == "stranger" and not rude then
                Add(L.gestureStranger and L.gestureStranger[bond], 2)
            end
        end
        if #pool == 0 then return end
        local lines = { Lines.PickFresh(pool) }
        Think({ id = "gesture" .. token, tip = "gesture", icons = g.icons, lines = { Lines.Fill(Pick(lines), actor) },
                prio = 3, cd = 2, color = GOOD })
    end

    -- Your own emotes are read from the game's own chat line ("You pet
    -- Housecat.", "You dance."), never by hooking the emote functions: on
    -- this client that taints them and the game blocks the action.
    -- Emotes with no target: their line doesn't name your pet.
    local SOLO_LINES = {
        { "^You dance", "DANCE" }, { "^You burst into tears", "CRY" }, { "^You cry", "CRY" },
        { "^You cheer", "CHEER" }, { "^You laugh", "LAUGH" }, { "^You applaud", "APPLAUD" },
        { "^You clap", "CLAP" }, { "^You sit down", "SIT" }, { "^You fall asleep", "SLEEP" },
        { "^You roar", "ROAR" }, { "^You sigh", "SIGH" }, { "^You hang your head", "SAD" },
        { "^You fart", "FART" },
    }

    -- Other players' emotes at your pet ("Bob pets Housecat.")
    local MY_VERBS = { -- "You pet Housecat."
        { "pet", "PET" }, { "pat", "PAT" }, { "hug", "HUG" }, { "cuddle", "CUDDLE" }, { "kiss", "KISS" },
        { "love", "LOVE" }, { "scratch", "SCRATCH" }, { "tickle", "TICKLE" }, { "praise", "PRAISE" },
        { "thank", "THANK" }, { "congratulate", "CONGRATULATE" }, { "cheer at", "CHEER" }, { "applaud", "APPLAUD" },
        { "clap", "CLAP" }, { "dance with", "DANCE" }, { "laugh at", "LAUGH" }, { "cry on", "CRY" },
        { "wave at", "WAVE" }, { "greet", "HELLO" }, { "bow before", "BOW" }, { "salute", "SALUTE" },
        { "whistle at", "WHISTLE" }, { "poke", "POKE" }, { "glare at", "GLARE" }, { "tease", "TEASE" },
        { "slap", "SLAP" }, { "bite", "BITE" }, { "roar at", "ROAR" }, { "growl at", "GROWL" },
        { "beg", "BEG" }, { "flex at", "FLEX" }, { "say hello to", "HELLO" }, { "wave goodbye to", "BYE" },
        { "snuggle", "CUDDLE" }, { "blow a kiss to", "KISS" },
    }
    local VERBS = {
        { "pets", "PET" }, { "pats", "PAT" }, { "hugs", "HUG" }, { "cuddles", "CUDDLE" }, { "kisses", "KISS" },
        { "loves", "LOVE" }, { "scratches", "SCRATCH" }, { "tickles", "TICKLE" }, { "praises", "PRAISE" },
        { "thanks", "THANK" }, { "congratulates", "CONGRATULATE" }, { "cheers at", "CHEER" }, { "applauds", "APPLAUD" },
        { "claps", "CLAP" }, { "dances with", "DANCE" }, { "laughs at", "LAUGH" }, { "cries on", "CRY" },
        { "waves at", "WAVE" }, { "greets", "HELLO" }, { "bows before", "BOW" }, { "salutes", "SALUTE" },
        { "whistles at", "WHISTLE" }, { "pokes", "POKE" }, { "glares at", "GLARE" }, { "teases", "TEASE" },
        { "slaps", "SLAP" }, { "bites", "BITE" }, { "roars at", "ROAR" }, { "growls at", "GROWL" },
        { "begs", "BEG" }, { "flexes at", "FLEX" },
    }
    local watcher = CreateFrame("Frame")
    watcher:RegisterEvent("CHAT_MSG_TEXT_EMOTE")
    watcher:SetScript("OnEvent", function(_, _, text, sender)
        if db and db.debug then
            Print(("emote line: %s / from %s"):format(IsSecret(text) and "<hidden>" or tostring(text),
                IsSecret(sender) and "<hidden>" or tostring(sender)))
        end
        if type(text) ~= "string" or IsSecret(text) then return end
        if type(sender) ~= "string" or IsSecret(sender) then sender = "" end
        local me = UnitName("player")
        local who = sender:match("^([^%-]+)") or sender
        local pet = UnitName("pet")
        if text:find("^You ") and type(pet) == "string" and not IsSecret(pet) and not text:find(pet, 1, true) then
            for _, v in ipairs(SOLO_LINES) do
                if text:find(v[1]) then
                    C_Timer.After(0.1, function() pcall(OnEmote, v[2], nil) end)
                    return
                end
            end
        end
        if type(pet) ~= "string" or IsSecret(pet) or not text:find(pet, 1, true) then
            if db and db.debug then Print("  not about your pet (" .. (IsSecret(pet) and "<hidden>" or tostring(pet)) .. ")") end
            return
        end
        if text:find("^You ") or (who ~= "" and who == me) then
            for _, v in ipairs(MY_VERBS) do
                if text:find("^You " .. v[1] .. " ") then
                    C_Timer.After(0.1, function() pcall(OnEmote, v[2], pet) end)
                    return
                end
            end
            return
        end
        for _, v in ipairs(VERBS) do
            local at = text:find(" " .. v[1] .. " ", 1, true)
            if at then
                -- names here can be two words ("Elricc Melnibone pets Housecat."): everything before the verb
                local actor = (who ~= "" and who) or text:sub(1, at - 1)
                C_Timer.After(0.1, function() pcall(OnEmote, v[2], nil, actor) end)
                return
            end
        end
    end)
end

---------------------------------------------------------------------------
-- Pet emotes in chat. Addons can't make the pet itself emote, so its
-- reactions to emotes are written into your chat like a creature emote
-- (only you see them).
---------------------------------------------------------------------------
do


    hooks.echo = function(id, text, petName)
        if not db or type(text) ~= "string" or text == "" then return end
        -- reactions to people and its own chatter each have their own setting;
        -- mood chatter (hungry, happy...) stays in the bubble
        local mode
        if id:find("^chatter:gesture") or id:find("^chatter:social") then mode = db.chatReactions
        elseif id:find("^chatter:event") then mode = db.chatChatter
        else return end
        if mode == "off" then return end
        local pet = petName or UnitName("pet") or "Your pet"
        local action = Lines.VerbAction(text)
        -- public: actions go out as your emote on your next key press or button
        if action and mode == "public" and hooks.public and hooks.public(pet, action) then return end
        local frame = DEFAULT_CHAT_FRAME
        if not frame then return end
        local function Show(msg, c) frame:AddMessage(msg, c.r, c.g, c.b) end
        if action then
            local c = ChatTypeInfo and ChatTypeInfo.MONSTER_EMOTE or { r = 1, g = 0.5, b = 0.25 }
            Show(pet .. " " .. action, c)
        elseif text:find("^%*.*%*$") then
            local c = ChatTypeInfo and ChatTypeInfo.MONSTER_EMOTE or { r = 1, g = 0.5, b = 0.25 }
            Show(pet .. ": " .. text, c)
        else
            local c = ChatTypeInfo and ChatTypeInfo.MONSTER_SAY or { r = 1, g = 1, b = 0.62 }
            Show(pet .. " thinks: " .. text, c)
        end
    end
end

---------------------------------------------------------------------------
-- Tools (work with every theme, Blizzard's frame included)
---------------------------------------------------------------------------
local Tools = {}
;(function() -- own function: keeps its locals off the main chunk
    local function Enabled(key) return db and db.tools and db.tools[key] end

    -- Dungeon stance warning: pets on Aggressive/Assist pull extra packs.
    -- (Addons can't change the stance themselves; the game only allows that
    -- from your own click or key press.)
    local warnedFor, warnedAt = nil, 0
    function Tools.CheckGuard(fromZoning)
        local inInstance, kind = false, nil
        if IsInInstance then inInstance, kind = IsInInstance() end
        local risky = state.mode == "PET_MODE_AGGRESSIVE" or state.mode == "PET_MODE_ASSIST"
        local active = Enabled("stanceGuard") and inInstance and (kind == "party" or kind == "raid") and HasLivePet()
        if not (active and risky) then warnedFor = nil return end
        local key = (kind or "") .. (state.mode or "")
        if warnedFor == key and (not fromZoning or GetTime() - warnedAt < 10) then return end
        warnedFor, warnedAt = key, GetTime()
        Think({ id = "guard", tip = "guard", icons = { "alert", "m_bang" }, prio = 6, cd = 0, color = { 1, 0.5, 0.3 },
                lines = { "Careful, I might pull the whole room!", "Should I really be on attack in here?" } }, { force = true })
        Print("|cffff8040your pet is on " .. ((state.mode == "PET_MODE_ASSIST") and "Assist" or "Aggressive")
            .. " in a " .. (kind == "raid" and "raid" or "dungeon") .. ". It may pull extra packs; consider Defensive or Passive.|r")
    end

    -- Food type by item name (the game doesn't tell addons an item's diet)
    local FOOD_WORDS = {
        meat = { "meat", "haunch", "jerky", "ribs", "steak", "sausage", "chop", "flank", "kabob", "venison", "boar", "wolf", "bear",
                 "crocolisk", "raptor", "spider leg", "leg", "chunk", "wing", "egg", "bacon", "ham", "turkey", "chicken", "mutton", "beef",
                 "stag", "lion", "strider", "tiger", "goretusk", "moa", "pork", "roast", "brisket", "drumstick", "fillet" },
        fish = { "fish", "trout", "salmon", "catfish", "snapper", "mackerel", "smelt", "yellowtail", "eel", "grouper", "clam", "crab",
                 "squid", "lobster", "mightfish", "sagefish", "bass", "carp", "rockscale", "cod", "tuna", "chowder", "shrimp" },
        bread = { "bread", "muffin", "biscuit", "roll", "loaf", "cracker", "cake", "bun", "pastry", "scone", "flatbread", "rye", "pumpernickel" },
        cheese = { "cheese", "cheddar", "brie", "swiss", "gouda", "wedge" },
        fruit = { "apple", "melon", "banana", "peach", "plum", "grape", "orange", "berry", "berries", "fruit", "mango", "pear", "cherry", "lime" },
        fungus = { "mushroom", "morel", "cap", "spore", "fungus", "portabella", "bolete", "truffle" },
    }
    local function FoodType(name)
        name = name:lower()
        -- fish and cheese words first, since "fish" items can mention meat words
        for _, t in ipairs({ "fish", "cheese", "fungus", "fruit", "bread", "meat" }) do
            for _, w in ipairs(FOOD_WORDS[t]) do
                if name:find(w, 1, true) then return t end
            end
        end
    end

    Tools.FoodType = FoodType

    -- best food in your bags for this pet: its favourite whenever you carry any (it has
    -- eaten it plenty, so no guessing from the name or level needed), otherwise the
    -- highest level food it eats and can use
    function Tools.BestFood()
        local GetNumSlots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
        local GetItemID = (C_Container and C_Container.GetContainerItemID) or GetContainerItemID
        local GetItemInfoFn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
        local GetCount = (C_Item and C_Item.GetItemCount) or GetItemCount
        if #petDiets == 0 then RefreshDiets() end
        local fav = hooks.favoriteFood and hooks.favoriteFood()
        fav = type(fav) == "string" and fav:lower() or nil
        -- (with no diet known yet, only its favourite can be picked)
        if (#petDiets == 0 and not fav) or not GetNumSlots then return nil end
        local eats = {}
        for _, d in ipairs(petDiets) do eats[d] = true end
        local petLevel = SafeNumber(UnitLevel("pet")) or 1
        local best, bestLevel, seen = nil, -1, {}
        local NameByID = C_Item and C_Item.GetItemNameByID
        local favFound
        for bag = 0, 4 do
            local n = Call(GetNumSlots, bag) or 0
            for slot = 1, n do
                local id = Call(GetItemID, bag, slot)
                if id and not seen[id] then
                    seen[id] = true
                    local ok, name, _, _, ilvl, minLevel, _, _, _, _, _, _, classID, subClassID = pcall(GetItemInfoFn, id)
                    if not ok then name = nil end
                    -- (an item the client hasn't loaded yet still has a name to match on)
                    local favName = name
                    if not favName and NameByID then local ok2, n2 = pcall(NameByID, id); favName = ok2 and n2 or nil end
                    if fav and not favFound and type(favName) == "string" and favName:lower() == fav then
                        favFound = { id = id, name = favName, kind = FoodType(favName), count = Call(GetCount, id) or 1 }
                    end
                    -- consumable (0), food & drink (5); older clients may not give the subclass
                    if name and (classID == nil or (classID == 0 and (subClassID == nil or subClassID == 5))) then
                        local t = FoodType(name)
                        local lvl = math.max(minLevel or 0, (ilvl or 0) - 5)
                        if t and eats[t] and lvl <= petLevel then
                            local item = { id = id, name = name, kind = t, count = Call(GetCount, id) or 1 }
                            if lvl > bestLevel then best, bestLevel = item, lvl end
                        end
                    end
                end
            end
        end
        return favFound or best
    end


    -----------------------------------------------------------------------
    -- Macros: Pawnder keeps these up to date (only possible out of combat)
    -----------------------------------------------------------------------
    local function Spell(id, fallback) return SpellName(id) or fallback end
    local pending = false

    -- Remember whether the pet is dead, even once it has despawned (a dead,
    -- dismissed pet has no unit, so macro conditions can't tell it from a live one).
    local function CharKey()
        return (UnitName("player") or "?") .. "-" .. (GetRealmName and GetRealmName() or "?")
    end
    function Tools.PetDead()
        return db and db.petDead and db.petDead[CharKey()] or false
    end
    local function SetPetDead(dead)
        if not db then return end
        db.petDead = db.petDead or {}
        dead = dead and true or nil
        if db.petDead[CharKey()] == dead then return end
        db.petDead[CharKey()] = dead
        if Tools.UpdateMacros then pcall(Tools.UpdateMacros, "macroPet") end
    end
    function Tools.CheckPetDead()
        if not UnitExists("pet") then return end -- gone: keep what we knew
        local dead = UnitIsDead("pet")
        if dead == nil or IsSecret(dead) then return end
        SetPetDead(dead)
    end
    local DEAD_ERRORS = { "pet is dead", "pet must be revived", "pet is not alive" }
    function Tools.OnUIError(msg)
        if type(msg) ~= "string" or IsSecret(msg) or UnitExists("pet") then return end
        if (ERR_PET_SPELL_DEAD and msg == ERR_PET_SPELL_DEAD)
            or (PETTAME_DEAD and msg == PETTAME_DEAD) then SetPetDead(true) return end
        local low = msg:lower()
        for _, w in ipairs(DEAD_ERRORS) do
            if low:find(w, 1, true) then SetPetDead(true) return end
        end
    end

    local function StanceLines()
        -- the game's pet stance slash commands if this client has them,
        -- otherwise click the pet bar's stance buttons
        local lines = {}
        local function slash(name) return _G["SLASH_" .. name:upper() .. "1"] end
        local def, pas = slash("petdefensive"), slash("petpassive")
        local atk = slash("petassist") or slash("petaggressive")
        if def and pas then
            lines[#lines + 1] = pas .. " [mod:shift]"
            if atk then lines[#lines + 1] = atk .. " [mod:ctrl]" end
            lines[#lines + 1] = def .. " [nomod]"
            return lines
        end
        local slots = {}
        if GetPetActionInfo then
            for i = 1, (NUM_PET_ACTION_SLOTS or 10) do
                local name, _, isToken = Call(GetPetActionInfo, i)
                local m = isToken and NormalizeMode(name)
                if m and not slots[m] then slots[m] = i end
            end
        end
        local atkSlot = slots.PET_MODE_ASSIST or slots.PET_MODE_AGGRESSIVE
        if slots.PET_MODE_PASSIVE then lines[#lines + 1] = "/click [mod:shift] PetActionButton" .. slots.PET_MODE_PASSIVE end
        if atkSlot then lines[#lines + 1] = "/click [mod:ctrl] PetActionButton" .. atkSlot end
        if slots.PET_MODE_DEFENSIVE then lines[#lines + 1] = "/click [nomod] PetActionButton" .. slots.PET_MODE_DEFENSIVE end
        return #lines > 0 and lines or nil
    end

    local MACROS = {
        -- (its icon: the food it will feed, so you can see which; Pawnder changes it with your bags)
        { key = "macroFeed", name = "PawnderFeed", icon = "INV_Misc_Food_14", spell = 6991, live = function()
            local food = Tools.BestFood()
            if not food then return nil end
            local tex = (C_Item and C_Item.GetItemIconByID and Call(C_Item.GetItemIconByID, food.id))
                or (GetItemIcon and Call(GetItemIcon, food.id))
            return tex
        end, body = function()
            local food = Tools.BestFood()
            local feed = Spell(6991, "Feed Pet")
            if food then
                return "#showtooltip " .. feed .. "\n/cast " .. feed .. "\n/use item:" .. food.id
            end
            return "#showtooltip " .. feed .. "\n/run print(\"|cffe8b04aPawnder|r: no food your pet eats (at its level) in your bags.\")"
        end },
        { key = "macroStance", name = "PawnderStance", icon = "Ability_Defend", body = function()
            local lines = StanceLines()
            if not lines then return nil end -- pet bar not known yet
            return "#showtooltip\n" .. table.concat(lines, "\n")
        end },
        { key = "macroPet", name = "PawnderPet", icon = "Ability_Hunter_MendPet", spell = 136, body = function()
            local revive, call, mend = Spell(982, "Revive Pet"), Spell(883, "Call Pet"), Spell(136, "Mend Pet")
            if Tools.PetDead() then
                -- the pet died and is gone (e.g. you died too): revive it. If it was
                -- actually alive, Revive fails instantly and the second line calls it.
                return "#showtooltip " .. revive .. "\n/cast [@pet,dead][nopet] " .. revive
                    .. "\n/cast [nopet] " .. call .. "\n/cast [@pet,nodead] " .. mend
            end
            return "#showtooltip\n/cast [@pet,dead] " .. revive .. "; [nopet] " .. call .. "; " .. mend
        end },
        { key = "macroWindow", name = "Pawnder", icon = "Ability_Hunter_BeastTraining", live = function() return Tools.HunterPetIcon() end, body = function()
            return "/pawnder"
        end },
        { key = "macroPawboy", name = "Pawboy", icon = "INV_Box_PetCarrier_01", live = function() return Tools.CompanionIcon() end, body = function()
            return "/pawboy"
        end },
    }

    Tools.Macros = MACROS

    -- the picture of whoever is out: the macros wear it (and their own icon when nobody is)
    local function Icon(v)
        if type(v) == "number" and v > 0 then return v end
        if type(v) == "string" and v ~= "" and not (IsSecret and IsSecret(v)) then return v end
    end
    function Tools.HunterPetIcon()
        if not IsHunter() or not UnitExists("pet") then return nil end
        if GetPetIcon then
            local ok, tex = pcall(GetPetIcon)
            if ok and Icon(tex) then return tex end
        end
        -- (newer clients: the stable knows the active pet's icon)
        if C_StableInfo and C_StableInfo.GetStablePetInfo then
            local name = UnitName("pet")
            for slot = 1, 5 do
                local ok, info = pcall(C_StableInfo.GetStablePetInfo, slot)
                if ok and type(info) == "table" and info.name == name and Icon(info.icon) then return info.icon end
            end
        end
    end
    function Tools.CompanionIcon()
        if not (C_PetJournal and C_PetJournal.GetSummonedPetGUID) then return nil end
        local ok, guid = pcall(C_PetJournal.GetSummonedPetGUID)
        if not ok or not guid or (IsSecret and IsSecret(guid)) then return nil end
        local ok2, _, _, _, _, _, _, _, _, icon = pcall(C_PetJournal.GetPetInfoByPetID, guid)
        if ok2 then return Icon(icon) end
    end
    local function WantIcon(m)
        local live = m.live and select(2, pcall(m.live))
        return Icon(live) or m.icon
    end

    -- icon for showing a macro in settings
    function Tools.MacroIcon(m)
        local live = m.live and select(2, pcall(m.live))
        if Icon(live) then return live end
        if m.spell then
            local tex = (C_Spell and C_Spell.GetSpellTexture and Call(C_Spell.GetSpellTexture, m.spell))
                or (GetSpellTexture and Call(GetSpellTexture, m.spell))
            if tex then return tex end
        end
        return "Interface\\Icons\\" .. m.icon
    end

    local worn = {} -- (the icon each macro was last given, so it's only changed when it should be)
    local function Upsert(m)
        local body = m.body()
        if not body then return end
        local icon = WantIcon(m)
        local idx = GetMacroIndexByName(m.name)
        if idx and idx > 0 then
            local _, oldIcon, oldBody = GetMacroInfo(idx)
            local newIcon = m.live and worn[m.key] ~= icon and oldIcon ~= icon
            if oldBody ~= body or newIcon then EditMacro(idx, m.name, newIcon and icon or nil, body) end
            worn[m.key] = icon
        else
            worn[m.key] = icon
            local ok, err = pcall(CreateMacro, m.name, icon, body, true)
            if not ok then Print("couldn't create the " .. m.name .. " macro (your character macros may be full).") end
        end
    end

    function Tools.UpdateMacros(which)
        if not db or not GetMacroIndexByName then return end
        if InCombatLockdown() then pending = true return end
        for _, m in ipairs(MACROS) do
            -- (with companion features off, the Pawboy macro is left alone, neither made nor removed)
            -- non-hunters: only the companion macros, and their other character macros are left alone
            local skip = (m.key == "macroPawboy" and db.careOff) or (not IsHunter() and not COMPANION_MACROS[m.key])
            if (not which or which == m.key) and not skip then
                if Enabled(m.key) then pcall(Upsert, m)
                else
                    local idx = GetMacroIndexByName(m.name)
                    if idx and idx > 0 then pcall(DeleteMacro, idx) end
                end
            end
        end
    end

    function Tools.OpenMacros()
        if InCombatLockdown() then return end
        if not (C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Blizzard_MacroUI")) and UIParentLoadAddOn then
            pcall(UIParentLoadAddOn, "Blizzard_MacroUI")
        end
        if ShowMacroFrame then pcall(ShowMacroFrame) end
    end

    function Tools.RefreshAll()
        pcall(Tools.CheckGuard, false)
        pcall(Tools.UpdateMacros)
    end

    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PET_BAR_UPDATE", "UNIT_PET",
                         "BAG_UPDATE_DELAYED", "UNIT_LEVEL", "PLAYER_REGEN_ENABLED",
                         "UNIT_HEALTH", "UNIT_FLAGS", "UI_ERROR_MESSAGE", "COMPANION_UPDATE" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    ev:SetScript("OnEvent", function(_, e, unit, msg)
        if not db then return end
        if e == "UI_ERROR_MESSAGE" then
            pcall(Tools.OnUIError, type(msg) == "string" and msg or unit)
            return
        elseif e == "COMPANION_UPDATE" then
            -- (a companion came out or went away: the Pawboy macro wears its picture)
            C_Timer.After(0.6, function() pcall(Tools.UpdateMacros, "macroPawboy") end)
            return
        elseif e == "UNIT_HEALTH" or e == "UNIT_FLAGS" then
            if unit == "pet" then pcall(Tools.CheckPetDead) end
            return
        end
        if e == "UNIT_PET" or e == "PET_BAR_UPDATE" or e == "PLAYER_ENTERING_WORLD" then
            pcall(Tools.CheckPetDead)
        end
        if e == "PLAYER_ENTERING_WORLD" or e == "ZONE_CHANGED_NEW_AREA" then
            C_Timer.After(1, function() pcall(Tools.CheckGuard, true); pcall(Tools.UpdateMacros) end)
        elseif e == "PLAYER_REGEN_ENABLED" then
            if pending then pending = false; pcall(Tools.UpdateMacros) end
        elseif e == "BAG_UPDATE_DELAYED" or e == "UNIT_LEVEL" then
            pcall(Tools.UpdateMacros, "macroFeed")
        elseif e == "UNIT_PET" and unit ~= "player" then
            return
        else
            C_Timer.After(0.2, function() pcall(Tools.CheckGuard, false); pcall(Tools.UpdateMacros) end)
        end
    end)
end)()

hooks.skin = function() Tools.RefreshAll() end

local settingsCategory

-- forWindow: build a second copy for the Pawnder window instead of the
-- Options > AddOns page (the game doesn't share one page between the two)
local function BuildSettingsPage(forWindow)
    if not forWindow and not (Settings and Settings.RegisterCanvasLayoutCategory) then return end
    local page = CreateFrame("Frame")
    page:Hide()
    local refreshers = {}
    local function OnRefresh(fn) refreshers[#refreshers + 1] = fn end
    local function RefreshAll() for _, fn in ipairs(refreshers) do pcall(fn) end end
    page:SetScript("OnShow", RefreshAll)

    local GOLD = { 1, 0.82, 0 }
    local function Label(parent, text, template, x, y)
        local fs = parent:CreateFontString(nil, "ARTWORK", template or "GameFontHighlight")
        fs:SetPoint("TOPLEFT", x, y)
        fs:SetJustifyH("LEFT")
        fs:SetText(text)
        return fs
    end
    local function Section(text, x, y, w)
        local h = Label(page, text, "GameFontNormalLarge", x, y)
        if NS.uiFont then NS.uiFont(h, 16, NS.ui and NS.ui.label) end -- (the window's look: Fredoka, lavender)
        local line = page:CreateTexture(nil, "ARTWORK")
        local ec = NS.ui and NS.ui.edgeHi or { GOLD[1], GOLD[2], GOLD[3] }
        line:SetColorTexture(ec[1], ec[2], ec[3], NS.ui and 1 or 0.35)
        line:SetPoint("TOPLEFT", x, y - 22)
        line:SetSize(w, 1)
        return h
    end
    local function Check(text, x, y, get, set, tip)
        local cb = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
        cb:SetSize(24, 24)
        cb:SetPoint("TOPLEFT", x, y)
        local fs = cb.Text or cb.text
        if type(fs) ~= "table" then fs = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlight"); fs:SetPoint("LEFT", cb, "RIGHT", 2, 0) end
        fs:SetFontObject("GameFontHighlight")
        fs:SetText(text)
        cb:SetScript("OnClick", function(self)
            if NS.uiSound then NS.uiSound(self:GetChecked() and "on" or "off") end
            set(self:GetChecked() and true or false); RefreshAll()
        end)
        if tip then
            cb:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(text, 1, 1, 1)
                GameTooltip:AddLine(tip, nil, nil, nil, true); GameTooltip:Show()
            end)
            cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
        end
        OnRefresh(function() cb:SetChecked(get()) end)
        return cb
    end
    local function Slider(text, x, y, w, lo, hi, step, fmt, get, set)
        local label = Label(page, text, "GameFontHighlight", x, y)
        local value = page:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        value:SetPoint("TOPRIGHT", page, "TOPLEFT", x + w, y)
        local s = CreateFrame("Slider", nil, page, "BackdropTemplate")
        s:SetPoint("TOPLEFT", x, y - 18)
        s:SetSize(w, 16)
        s:SetOrientation("HORIZONTAL")
        s:SetMinMaxValues(lo, hi)
        s:SetValueStep(step)
        s:SetObeyStepOnDrag(true)
        s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
        if s.SetBackdrop then
            s:SetBackdrop({ bgFile = "Interface\\Buttons\\UI-SliderBar-Background", edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
                tile = true, tileSize = 8, edgeSize = 8, insets = { left = 3, right = 3, top = 6, bottom = 6 } })
        end
        local loading = false
        s:SetScript("OnValueChanged", function(_, v)
            v = math.floor(v / step + 0.5) * step
            value:SetText(fmt(v))
            if not loading then set(v) end
        end)
        OnRefresh(function() loading = true; s:SetValue(get()); value:SetText(fmt(get())); loading = false end)
        return s, label
    end
    local function Button(text, x, y, w, onClick)
        local b = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
        b:SetSize(w, 24)
        b:SetPoint("TOPLEFT", x, y)
        b:SetText(text)
        b:SetScript("OnClick", onClick)
        return b
    end
    local function Pct(v) return ("%d%%"):format(math.floor(v * 100 + 0.5)) end
    local function OutOfCombat() if InCombatLockdown() then Print("that can only be changed out of combat."); return false end return true end

    -- header -------------------------------------------------------------
    local logo = page:CreateTexture(nil, "ARTWORK")
    logo:SetTexture(MEDIA .. "logo") -- square canvas: draw it square so the card isn't squashed
    logo:SetSize(88, 88)
    logo:SetPoint("TOPLEFT", 6, -6)
    local title = Label(page, "Pawnder", "GameFontNormalHuge", 94, -18)
    local version = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version"))
        or (GetAddOnMetadata and GetAddOnMetadata(ADDON, "Version")) or ""
    local ver = page:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    ver:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 8, 2)
    -- (the packager writes the release's tag in; a copy straight from the repo says "dev")
    if version == "" or version:find("@", 1, true) then version = "dev" else version = "v" .. version:gsub("^v", "") end
    ver:SetText(version)
    local blurb = Label(page, "A pet frame for hunters whose pet thinks out loud: hunger, healing, level ups, loyalty and chatter.", "GameFontHighlight", 94, -46)
    blurb:SetWidth(520)

    local function MacroRow(t, x, y)
        Check(t[2], x, y, function() return db.tools[t[1]] end, function(v)
            db.tools[t[1]] = v
            if not InCombatLockdown() then Tools.RefreshAll() end
            if t[1]:find("^macro") and v and InCombatLockdown() then Print("the macro will be made when combat ends.") end
        end, t[3])
        -- the macro itself: drag it to your bars
        local m
        for _, mm in ipairs(Tools.Macros or {}) do if mm.key == t[1] then m = mm end end
        if m then
            local b = CreateFrame("Button", nil, page)
            b:SetSize(30, 30)
            b:SetPoint("TOPLEFT", x + 262, y + 3)
            local icon = b:CreateTexture(nil, "ARTWORK")
            icon:SetAllPoints()
            local border = b:CreateTexture(nil, "OVERLAY")
            border:SetTexture("Interface\\Buttons\\UI-Quickslot2")
            border:SetPoint("TOPLEFT", -11, 11); border:SetPoint("BOTTOMRIGHT", 11, -11)
            b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
            b:RegisterForDrag("LeftButton")
            b:RegisterForClicks("LeftButtonUp")
            local function Pickup()
                if InCombatLockdown() then return end
                local idx = GetMacroIndexByName and GetMacroIndexByName(m.name)
                if idx and idx > 0 then PickupMacro(idx) end
            end
            b:SetScript("OnDragStart", Pickup)
            b:SetScript("OnClick", Pickup)
            b:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(m.name, 1, 1, 1)
                GameTooltip:AddLine(t[3], nil, nil, nil, true)
                local idx = GetMacroIndexByName and GetMacroIndexByName(m.name)
                if idx and idx > 0 then
                    local _, _, body = GetMacroInfo(idx)
                    GameTooltip:AddLine(" ")
                    GameTooltip:AddLine((body or ""):gsub("|", "||"), 0.6, 0.8, 1, true)
                    GameTooltip:AddLine(" ")
                    GameTooltip:AddLine("Drag onto your action bar.", 0.4, 1, 0.4)
                else
                    GameTooltip:AddLine("Turn it on to create it.", 1, 0.5, 0.3)
                end
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave", function() GameTooltip:Hide() end)
            OnRefresh(function()
                icon:SetTexture(Tools.MacroIcon(m))
                local exists = GetMacroIndexByName and (GetMacroIndexByName(m.name) or 0) > 0
                icon:SetDesaturated(not exists)
                b:SetAlpha(exists and 1 or 0.45)
            end)
        end
    end

    local L, R = 16, 340
    if not IsHunter() then
        blurb:SetText("Companion pets that keep you company, and hunters' pets to make friends with.")
        -- companions ----------------------------------------------------------
        Section("Companions", L, -104, 300)
        local function W() if hooks.widgetChanged then pcall(hooks.widgetChanged) end end
        Check("Companion care", L, -132, function() return not db.careOff end,
            function(v) if NS.setCare then NS.setCare(v) else db.careOff = not v or nil end end,
            "The little game: needs, moods and looking after your companions, the Companion Frame and Pawboy. Off: your companions still have their pages, react to you and make memories.")
        Check("Show Companion Frame", L, -156, function() return db.widgetShow end, function(v) db.widgetShow = v; W() end,
            "A little card for the companion that's out: its portrait, mood and needs. Click it for Pawboy, right-click to look after it. Hides in combat.")
        Check("Show its thoughts", L + 150, -156, function() return db.widgetThoughts ~= false end, function(v) db.widgetThoughts = v; W() end)
        Check("Window sounds", L, -204, function() return db.windowSound ~= false end, function(v) db.windowSound = v end,
            "Soft little sounds as you use this window: opening and closing it, tabs, picking from the list, buttons and ticks.")
        Check("Bring your companion back", L, -180, function() return db.careAutoSummon ~= false end,
            function(v) db.careAutoSummon = v; if hooks.windowChanged then pcall(hooks.windowChanged) end end,
            "When no companion is out (after a loading screen, a flight or dying), your next button press takes out the last one you had. Put it away yourself and it stays home.")
        -- tools ---------------------------------------------------------------
        Section("Tools", R, -104, 300)
        MacroRow({ "macroWindow", "Pawnder macro", "Opens and closes the Pawnder window." }, R, -132)
        MacroRow({ "macroPawboy", "Pawboy macro", "Opens and closes Pawboy, the little handheld with your companion on it." }, R, -166)
        local chatNote = page:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
        chatNote:SetPoint("TOPLEFT", L, -236)
        chatNote:SetWidth(300); chatNote:SetJustifyH("LEFT")
        chatNote:SetText("Where your companions speak, and how often: the Personality & Chat tab.")
        local note = page:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
        note:SetPoint("TOPLEFT", R, -204)
        note:SetWidth(300); note:SetJustifyH("LEFT")
        note:SetText("Drag a macro's icon onto your action bar. Pawnder keeps them up to date.")
    else
    Section("Pet frame", L, -104, 300)
    local function Radio(text, x, y, mode, tip)
        local ok, rb = pcall(CreateFrame, "CheckButton", nil, page, "UIRadioButtonTemplate")
        if not ok then rb = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate") end
        rb:SetSize(20, 20)
        rb:SetPoint("TOPLEFT", x, y)
        local fs = page:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        fs:SetPoint("LEFT", rb, "RIGHT", 4, 0)
        fs:SetText(text)
        rb:SetScript("OnClick", function()
            if OutOfCombat() then SetTheme(mode) end
            RefreshAll()
        end)
        OnRefresh(function() rb:SetChecked(db.theme == mode) end)
        if tip then
            rb:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(text, 1, 1, 1)
                GameTooltip:AddLine(tip, nil, nil, nil, true); GameTooltip:Show()
            end)
            rb:SetScript("OnLeave", function() GameTooltip:Hide() end)
        end
        return rb
    end
    Label(page, "Theme", "GameFontNormal", L, -134)
    Radio("Pawnder", L + 54, -132, "pawnder", "Pawnder's hand-painted frame with mood, loyalty, diet and stance.")
    Radio("Modern", L + 140, -132, "modern", "The same frame in a flat, modern look.")
    Radio("Blizzard", L + 222, -132, "blizzard", "Keep the game's own pet frame. Pawnder adds its info to the frame's tooltip, and thought bubbles pop out of its portrait.")

    Label(page, "Style", "GameFontNormal", L, -168)
    local cardX = L
    for _, key in ipairs(STYLE_ORDER) do
        local card = CreateFrame("Button", nil, page, "BackdropTemplate")
        card:SetSize(96, 74)
        card:SetPoint("TOPLEFT", cardX, -186)
        if card.SetBackdrop then
            card:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        end
        local th = card:CreateTexture(nil, "ARTWORK")
        OnRefresh(function() th:SetTexture(MEDIA .. (db.theme == "modern" and "thumb_mod_" or "thumb_") .. key) end)
        th:SetSize(90, 45)
        th:SetPoint("TOP", 0, -4)
        local name = card:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        name:SetPoint("BOTTOM", 0, 6)
        name:SetText(SKINS[key].label)
        card:SetScript("OnClick", function()
            if db.theme == "blizzard" or not OutOfCombat() then return end
            SaveCorner(); db.style = key; ApplySkin(key); ApplyScale(true); UpdateAll()
            RefreshAll()
        end)
        OnRefresh(function()
            local on, usable = db.style == key, db.theme ~= "blizzard"
            if card.SetBackdropColor then
                card:SetBackdropColor(0, 0, 0, on and 0.55 or 0.3)
                card:SetBackdropBorderColor(on and 1 or 0.4, on and 0.82 or 0.4, on and 0 or 0.4, on and 1 or 0.6)
            end
            card:SetAlpha(usable and 1 or 0.4)
            name:SetTextColor(on and 1 or 0.85, on and 0.82 or 0.85, on and 0 or 0.85)
        end)
        cardX = cardX + 102
    end

    Slider("Size", L, -272, 300, 0.5, 2, 0.05, Pct, function() return db.frameScale end,
        function(v) if OutOfCombat() then SetFrameScale(v) end end)
    Check("Match Blizzard's pet frame size", L, -312, function() return db.matchBlizzard end,
        function(v) db.matchBlizzard = v; if OutOfCombat() then ApplyScale(true) end end,
        "At 100%, Pawnder's frame is as big as Blizzard's pet frame, and follows the size you give it in Edit Mode.")
    Check("Always show bar numbers", L, -338, function() return db.barTextAlways end,
        function(v) db.barTextAlways = v; UpdateBarText() end, "Otherwise numbers show when you hover the frame.")
    Button("Move frame...", L + 4, -370, 140, function()
        if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
        if not OutOfCombat() then return end
        EnterEdit()
    end)

    Section("Tools", L, -412, 300)
    local toolChecks = {
        { "stanceGuard", "Dungeon stance warning", "Entering a dungeon or raid with your pet on Aggressive or Assist warns you with a bubble and a chat message, so it doesn't pull extra packs." },
        { "macroFeed", "PawnderFeed macro", "Feeds your pet the best food it eats from your bags. Pawnder rewrites it when your bags or pet change." },
        { "macroStance", "PawnderStance macro", "Defensive. Shift: Passive. Ctrl: Assist / Aggressive." },
        { "macroPet", "PawnderPet macro", "Revives your pet if it's dead (even after you died too), calls it if it's missing, otherwise Mend Pet." },
        { "macroWindow", "Pawnder macro", "Opens and closes the Pawnder window." },
        { "macroPawboy", "Pawboy macro", "Opens and closes Pawboy, the little handheld with your companion on it." },
    }
    for i, t in ipairs(toolChecks) do
        MacroRow(t, L, (i == 1) and -440 or (-440 - 30 - (i - 2) * 34))
    end

    -- right column: thoughts and tooltip ----------------------------------
    Section("Thought bubbles", R, -104, 300)
    Check("Show thought bubbles", R, -132, function() return db.enabled end, function(v)
        db.enabled = v
        if not v then queue = {}; current = nil; holder:Hide() end
    end)
    Check("Captions beside bubbles", R, -156, function() return db.showText end, function(v) db.showText = v end)
    Check("Idle chatter", R, -180, function() return db.chatter end, function(v) db.chatter = v end,
        "Random thoughts while you're out of combat: sniffing around, spotting squirrels, sulking when hungry.")
    Slider("Chatter about every", R, -212, 300, 20, 180, 5, function(v) return ("%d sec"):format(math.floor(v + 0.5)) end,
        function() return db.chatterRate end, function(v) db.chatterRate = v end)
    Slider("Bubble size", R, -256, 300, 0.5, 2, 0.05, Pct, function() return db.scale end,
        function(v) db.scale = v; holder:SetScale(v) end)
    Button("Preview bubbles", R + 4, -298, 140, function() SlashCmdList.PAWNDER("test") end)

    -- the Pawnder window's border
    Label(page, "Window border", "GameFontNormal", R, -338)
    local function BorderRadio(text, x, mode, tip)
        local ok, rb = pcall(CreateFrame, "CheckButton", nil, page, "UIRadioButtonTemplate")
        if not ok then rb = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate") end
        rb:SetSize(20, 20)
        rb:SetPoint("TOPLEFT", x, -336)
        local fs = page:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        fs:SetPoint("LEFT", rb, "RIGHT", 4, 0)
        fs:SetText(text)
        rb:SetScript("OnClick", function()
            if NS.uiSound then NS.uiSound("click") end
            db.windowBorder = mode
            if hooks.windowBorder then pcall(hooks.windowBorder) end
            RefreshAll()
        end)
        rb:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(text, 1, 1, 1)
            GameTooltip:AddLine(tip, nil, nil, nil, true); GameTooltip:Show()
        end)
        rb:SetScript("OnLeave", function() GameTooltip:Hide() end)
        OnRefresh(function() rb:SetChecked((db.windowBorder or "pawnder") == mode) end)
    end
    BorderRadio("Pawnder", R + 104, "pawnder", "A soft purple edge with rounded corners.")
    Check("Window sounds", R, -360, function() return db.windowSound ~= false end, function(v) db.windowSound = v end,
        "Soft little sounds as you use this window: opening and closing it, tabs, picking from the list, buttons and ticks.")
    BorderRadio("Classic", R + 190, "classic", "The game's classic gold-trimmed dialog border.")


    Section("Tooltip shows", R, -386, 300)
    local tips = { { "happiness", "Happiness" }, { "loyalty", "Loyalty" }, { "tp", "Training points" },
                   { "xp", "Experience" }, { "diet", "Diet" } }
    for i, t in ipairs(tips) do
        Check(t[2], R + ((i - 1) % 2) * 150, -414 - math.floor((i - 1) / 2) * 24,
            function() return db.tip[t[1]] end, function(v) db.tip[t[1]] = v end)
    end

    -- the companion widget (Pawnder_Widget) -----------------------------------
    Section("Companions", R, -566, 300)
    local function W() if hooks.widgetChanged then pcall(hooks.widgetChanged) end end
    Check("Companion care", R, -594, function() return not db.careOff end,
        function(v) if NS.setCare then NS.setCare(v) else db.careOff = not v or nil end end,
        "The little game: needs, moods and looking after your companions, the Companion Frame and Pawboy. Off: your companions still have their pages, react to you and make memories, just like your hunter pet.")
    Check("Show Companion Frame", R, -618, function() return db.widgetShow end, function(v) db.widgetShow = v; W() end,
        "A little card for the companion that's out: its portrait, mood and needs. Click it for Pawboy, right-click to look after it. Hides in combat.")
    Check("Show its thoughts", R + 150, -618, function() return db.widgetThoughts ~= false end, function(v) db.widgetThoughts = v; W() end)
    Check("Bring your companion back", R, -642, function() return db.careAutoSummon ~= false end,
        function(v) db.careAutoSummon = v; if hooks.windowChanged then pcall(hooks.windowChanged) end end,
        "When no companion is out (after a loading screen, a flight or dying), your next button press takes out the last one you had. Put it away yourself and it stays home.")

    end -- (hunter layout)

    -- reset -----------------------------------------------------------------
    local function ResetNow()
        if InCombatLockdown() then return end
        ResetCharSettings() -- (this character's settings; CareCoins, what they bought and pets' memories stay)
        if IsHunter() then ApplySkin(db.style); ApplyFrameMode(); PlaceFrame(); UpdateAll() end
        RefreshAll(); Tools.RefreshAll()
        if hooks.widgetChanged then pcall(hooks.widgetChanged) end
    end
    local hunter = IsHunter()
    if hunter then
        local macroNote = page:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
        macroNote:SetPoint("TOPLEFT", L, -648)
        macroNote:SetText("Drag a macro's icon onto your action bar. Pawnder keeps them up to date.")
    end

    Button("Reset to defaults", R + 4, hunter and -500 or -250, 140, function()
        NS.kit.Ask("Reset settings?", "Reset this character's Pawnder settings to their defaults?",
            "CareCoins, what they bought and your pets' memories stay.", ResetNow)
    end)
    local hint = page:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    hint:SetPoint("TOPLEFT", R + 4, hunter and -532 or -282)
    hint:SetText("Type /pawnder for chat commands.")

    if forWindow then return page end

    -- everything else lives in the Pawnder window
    local open = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
    open:SetSize(150, 26)
    open:SetPoint("TOPRIGHT", -20, -16)
    open:SetText("Open Pawnder")
    open:SetScript("OnClick", function() if hooks.openWindow then hooks.openWindow("pet") end end)

    settingsCategory = Settings.RegisterCanvasLayoutCategory(page, "Pawnder")
    Settings.RegisterAddOnCategory(settingsCategory)
    if hooks.settingsBuilt then pcall(hooks.settingsBuilt, settingsCategory) end
end

hooks.buildSettingsPage = function() return BuildSettingsPage(true) end

function Pawnder_ToggleWindow()
    if hooks.toggleWindow then hooks.toggleWindow() end
end
BINDING_HEADER_PAWNDER = "Pawnder"
BINDING_NAME_PAWNDER_TOGGLE = "Open or close the Pawnder window"

function Pawnder_OnCompartmentClick()
    if hooks.openWindow then
        hooks.openWindow()
    elseif settingsCategory and Settings and Settings.OpenToCategory then
        Settings.OpenToCategory(settingsCategory:GetID())
    else
        SlashCmdList.PAWNDER("")
    end
end

function Pawnder_OnCompartmentEnter(_, button)
    GameTooltip:SetOwner(button or UIParent, "ANCHOR_LEFT")
    GameTooltip:SetText("Pawnder")
    GameTooltip:AddLine("Click for settings. /pawnder for commands.", 1, 1, 1)
    GameTooltip:Show()
end

function Pawnder_OnCompartmentLeave()
    GameTooltip:Hide()
end

local fe = CreateFrame("Frame") -- keeps the pet frame up to date
fe:SetScript("OnEvent", function(_, event, unit)
    local ok, err = pcall(function()
    if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then UpdateHealth()
    elseif event == "UNIT_POWER_UPDATE" or event == "UNIT_MAXPOWER" or event == "UNIT_DISPLAYPOWER" then UpdatePower()
    elseif event == "UNIT_PET_EXPERIENCE" then UpdateXP(); UpdateInfo()
    elseif event == "DISPLAY_SIZE_CHANGED" or event == "UI_SCALE_CHANGED" then
        C_Timer.After(0.1, function() if not InCombatLockdown() then PlaceFrame() end end)
    elseif event == "PLAYER_REGEN_ENABLED" then
        if pendingWatch then pendingWatch = false; if UsingPawnder() then RegisterUnitWatch(pf) end end
        PlaceFrame(); HideBlizzardPetFrame()
    elseif event == "UNIT_PET" then
        if unit == "player" then petDiets = {}; UpdateAll(); HideBlizzardPetFrame() end
    else UpdateAll() end
    end)
    if not ok and db and db.debug then Print("frame update: " .. tostring(err)) end
end)

-- Where things are saved. Settings belong to each character (PawnderCharDB), so a new
-- character starts fresh, welcome page and all. What's shared across the account stays in
-- PawnderDB: CareCoins and what they bought, and pets' memories (kept by character name).
local SHARED = { wallet = true, pets = true, companions = true, friends = true, petDead = true,
                 careLast = true, lastSeen = true, holidaySeen = true, legacy = true, version = true,
                 tourSeen = true } -- (Breanni's tour: once for your account)
local CHAR_VERSION = 8
ResetCharSettings = function()
    wipe(PawnderCharDB); PawnderCharDB.version = CHAR_VERSION
    PawnderCharDB.welcomed, PawnderCharDB.welcomedCompanions = true, true -- (no welcome again)
    CopyDefaults(DEFAULTS, PawnderCharDB)
end
local function CopyDeep(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = CopyDeep(x) end
    return t
end
-- Before 1.0 settings were saved for the whole account. They're kept aside, and each character
-- that had already used Pawnder takes a copy the first time it logs in; new ones start fresh.
local function SplitSettings()
    if (PawnderDB.version or 1) < CHAR_VERSION then
        local legacy = {}
        for k, v in pairs(PawnderDB) do
            if not SHARED[k] then legacy[k] = v end
        end
        for k in pairs(legacy) do PawnderDB[k] = nil end
        if next(legacy) then PawnderDB.legacy = legacy end
        PawnderDB.version = CHAR_VERSION
    end
    if type(PawnderCharDB) == "table" then return end
    PawnderCharDB = {}
    local key, legacy = (UnitName("player") or "?") .. "-" .. (GetRealmName and GetRealmName() or "?"), PawnderDB.legacy
    local function Has(t) return type(PawnderDB[t]) == "table" and PawnderDB[t][key] ~= nil end
    if type(legacy) == "table" and (Has("pets") or Has("companions") or Has("lastSeen") or Has("careLast")) then
        for k, v in pairs(legacy) do PawnderCharDB[k] = CopyDeep(v) end
    end
end

local function Init()
    PawnderDB = PawnderDB or {}
    if next(PawnderDB) == nil then PawnderDB.version = CHAR_VERSION end -- (a new install: nothing to bring over)
    -- the pre-1.0 account-wide settings, brought up to date before they're split per character
    local old = PawnderDB
    if (PawnderDB.version or 1) < CHAR_VERSION then
        if (old.version or 1) < 3 then
            old.showText = false
            -- settings from the old nameplate/anchor versions
            old.anchor, old.point, old.frameName = nil, nil, nil
            old.plates, old.plateVisible, old.plateHideOthers = nil, nil, nil
            if old.savedCVars then -- put back nameplate settings an old version changed
                for k, v in pairs(old.savedCVars) do pcall(SetCVar, k, v) end
                old.savedCVars = nil
            end
            old.version = 3
        end
        if old.version < 4 then
            old.frameScale = 1 -- frames got a smaller base size; start fresh at 100%
            old.version = 4
        end
        if old.version < 5 then
            if old.hideBlizzard == false then old.frameMode = "blizzard" end
            old.hideBlizzard = nil
            old.version = 5
        end
        if old.version < 6 then
            old.theme = old.frameMode == "blizzard" and "blizzard" or "pawnder"
            old.frameMode = nil
            old.version = 6
        end
        if old.version < 7 then -- one chat setting became two
            if old.chatEmotes then
                old.chatChatter, old.chatReactions = old.chatEmotes, old.chatEmotes
            end
            old.chatEmotes = nil
            old.version = 7
        end
    end
    SplitSettings()
    PawnderCharDB.version = CHAR_VERSION
    CopyDefaults(DEFAULTS, PawnderCharDB)
    -- one table for the rest of the addon: account keys go to PawnderDB, the rest to this character
    db = setmetatable({}, {
        __index = function(_, k) if SHARED[k] then return PawnderDB[k] end return PawnderCharDB[k] end,
        __newindex = function(_, k, v) if SHARED[k] then PawnderDB[k] = v else PawnderCharDB[k] = v end end,
    })
    pcall(BuildSettingsPage)

    if not IsHunter() then -- companions only: just their macros
        C_Timer.After(2, function() if not InCombatLockdown() then pcall(Tools.UpdateMacros) end end)
        return
    end

    if db.style == "radial" then db.style = "portrait" end
    if not SKINS[db.style] then db.style = "full" end
    ApplySkin(db.style)
    PlaceFrame()
    HookBlizzardTooltip()
    ApplyFrameMode() -- Pawnder's frame (shown with your pet) or Blizzard's
    UpdateAll()

    for _, ev in ipairs({ "UNIT_PET", "PET_UI_UPDATE", "PET_BAR_UPDATE", "PET_ATTACK_START",
                          "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD",
                          "LOSS_OF_CONTROL_ADDED", "PET_ATTACK_STOP" }) do
        pcall(f.RegisterEvent, f, ev)
    end
    for _, ev in ipairs({ "UNIT_HAPPINESS", "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_LEVEL",
                          "UNIT_PET_EXPERIENCE" }) do
        pcall(f.RegisterUnitEvent, f, ev, "pet")
    end
    pcall(f.RegisterUnitEvent, f, "UNIT_SPELLCAST_SUCCEEDED", "player", "pet")

    for _, ev in ipairs({ "UNIT_PET", "PET_UI_UPDATE", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED",
                          "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED" }) do
        pcall(fe.RegisterEvent, fe, ev)
    end
    for _, ev in ipairs({ "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER",
                          "UNIT_HAPPINESS", "UNIT_LEVEL", "UNIT_NAME_UPDATE", "UNIT_PORTRAIT_UPDATE",
                          "UNIT_MODEL_CHANGED", "UNIT_PET_EXPERIENCE" }) do
        pcall(fe.RegisterUnitEvent, fe, ev, "pet")
    end

    C_Timer.NewTicker(5, function() pcall(Tick); pcall(UpdateInfo) end)
    C_Timer.NewTicker(3, function() -- page through foods if it eats more than two
        local per = SK and SK.food and #SK.food or 0
        if per > 0 and #petDiets > per then foodPage = foodPage + 1; pcall(UpdateFood) end
    end)
end

f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function(_, event, ...)
    if event == "PLAYER_LOGIN" then Init() return end
    local h = handlers[event]
    if h then
        local ok, err = pcall(h, ...)
        if not ok and db and db.debug then Print("error in " .. event .. ": " .. tostring(err)) end
    end
end)

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------
local TEST_SETS = {}
TEST_SETS.all = { "hungry", "happy", "content", "unhappy", "heal", "critical", "combat", "defensive",
    "paw", "target", "passive", "follow", "levelup", "loyalty", "sleep", "alert", "confused", "search",
    "eye", "blind", "claws", "mended", "howl", "dash", "shell", "dizzy", "ghost" }
TEST_SETS.diet = { "diet_bread", "diet_bread_sad", "diet_bread_urgent", "diet_cheese", "diet_cheese_sad", "diet_cheese_urgent", "diet_fish", "diet_fish_sad", "diet_fish_urgent", "diet_fruit", "diet_fruit_sad", "diet_fruit_urgent", "diet_fungus", "diet_fungus_sad", "diet_fungus_urgent", "diet_meat", "diet_meat_sad", "diet_meat_urgent" }
TEST_SETS.moods = { "m_anger", "m_bang", "m_bangbang", "m_bird", "m_bone", "m_broken", "m_bulb", "m_butterfly", "m_crown", "m_dots", "m_eye", "m_fire", "m_fish", "m_glowpaw", "m_grass", "m_ham", "m_heart", "m_heart2", "m_heartdown", "m_hearts_pink", "m_heartsparkle", "m_huff", "m_interrobang", "m_leaf", "m_magnify", "m_pawheart", "m_pawprints", "m_pawquestion", "m_purplehearts", "m_question", "m_question2", "m_rabbit", "m_rain", "m_rainbow", "m_sparkleheart", "m_sparklepaw", "m_squirrel", "m_star", "m_sun", "m_tear", "m_thumbsup", "m_tornado", "m_twohearts", "m_whereham", "m_zzz" }

local HUNTER_ONLY = { on = true, off = true, test = true, think = true, unlock = true, lock = true, scale = true,
    framescale = true, text = true, chatter = true, style = true, chat_chatter = true, talk = true, stats = true,
    theme = true, blizzard = true, petinfo = true, cheat = true, guard = true, feed = true }
local function CompanionHelp()
    Print("commands:")
    print("  /pawnder - open the Pawnder window (/pawnder help for this list)")
    print("  /pawboy - open or put away Pawboy (also /pawnder pawboy)")
    print("  /pawnder tour - Breanni shows you round Pawboy again")
    print("  /pawnder widget on | off | reset - the Companion Frame")
    print("  /pawnder rename [nickname | reset] - give your companion a nickname")
    print("  /pawnder care on | off - companion care (needs, moods, the Companion Frame and Pawboy)")
    print("  /pawnder autosummon on | off - bring your companion back after loading screens")
    print("  /pawnder coins - your CareCoins")
    print("  /pawnder alarm <hh:mm> <text> [daily] - set an alarm (also list, clear)")
    print("  /pawnder scene <name> | next | auto - the backdrop on its page")
    print("  /pawnder chat reactions frame | personal | public - where companion reactions to /pet, /hug... go")
    print("  /pawnder welcome - show the welcome page again")
    print("  /pawnder pad auto | xbox | playstation | nintendo - controller button symbols")
    print("  /pawnder reset - restore this character's settings")
end
local function Help()
    if not IsHunter() then return CompanionHelp() end
    Print("commands:")
    print("  /pawnder on | off - turn thoughts on or off")
    print("  /pawnder test [diet | moods] - show every bubble in a set once")
    print("  /pawnder think <name> - show one thought (e.g. hungry, levelup, loyalty)")
    print("  /pawnder unlock | lock - open or close the layout editor (in Edit Mode, click the frame)")
    print("  /pawnder style full | mini | portrait - frame style")
    print("  /pawnder scale <0.5-2> - bubble size")
    print("  /pawnder framescale <0.5-2> - pet frame size")
    print("  /pawnder text on | off - captions beside the bubble")
    print("  /pawnder chatter on | off | <seconds> - idle chatter and how often")
    print("  /pawnder chat chatter frame | personal | public - where its own chatter goes")
    print("  /pawnder chat reactions frame | personal | public - where its reactions to /pet, /hug... go")
    print("  /pawnder talk quiet | calm | normal | chatty - how often the pet speaks up")
    print("  /pawnder stats - your pet's history")
    print("  /pawnder - open the Pawnder window (/pawnder help for this list)")
    print("  /pawnder welcome - show the welcome page again")
    print("  /pawnder pad auto | xbox | playstation | nintendo - controller button symbols")
    print("  /pawnder theme pawnder | modern | blizzard - frame look")
    print("  /pawnder reset - restore this character's settings")
end

SLASH_PAWNDER1 = "/pawnder"
SlashCmdList.PAWNDER = function(msg)
    local raw = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
    -- nicknames and alarm notes keep their capitals (everything else is matched lowercased)
    local rc, rarg = raw:match("^(%S+)%s*(.-)$")
    local KEEP_CASE = { rename = true, alarm = true, alarms = true }
    if rc and KEEP_CASE[rc:lower()] and hooks.slash and hooks.slash(rc:lower(), rarg) then return end
    msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    local cmd, arg = msg:match("^(%S*)%s*(.-)$")
    -- "/pawnder chat chatter public", "/pawnder chat reactions personal", "/pawnder reactions public"
    if cmd == "chat" or cmd == "reactions" then
        local which, rest = arg:match("^(%S+)%s+(%S+)$")
        if cmd == "reactions" then which, rest = "reactions", arg end
        if which == "chatter" or which == "reactions" then cmd, arg = "chat_" .. which, rest end
    end

    if (cmd == "" or cmd == "window" or cmd == "pet" or cmd == "open") and hooks.openWindow then
        hooks.openWindow(cmd == "pet" and "pet" or nil)
        return
    elseif cmd == "help" then
        Help()
        return
    end
    -- not a hunter: the hunter pet commands aren't there
    if not IsHunter() and HUNTER_ONLY[cmd] and not (cmd == "cheat" and (arg:find("^care") or arg:find("^coins"))) then
        Print("that's for hunters and their pets.")
        return
    end
    if cmd == "on" or cmd == "off" then
        db.enabled = cmd == "on"
        if not db.enabled then queue = {}; current = nil; holder:Hide() end
        Print("thoughts " .. (db.enabled and "on" or "off") .. ".")
    elseif cmd == "test" then
        local set = TEST_SETS[arg] or TEST_SETS.all
        for i, name in ipairs(set) do
            C_Timer.After((i - 1) * 1.1, function()
                Think({ icon = name, lines = { name }, prio = 9, cd = 0, color = CHAT, tip = "test:" .. name },
                      { force = true, life = 1.05 })
            end)
        end
    elseif cmd == "think" then
        if THOUGHTS[arg] then Think(arg, { force = true })
        else
            local keys = {}
            for k in pairs(THOUGHTS) do keys[#keys + 1] = k end
            table.sort(keys)
            Print("thoughts: " .. table.concat(keys, ", "))
        end
    elseif cmd == "unlock" then
        EnterEdit()
    elseif cmd == "lock" then
        ExitEdit()
    elseif cmd == "scale" then
        local n = tonumber(arg)
        if n then db.scale = math.min(2, math.max(0.5, n)); holder:SetScale(db.scale) end
        Print("bubble scale " .. db.scale .. ".")
    elseif cmd == "framescale" then
        local n = tonumber(arg)
        if n and not InCombatLockdown() then SetFrameScale(math.min(2, math.max(0.5, n))) end
        Print("frame scale " .. db.frameScale .. ".")
    elseif cmd == "text" then
        db.showText = arg == "on"
        Print("captions " .. (db.showText and "on" or "off") .. ".")
    elseif cmd == "chatter" then
        local n = tonumber(arg)
        if n then db.chatterRate = math.max(10, n); db.chatter = true
        else db.chatter = arg ~= "off" end
        Print("chatter " .. (db.chatter and ("on, about every " .. db.chatterRate .. "s") or "off") .. ".")
    elseif cmd == "style" and SKINS[arg] then
        if InCombatLockdown() then Print("try again after combat.") return end
        SaveCorner(); db.style = arg; ApplySkin(arg); ApplyScale(true); UpdateAll()
        Print("frame style: " .. SKINS[arg].label .. ".")
    elseif (cmd == "chat" or cmd == "chat_chatter" or cmd == "chat_reactions") and (arg == "off" or arg == "frame" or arg == "on"
            or arg == "me" or arg == "personal" or arg == "private" or arg == "public" or arg == "everyone") then
        local mode = ((arg == "off" or arg == "frame") and "off") or ((arg == "public" or arg == "everyone") and "public") or "self"
        local where = mode == "public" and "in public (sent on your next key press or button)"
            or mode == "self" and "in your chat (only you see it)" or "in the pet frame only"
        if cmd ~= "chat_reactions" then db.chatChatter = mode; Print("its own chatter: " .. where .. ".") end
        if cmd ~= "chat_chatter" then db.chatReactions = mode; Print("its reactions to people: " .. where .. ".") end
        if hooks.chatMode then pcall(hooks.chatMode) end
    elseif cmd == "theme" and (arg == "pawnder" or arg == "modern" or arg == "blizzard") then
        if InCombatLockdown() then Print("try again after combat.") return end
        SetTheme(arg)
    elseif cmd == "blizzard" then
        if InCombatLockdown() then Print("try again after combat.") return end
        SetTheme(arg == "show" and "blizzard" or "pawnder")
    elseif cmd == "reset" then
        if InCombatLockdown() then Print("try again after combat.") return end
        ResetCharSettings() -- (this character's settings; CareCoins, what they bought and pets' memories stay)
        if IsHunter() then PlaceFrame() end
        if hooks.widgetChanged then pcall(hooks.widgetChanged) end
        Print("settings reset for this character.")
    elseif cmd == "petinfo" then
        Print("what the game reports for your pet:")
        PetInfoReport()
    elseif cmd == "debug" then
        db.debug = not db.debug; Print("debug " .. (db.debug and "on" or "off") .. ".")
    elseif hooks.slash and hooks.slash(cmd, arg) then
        return
    else
        Help()
    end
end

-- for Pawnder_Events.lua
NS.api = {
    Think = Think, Lines = Lines, hooks = hooks, Print = Print,
    HasLivePet = HasLivePet, InCombat = InCombat, PetHappiness = PetHappiness, PetLoyalty = PetLoyalty,
    FoodType = function(name) return Tools.FoodType and Tools.FoodType(name) end,
    Diets = function() if #petDiets == 0 then RefreshDiets() end return petDiets end,
    UpdateMacros = function(which) if Tools.UpdateMacros then pcall(Tools.UpdateMacros, which) end end,
    SpellName = SpellName, IsSecret = IsSecret, SafeNumber = SafeNumber, Pick = Pick, Call = Call,
    PetExperience = PetExperience, PetStance = function() return state.mode, state.cmd end,
    LastThought = function() return lastThought end,
    db = function() return db end, CHAT = CHAT, GOOD = GOOD, WARN = WARN, BAD = BAD,
}
