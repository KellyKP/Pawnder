-- Pawnder: things your pet notices and reacts to (pet life, your actions,
-- the world, other people), how often it speaks up, its memory and stats,
-- and the optional "Everyone" chat mode.
--
-- Lines: "*verb ...*" lines are actions (they go to chat as an emote);
-- anything else is a thought (bubble, and "Housecat thinks: ..." for you only).
-- %n = pet name, %p = your name, %x = the thing it reacts to.
local _, NS = ...
local A = NS.api
if not A then return end

local Think, Lines, hooks, Pick = A.Think, A.Lines, A.hooks, A.Pick
local IsSecret, SafeNumber = A.IsSecret, A.SafeNumber
local function DB() return A.db() end
local function Str(v) return type(v) == "string" and not IsSecret(v) and v or nil end
local function Bool(v) if v == nil or IsSecret(v) then return nil end return v and true or false end

---------------------------------------------------------------------------
-- What it can say. group: which "Reacts to" switch covers it.
-- chance: how likely it speaks up (scaled by How often). cd: seconds before
-- the same reaction again. important: also in dungeons, ignores spacing.
-- direct: you caused it (your spell, your loot), so no global spacing.
-- types: extra lines for canine / feline / ursine / reptile / avian /
-- arthropod / beast pets, picked over the generic ones most of the time.
---------------------------------------------------------------------------
local E = {
    -- pet life ---------------------------------------------------------------
    dismiss = { group = "life", chance = 0.6, cd = 300, noPet = true, icons = { "paw" },
        wary = { "*leaves without looking back.*" },
        devoted = { "*looks back at %p three times before going.*", "*whines, then reluctantly trots away.*" },
        lines = { "*pads off into the wild, glancing back once.*", "*trots away to do pet things.*", "*wanders off, tail high.*" },
        types = { avian = { "*takes wing and vanishes over the trees.*" },
                  reptile = { "*slinks off toward the nearest water.*" },
                  feline = { "*stalks off without a backward glance.*" } } },
    afterdeath = { follows = { "summoned" }, group = "life", chance = 1, cd = 60, important = true, icons = { "m_question2", "m_pawheart" },
        wary = { "*hangs back, then sniffs at %p from a distance.*" },
        devoted = { "*knocks %p over with relief.*", "*refuses to leave %p's side now.*" },
        lines = { "*sniffs %p all over. You smell like a graveyard.*", "*circles %p twice, then presses close.*",
                  "*nudges %p's hand, checking {ptheyre} really back.*" } },
    revive = { follows = { "revived" }, group = "life", chance = 1, cd = 30, important = true, icons = { "m_rainbow", "m_glowpaw" },
        wary = { "*gets up and eyes %p, unsure what just happened.*" },
        devoted = { "*gets straight up and licks %p's face.*" },
        lines = { "*shakes off the dust and stretches.*", "*staggers up and licks %p's hand.*", "*blinks, then wags like nothing happened.*" },
        types = { feline = { "*stands, shakes, and pretends that never happened.*" },
                  reptile = { "*heaves itself up with a slow, offended blink.*" } } },
    landed = { group = "life", chance = 0.8, cd = 120, icons = { "dizzy", "m_tornado" },
        lines = { "*wobbles a little after the flight.*", "*shakes out its fur, glad to be on the ground.*" },
        types = { avian = { "*looks offended that %p flew without {him}.*" } } },
    -- your actions -------------------------------------------------------
    eat = { group = "actions", chance = 0.6, cd = 240, direct = true, icons = { "m_ham", "m_whereham" },
        hungry = { "*stares at %p's food. Stares harder.*", "*drools a little.*", "*inches closer to %p's plate.*" },
        wary = { "*watches %p eat from a careful distance.*" },
        devoted = { "*rests its chin on %p's knee while %p eats.*" },
        lines = { "*lies down beside %p while %p eats.*", "*keeps %p company, chin on its paws.*" } },
    drink = { group = "actions", chance = 0.4, cd = 300, direct = true, icons = { "m_dots" },
        lines = { "*laps at a puddle to keep %p company.*", "*sits and waits while %p drinks.*" } },
    fish = { group = "actions", chance = 0.6, cd = 240, direct = true, icons = { "m_fish", "m_eye" },
        lines = { "*watches the bobber, tail twitching.*", "*stares into the water, very still.*" },
        types = { feline = { "*crouches at the water's edge, ready to pounce.*" },
                  ursine = { "*wades in to show %p how it's really done.*" },
                  reptile = { "*sinks low in the shallows, eyes on the fish.*" },
                  avian = { "*eyes the water hungrily.*" } } },
    herb = { group = "actions", chance = 0.35, cd = 300, direct = true, icons = { "m_leaf", "m_grass" },
        lines = { "*sneezes at the herbs.*", "*sniffs the plant, then sneezes.*", "*tries to eat the herbs.*" } },
    mine = { group = "actions", chance = 0.35, cd = 300, direct = true, icons = { "m_bang" },
        lines = { "*flinches at every swing of the pick.*", "*paws at the shiny bits in the rock.*" } },
    skin = { group = "actions", chance = 0.35, cd = 300, direct = true, icons = { "m_ham" },
        lines = { "*sniffs the hide hopefully.*", "*waits for scraps.*" } },
    bandage = { group = "actions", chance = 0.7, cd = 180, direct = true, icons = { "m_pawheart", "mended" },
        lines = { "*nudges %p's bandaged arm gently.*", "*watches %p wrap the wound, whining softly.*" } },
    mount = { group = "actions", chance = 0.4, cd = 600, icons = { "dash" },
        wary = { "*trails well behind the mount.*" },
        devoted = { "*runs right alongside %p, tongue out.*" },
        lines = { "*breaks into a run to keep up.*", "*eyes the mount suspiciously.*" } },
    fall = { group = "actions", chance = 0.8, cd = 60, icons = { "m_interrobang", "m_bang" },
        wary = { "*watches %p fall with mild interest.*" },
        devoted = { "*races down to check %p is okay.*" },
        lines = { "*peers down after %p.*", "*winces at the landing.*", "*scrambles down after %p.*" },
        types = { avian = { "*glides down after %p, smug.*" }, feline = { "*lands neatly beside %p. Show-off.*" } } },
    swim = { group = "actions", chance = 0.4, cd = 600, icons = { "m_rain" },
        lines = { "*paddles happily after %p.*", "*swims along, nose just above the water.*" },
        types = { feline = { "*grumbles about getting wet.*" },
                  reptile = { "*glides through the water, finally in its element.*" },
                  canine = { "*paddles happily after %p.*" } } },
    trap = { group = "actions", chance = 0.4, cd = 300, direct = true, icons = { "m_eye" },
        lines = { "*steps very carefully around the trap.*", "*sniffs the trap, then backs away.*" } },
    aspect = { group = "actions", chance = 0.5, cd = 600, direct = true, icons = { "dash" },
        lines = { "*bounds alongside, faster now.*", "*stretches its legs, ready to run.*" } },
    hearth = { group = "actions", chance = 0.7, cd = 600, direct = true, icons = { "m_bulb" },
        lines = { "*perks up. Home time?*", "*wags at the glow of the hearthstone.*" } },
    scare = { group = "actions", chance = 0.8, cd = 120, direct = true, icons = { "m_question" },
        lines = { "*looks at %p, unsure whose side {hes} on.*", "*backs away from %p a little.*" } },
    stable = { group = "actions", chance = 0.8, cd = 300, icons = { "m_eye", "m_huff" },
        wary = { "*eyes the stable master like it might be a better deal.*" },
        devoted = { "*plants itself at %p's feet. {He} is NOT staying here.*" },
        lines = { "*eyes the other pets in the stable warily.*", "*presses against %p's leg. Don't leave {him} here.*" } },
    trainer = { group = "actions", chance = 0.4, cd = 600, icons = { "m_bulb" },
        lines = { "*watches the trainer closely.*", "*sits up straight, hoping for a treat.*" } },
    merchant = { group = "actions", chance = 0.2, cd = 900, icons = { "m_magnify" },
        lines = { "*sniffs the merchant's wares.*", "*eyes the merchant's food.*" } },
    catch = { group = "actions", chance = 0.35, cd = 45, direct = true, traitChance = { foodie = 4 }, icons = { "m_fish", "m_whereham" },
        lines = { "*sniffs the %x.*", "*watches %p unhook the %x.*", "*nudges the %x with its nose.*", "*eyes the %x as it flops.*" },
        types = { feline = { "*crouches, staring at the %x.*" }, ursine = { "*reaches a paw toward the %x.*" },
                  reptile = { "*opens its jaws a little at the %x.*" }, avian = { "*cocks its head at the %x.*" } },
        hungry = { "*stares at the %x, then at %p.*", "*whines at the %x.*" } },
    epic = { group = "actions", chance = 1, cd = 30, direct = true, important = true, icons = { "m_star", "m_crown" },
        lines = { "*stares at the shiny new thing %p just picked up.*", "*does a little happy hop at %p's loot.*" } },
    pose = { group = "actions", chance = 1, cd = 30, direct = true, icons = { "m_star", "m_sparklepaw" },
        lines = { "*sits up extra tall and holds very, very still.*", "*tilts its head at just the right angle.*", "*blinks at the exact wrong moment.*" } },
    -- world ----------------------------------------------------------------
    newzone = { group = "world", chance = 0.7, cd = 240, icons = { "search", "m_pawprints" },
        lines = { "*sniffs the unfamiliar air of %x.*", "*looks around %x, ears up.*", "*takes in %x, nose working.*" } },
    dungeon = { group = "world", chance = 1, cd = 600, important = true, icons = { "alert", "m_eye" },
        lines = { "*bristles at the shadows of %x.*", "*stays close to %p in %x.*", "*sniffs the stale air of %x.*" } },
    raid = { group = "world", chance = 1, cd = 600, important = true, icons = { "alert", "m_bangbang" },
        lines = { "*goes very quiet as they enter %x.*", "*stays right at %p's side in %x.*" } },
    boss = { group = "world", chance = 1, cd = 60, important = true, icons = { "howl", "m_anger" },
        lines = { "*lowers its head and growls at %x.*", "*bares its teeth at %x.*" } },
    bossdown = { group = "world", chance = 1, cd = 30, important = true, icons = { "m_crown", "m_star" },
        lines = { "*stands over the fallen %x, proud.*", "*sniffs %x's body, satisfied.*" } },
    rare = { group = "world", chance = 0.9, cd = 180, icons = { "m_interrobang", "alert" },
        lines = { "*freezes, staring at %x.*", "*raises its hackles at the sight of %x.*" } },
    critter = { group = "world", chance = 0.3, cd = 300, icons = { "m_rabbit", "m_squirrel", "m_bird" },
        lines = { "*quivers, staring at the %x.*", "*wiggles, ready to chase the %x.*" },
        types = { feline = { "*drops low, tail lashing at the %x.*" } } },
    town = { group = "world", chance = 0.4, cd = 900, icons = { "m_magnify" },
        lines = { "*sniffs at all the city smells.*", "*weaves between the townsfolk's legs.*", "*watches the crowds warily.*" } },
    dawn = { group = "world", chance = 0.8, cd = 3600, icons = { "m_sun" },
        lines = { "*stretches as the sun comes up.*", "*yawns at the dawn.*" },
        types = { avian = { "*fluffs its feathers in the morning light.*" } } },
    night = { group = "world", chance = 0.8, cd = 3600, icons = { "m_zzz", "m_eye" },
        lines = { "*settles closer to %p as night falls.*", "*watches the dark with shining eyes.*" },
        families = { owl = { "*perks up. Night is its time.*" }, bat = { "*stirs, wide awake now.*" } } },
    winterveil = { group = "world", chance = 1, cd = 3600, important = true, icons = { "m_star", "m_sparkleheart" },
        lines = { "*sniffs the Winter Veil gifts hopefully.*", "*has a bit of tinsel stuck to {him}.*" } },
    hallowsend = { group = "world", chance = 1, cd = 3600, important = true, icons = { "ghost", "m_bang" },
        lines = { "*jumps at a carved pumpkin.*", "*begs for Hallow's End treats.*" } },
    midsummer = { group = "world", chance = 1, cd = 3600, important = true, icons = { "m_fire", "m_sun" },
        lines = { "*keeps a safe distance from the bonfires.*", "*watches the Midsummer fires, fascinated.*" } },
    love = { group = "world", chance = 1, cd = 3600, important = true, icons = { "m_hearts_pink", "m_twohearts" },
        lines = { "*sneezes at the love-scented air.*", "*nuzzles %p. It's that season.*" } },
    -- other people ---------------------------------------------------------
    yawn = { group = "social", chance = 0.7, cd = 300, icons = { "m_zzz", "sleep" },
        lines = { "*yawns a tiny squeaky yawn right after %x.*", "*sees %x yawn and gets very sleepy.*" } },
    dance = { group = "social", chance = 0.5, cd = 300, icons = { "m_sparklepaw", "m_star" },
        lines = { "*bounces along to %x's dancing.*", "*watches %x dance, head tilted.*" } },
    laugh = { group = "social", chance = 0.3, cd = 300, icons = { "m_question" },
        lines = { "*tilts its head at %x's laughter.*", "*wags at %x's laugh.*" } },
    sing = { group = "social", chance = 0.6, cd = 300, icons = { "howl" },
        lines = { "*howls along with %x.*", "*flattens its ears at %x's singing.*" },
        types = { feline = { "*flattens its ears at %x's singing.*" }, canine = { "*howls along with %x.*" } } },
    named = { group = "social", chance = 1, cd = 120, icons = { "m_interrobang", "m_question2" },
        wary = { "*glances around for whoever said its name.*" },
        devoted = { "*looks to %p. Did {pthey} call?*" },
        lines = { "*perks up its ears at the sound of its name.*", "*looks up sharply. Did %x say its name?*" } },
    partydeath = { group = "social", chance = 1, cd = 20, important = true, icons = { "m_tear", "m_broken" },
        wary = { "*sniffs %x, then looks away.*" },
        devoted = { "*stands guard over %x until they get up.*" },
        lines = { "*whines at %x's body.*", "*nudges %x, then looks at %p.*" } },
    otherpet = { group = "social", chance = 0.35, cd = 300, icons = { "m_eye", "m_question" },
        lines = { "*sizes up %x.*", "*sniffs in %x's direction.*" } },
    newfood = { follows = { "eating" }, group = "memory", chance = 0.8, cd = 30, direct = true, icons = { "m_question2", "m_magnify" },
        lines = { "*sniffs the %x carefully before eating.*", "*tries the %x. Hmm.*" },
        wary = { "*won't touch the %x until %p looks away.*" } },
    feedfav = { follows = { "eating" }, group = "memory", chance = 1, cd = 20, direct = true, important = true, icons = { "m_sparkleheart", "m_hearts_pink", "m_star" },
        lines = { "*devours the %x. Its favourite!*", "*gulps down the %x and looks up for more.*", "*does a happy little dance over the %x.*" },
        devoted = { "*eats the %x, then leans against %p, completely happy.*", "*takes the %x gently from %p's hand. Its favourite.*",
                    "*sighs happily over the %x. %p remembered.*" } },
    feedother = { follows = { "eating" }, group = "memory", chance = 0.45, cd = 60, direct = true, icons = { "m_whereham", "m_question" },
        lines = { "*eats the %x, but keeps glancing at the bag. Any %y?*", "*eats the %x politely. It's no %y.*" },
        wary = { "*eats the %x, then turns its back on %p. {He} wanted %y.*" } },
    newfav = { follows = { "eating" }, group = "memory", chance = 1, cd = 60, important = true, icons = { "m_crown", "m_sparkleheart" },
        lines = { "*has decided: %x is the best food in Azeroth.*", "*perks up at the smell of %x. Definitely its favourite now.*" } },
    bondup = { group = "memory", chance = 1, cd = 60, important = true, icons = { "m_sparkleheart", "m_twohearts" },
        lines = { "*looks at %p differently now. Something has changed.*", "*stays a little closer to %p than before.*" } },
    bonddown = { group = "memory", chance = 1, cd = 60, important = true, icons = { "m_heartdown", "m_broken" },
        lines = { "*pulls away from %p a little.*", "*ignores %p's call, just for a moment.*" } },
    friendNear = { group = "social", chance = 0.9, cd = 120, icons = { "m_twohearts", "m_pawheart" },
        lines = { "*perks up. %x is here!*", "*wants very badly to be friends with %x.*", "*trots over to say hi to %x.*", "*recognises %x and wiggles.*" } },
    foeNear = { group = "social", chance = 0.9, cd = 300, icons = { "m_anger", "m_huff" },
        lines = { "*growls quietly at %x.*", "*keeps %p between itself and %x.*", "*watches %x very carefully.*" } },
    -- memory ---------------------------------------------------------------
    grudge = { group = "memory", chance = 1, cd = 300, important = true, icons = { "m_anger", "m_fire" },
        lines = { "*growls low at %x. {He} remembers.*", "*stares at %x. {He} hasn't forgotten.*" } },
    missed = { group = "memory", chance = 1, cd = 60, important = true, icons = { "m_twohearts", "m_pawheart" },
        wary = { "*sniffs %p, as if {he} has forgotten {pthem}.*" },
        devoted = { "*knocks %p flat with joy.*", "*cries and wags and cries some more.*" },
        lines = { "*bounds over, thrilled %p is back.*", "*whines and leans its whole weight against %p.*" } },
    milestone = { group = "memory", chance = 1, cd = 60, important = true, icons = { "m_crown", "m_twohearts" },
        lines = { "*leans against %p. %x fights together, and counting.*", "*looks up at %p. %x fights side by side.*" } },
}

-- more lines from Pawnder_EventLines.lua (no duplicates)
do
    local function Merge(into, from)
        local seen = {}
        for _, l in ipairs(into) do seen[l] = true end
        for _, l in ipairs(from) do if not seen[l] then into[#into + 1] = l; seen[l] = true end end
    end
    for key, extra in pairs(NS.EVENT_LINES or {}) do
        local ev = E[key]
        if ev then
            for _, field in ipairs({ "lines", "hungry", "wary", "devoted" }) do
                if extra[field] then ev[field] = ev[field] or {}; Merge(ev[field], extra[field]) end
            end
            for _, field in ipairs({ "types", "families" }) do
                for k, list in pairs(extra[field] or {}) do
                    ev[field] = ev[field] or {}
                    ev[field][k] = ev[field][k] or {}
                    Merge(ev[field][k], list)
                end
            end
        end
    end
end

-- the kind of place you're in (Pawnder_Zones.lua): snow, desert, swamp, inns...
do
    local Z = NS.zones
    local ICONS = { snow = { "m_rain", "m_eye" }, desert = { "m_sun" }, jungle = { "m_leaf", "m_bird" }, swamp = { "m_huff" },
                    spooky = { "ghost", "m_eye" }, forest = { "m_leaf", "m_squirrel" }, plains = { "m_grass", "dash" },
                    fire = { "m_fire" }, strange = { "m_question2", "m_interrobang" }, inn = { "m_zzz", "m_ham" },
                    beach = { "m_fish", "m_sun" }, city = { "m_magnify" } }
    for biome, lines in pairs(Z and Z.PetLines or {}) do
        E["biome_" .. biome] = { group = "world", chance = 0.6, cd = 900, icons = ICONS[biome] or { "m_pawprints" },
                                 lines = lines, types = Z.PetTypes[biome] }
    end
end

E.anniversary = { group = "memory", chance = 1, cd = 3600, important = true, icons = { "m_sparkleheart", "m_twohearts", "m_star" },
    lines = { "*leans against %p and stays there.*", "*brings %p a stick and drops it at {ptheir} feet.*", "*sits close to %p all evening.*" } }
for k, q in pairs(NS.PERSONALITY and NS.PERSONALITY.quirks or {}) do
    if q.lines then
        E["quirk_" .. k] = { group = "life", chance = 0.8, cd = 240, icons = { "m_interrobang", "m_eye", "m_question" }, lines = q.lines }
    end
    if q.afterFight then
        E["quirk_" .. k .. "_fight"] = { group = "life", chance = 0.35, cd = 300, icons = { "m_star", "m_magnify" }, lines = q.afterFight }
    end
end

-- Little stories: a few lines a moment apart, when nothing's going on.
local STORIES = {
    camp = {
        { "*spots a beetle.*", "*stalks the beetle very slowly.*", "*pounces. The beetle escapes.*" },
        { "*turns in a circle three times.*", "*lies down with a big sigh.*" },
        { "*digs at the ground.*", "*digs faster.*", "*finds nothing and looks at %p as if it's {ptheir} fault.*" },
        { "*scratches behind its ear.*", "*scratches the other ear, just in case.*" },
        { "*sniffs the wind.*", "*sniffs again, ears up.*", "*decides it's nothing and lies down.*" },
    },
    road = {
        { "*trots ahead.*", "*stops to sniff something very important.*", "*hurries to catch up.*" },
        { "*spots something in the grass.*", "*chases it off the road.*", "*comes back, looking pleased.*" },
        { "*walks right at %p's heel.*", "*bumps into %p's leg.*" },
        { "*marks a tree.*", "*marks another tree. This is its road now.*" },
    },
    town = {
        { "*sniffs a passing guard.*", "*gets a stern look and sits.*" },
        { "*follows the smell of the bakery.*", "*is dragged back by %p.*" },
        { "*watches a cat on a rooftop.*", "*eyes the cat. The cat eyes {him} back.*" },
    },
}
local STORY_TYPES = {
    feline = { camp = { { "*grooms one paw.*", "*grooms the other paw.*", "*looks at %p as if THEY need a bath.*" } } },
    avian = { camp = { { "*preens a loose feather.*", "*shakes out its wings.*" } } },
    reptile = { camp = { { "*finds a warm rock.*", "*flattens itself on the rock, eyes half closed.*" } } },
    ursine = { camp = { { "*sniffs a log for grubs.*", "*rips the log open.*", "*eats the grubs, very content.*" } } },
}

local STORY_BOND = {
    wary = {
        camp = { { "*lies down a few steps from %p.*", "*watches %p with one eye open.*" },
                 { "*creeps closer to %p.*", "*freezes when %p moves, then backs off again.*" } },
        road = { { "*trails behind %p.*", "*stops, considers wandering off, and follows after all.*" } },
    },
    devoted = {
        camp = { { "*brings %p a stick.*", "*drops it at %p's feet.*", "*waits, tail going.*" },
                 { "*curls up against %p.*", "*sighs happily and falls asleep.*" },
                 { "*rests its head on %p's foot.*", "*looks up at %p, completely content.*" } },
        road = { { "*walks so close {he} keeps bumping %p.*", "*looks up every few steps to check on %p.*" } },
        town = { { "*stays glued to %p's side in the crowd.*", "*growls softly at anyone who gets too close to %p.*" } },
    },
}

local PRESETS = {
    quiet  = { gap = 300, mult = 0.35, chatter = 300, label = "Quiet" },
    calm   = { gap = 150, mult = 0.6,  chatter = 150, label = "Calm" },
    normal = { gap = 60,  mult = 1,    chatter = 90,  label = "Normal" },
    chatty = { gap = 25,  mult = 1.6,  chatter = 45,  label = "Chatty" },
}

---------------------------------------------------------------------------
-- Pet memory and stats (per character, per pet name)
---------------------------------------------------------------------------
local function CharKey()
    return (Str(UnitName("player")) or "?") .. "-" .. (GetRealmName and Str(GetRealmName()) or "?")
end
local lastPet -- name of the pet we last saw

local function Kind(unit)
    local fam = Str(UnitCreatureFamily(unit))
    if fam then return fam end
    return Str(UnitCreatureType(unit))
end
local function Plural(k)
    if not k then return "them" end
    if k:find("[Ww]olf$") then return k:sub(1, -2) .. "ves" end
    if k:find("[sx]$") then return k .. "es" end
    if k:find("[^aeiou]y$") then return k:sub(1, -2) .. "ies" end
    return k .. "s"
end

-- 1.0.0 held grudges against whole kinds of creature ("Humanoids"). Those can't be narrowed down
-- afterwards, so they're let go (and the moment that announced them); new ones go in s.foes.
local cleaned
local function DropOldGrudges(pets)
    if cleaned == pets then return end
    cleaned = pets
    for _, char in pairs(pets) do
        for _, s in pairs(char) do
            if type(s) == "table" and s.grudges then
                s.grudges = nil
                for i = #(s.moments or {}), 1, -1 do
                    if tostring(s.moments[i].text):find("^Started holding a grudge") then table.remove(s.moments, i) end
                end
            end
        end
    end
end

local function Stats(name)
    local db = DB()
    if db and db.pets then DropOldGrudges(db.pets) end
    name = name or Str(UnitName("pet")) or lastPet
    if not db or not name then return nil end
    db.pets = db.pets or {}
    local char = CharKey()
    db.pets[char] = db.pets[char] or {}
    local s = db.pets[char][name]
    if not s then
        s = { since = time(), fights = 0, kills = 0, deaths = 0, feeds = 0, revives = 0, bosses = 0,
              zones = {}, killTypes = {}, foes = {}, milestones = {} }
        db.pets[char][name] = s
        s.moments = { { t = s.since, icon = "m_pawheart", text = "Started adventuring with you" } }
        s.gender = math.random() < 0.5 and "male" or "female"
    end
    if name == Str(UnitName("pet")) then
        s.family = Str(UnitCreatureFamily("pet")) or s.family
        s.level = SafeNumber(UnitLevel("pet")) or s.level
    end
    return s
end

local Moment -- defined below

-- Personality: picked once per pet, weighted by family (see Pawnder_Personality.lua)
local PERS = NS.PERSONALITY
local function RollPersonality()
    if not PERS then return nil end
    local f = Lines.FamilyData and Lines.FamilyData()
    local fam = Str(UnitCreatureFamily("pet"))
    local fkey = fam and fam:lower():gsub("[%s%-']", "")
    local w = (fkey and PERS.weights[fkey]) or (f and PERS.weights[f.type]) or PERS.weights.beast
    local total = 0
    for _, n in pairs(w) do total = total + n end
    local r = math.random() * total
    for _, key in ipairs(PERS.order) do
        if w[key] then r = r - w[key]; if r <= 0 then return key end end
    end
    return PERS.order[1]
end
local function Personality(s)
    s = s or (UnitExists("pet") and Stats())
    if not s or not PERS then return nil end
    if not s.personality and UnitExists("pet") and Str(UnitCreatureFamily("pet")) and s == Stats() then
        s.personality = RollPersonality()
    end
    return s.personality and PERS.traits[s.personality], s.personality
end
hooks.personality = function() return (Personality()) end
-- he or she (each pet gets one when Pawnder meets it; /pawnder cheat gender to change)
hooks.petGender = function()
    local s = UnitExists("pet") and Stats()
    if not s then return "none" end
    if not s.gender then s.gender = math.random() < 0.5 and "male" or "female" end
    return s.gender
end

-- Quirks: two per pet, rolled with its personality (see Pawnder_Personality.lua)
local function Quirks(s)
    s = s or (UnitExists("pet") and Stats())
    if not s or not PERS or not PERS.quirks then return {} end
    if not s.quirks and s.personality then
        local picked, pool = {}, {}
        for _, k in ipairs(PERS.quirkOrder) do pool[#pool + 1] = k end
        while #picked < 2 and #pool > 0 do
            local k = table.remove(pool, math.random(#pool))
            local ok = true
            for _, p2 in ipairs(picked) do
                if PERS.quirks[k].avoid == p2 or PERS.quirks[p2].avoid == k then ok = false end
            end
            if ok then picked[#picked + 1] = k end
        end
        s.quirks, s.quirksShown = picked, 0
    end
    local out = {}
    for i, k in ipairs(s.quirks or {}) do
        if PERS.quirks[k] then out[#out + 1] = { key = k, q = PERS.quirks[k], shown = i <= (s.quirksShown or 0) } end
    end
    return out
end

-- Daily mood: a fresh one each day, nudged by its personality
local function Mood(s)
    s = s or (UnitExists("pet") and Stats())
    if not s or not PERS or not PERS.moods or not s.personality then return nil end
    local today = date("%Y-%m-%d")
    if not s.mood or s.mood.day ~= today then
        local w = PERS.moodWeights[s.personality] or PERS.moodWeights.default
        local total = 0
        for _, n in pairs(w) do total = total + n end
        local r, pick = math.random() * total, nil
        for k, n in pairs(w) do r = r - n; if not pick and r <= 0 then pick = k end end
        s.mood = { day = today, key = pick or "bright" }
    end
    return PERS.moods[s.mood.key], s.mood.key
end
hooks.moodChatter = function() local m = Mood(); return m and m.chatter end

local function GrudgeAt(s)
    local t = PERS and s and s.personality and PERS.traits[s.personality]
    return t and t.grudgeAt or 3
end
-- who it holds a grudge against, by name
local function Grudges(s)
    local g = {}
    for who, n in pairs(s.foes or {}) do if n >= GrudgeAt(s) then g[#g + 1] = who end end
    table.sort(g)
    return g
end
hooks.favAsk = function()
    local _, k = Personality()
    return k == "foodie" and 0.75 or 0.4
end
-- the personality's voice on everyone's lines (see Pawnder_Personality.lua)
hooks.voice = function(text)
    local trait = Personality()
    local v = trait and trait.voice
    if not v or type(text) ~= "string" then return text end
    if v.skip and text:lower():find(v.skip, 1, true) then return text end
    if text:find("^%*.+%*$") then
        if v.tags and math.random() < 0.3 then
            local tag = Pick(v.tags)
            local inner = text:sub(2, -2)
            local body, punct = inner:match("^(.-)([%.!?]*)$")
            if body and body ~= "" and not body:find(",[^,]*$") and not body:find("[%.!?] ") then
                return "*" .. body .. tag .. (punct ~= "" and punct or "") .. "*"
            end
        end
    elseif math.random() < 0.25 then
        if v.pre then text = v.pre .. " " .. text end
        if v.post == "!" then text = text:gsub("%.$", "!")
        elseif v.post then text = text .. v.post end
    end
    return text
end
hooks.personalityName = function()
    local t = Personality()
    local s = t and Stats()
    return t and s and s.revealed and t.name or nil
end

-- It's the pet's own: rolled when Pawnder meets it, felt in its lines right
-- away, but only named once you've spent some time together (90 minutes
-- with it out). Pets Pawnder already knew well are revealed straight away.
local REVEAL_MINUTES = 90
local QUIRK_MINUTES = { 240, 600 }
local function CheckQuirkReveal(s)
    if not s or not s.revealed or not s.quirks then return end
    s.quirksShown = s.quirksShown or 0
    local i = s.quirksShown + 1
    local key = s.quirks[i]
    if not key or (s.together or 0) < QUIRK_MINUTES[i] then return end
    s.quirksShown = i
    local q = PERS.quirks[key]
    if not q then return end
    local name = Str(UnitName("pet")) or lastPet or "Your pet"
    A.Print(("You've noticed something about %s: %s. %s"):format(name, q.name:lower(), q.blurb))
    Moment(s, "m_magnify", "Quirk: " .. q.name)
end

local function CheckReveal(s)
    if not s then return end
    if s.revealed then return CheckQuirkReveal(s) end
    if not s.personality then return end
    s.together = s.together or 0
    local known = (s.fights or 0) >= 50 or (time() - (s.since or time())) > 86400
    if s.together < REVEAL_MINUTES and not known then return end
    s.revealed = true
    local t = PERS and PERS.traits[s.personality]
    if not t then return end
    local name = Str(UnitName("pet")) or lastPet or "Your pet"
    A.Print(("After some time together, you can tell: %s is a %s. %s"):format(name, t.name, t.blurb))
    Moment(s, "m_sparkleheart", "Showed its true colours: " .. t.name)
end

-- a line for the overview's "Recent moments"
Moment = function(s, icon, text)
    if not s then return end
    s.moments = s.moments or {}
    table.insert(s.moments, 1, { t = time(), icon = icon, text = text })
    for i = #s.moments, 13, -1 do s.moments[i] = nil end
    if hooks.overviewChanged then pcall(hooks.overviewChanged) end
end

local function Top(t)
    local best, n = nil, 0
    for k, v in pairs(t or {}) do if v > n then best, n = k, v end end
    return best, n
end

local function StatsLines()
    local s = Stats()
    local name = Str(UnitName("pet")) or lastPet
    if not s or not name then return { "No pet out." } end
    local out = {}
    out[#out + 1] = ("%s%s, with you since %s."):format(name, s.family and (" the " .. s.family) or "",
        date("%b %d, %Y", s.since))
    if s.tamedZone then
        out[#out + 1] = "Tamed in " .. (s.tamedSub and (s.tamedSub .. ", ") or "") .. s.tamedZone
            .. (s.wildName and s.wildName ~= name and (", where it was a wild " .. s.wildName) or "") .. "."
    end
    local trait = Personality(s)
    local shownQ = {}
    for _, e in ipairs(Quirks(s)) do if e.shown then shownQ[#shownQ + 1] = e.q.name end end
    if #shownQ > 0 then out[#out + 1] = "Quirks: " .. table.concat(shownQ, ", ") .. "." end
    local mood = s.personality and Mood(s)
    if mood and s.revealed then out[#out + 1] = "Today: " .. mood.name .. "." end
    if trait and s.revealed then out[#out + 1] = "Personality: " .. trait.name .. ". " .. trait.blurb
    elseif trait then out[#out + 1] = "Personality: still getting to know it." end
    local bond = hooks.bondLabel and hooks.bondLabel()
    if bond then
        local lvl = SafeNumber((A.PetLoyalty and A.PetLoyalty()))
        out[#out + 1] = "Bond: " .. bond .. (lvl and (" (loyalty " .. lvl .. ")") or "") .. "."
    end
    local function N(n, one, many) return n .. " " .. (n == 1 and one or many) end
    out[#out + 1] = N(s.fights, "fight", "fights") .. ", " .. N(s.kills, "kill", "kills") .. ", " .. N(s.bosses, "boss", "bosses") .. "."
    out[#out + 1] = ("Fed %s. Died %s, revived %s."):format(N(s.feeds, "time", "times"), N(s.deaths, "time", "times"),
        N(s.revives, "time", "times"))
    local zones = 0
    for _ in pairs(s.zones) do zones = zones + 1 end
    local fav = Top(s.zones)
    out[#out + 1] = ("%d %s explored%s."):format(zones, zones == 1 and "place" or "places", fav and (", favourite: " .. fav) or "")
    if s.favFood then
        out[#out + 1] = ("Favourite food: %s (eaten %d times)."):format(s.favFood, s.foods and s.foods[s.favFood] or 0)
    end
    local fr, labels = {}, {}
    if hooks.topFriends then fr, labels = hooks.topFriends(s, 3) end
    if #fr > 0 then
        local names = {}
        for _, e in ipairs(fr) do names[#names + 1] = e.who .. " (" .. labels[e.tier]:lower() .. ")" end
        out[#out + 1] = "Friends: " .. table.concat(names, ", ") .. "."
    end
    local prey, n = Top(s.killTypes)
    if prey then out[#out + 1] = ("Hunts %s most (%d)."):format(Plural(prey), n) end
    local g = Grudges(s)
    if #g > 0 then out[#out + 1] = "Holds a grudge against " .. table.concat(g, ", ") .. "." end
    return out
end

---------------------------------------------------------------------------
-- Bond comes straight from the pet's loyalty level:
-- 1-2 wary, 3-4 friendly, 5-6 devoted. No loyalty reading, no bond.
---------------------------------------------------------------------------
local BOND_RANK = { wary = 1, friendly = 2, devoted = 3 }
local BOND_LABEL = { wary = "Wary", friendly = "Friendly", devoted = "Devoted" }
local function Bond()
    if not UnitExists("pet") then return nil end
    local lvl = SafeNumber((A.PetLoyalty and A.PetLoyalty()))
    if not lvl then return nil end
    return (lvl <= 2 and "wary") or (lvl >= 5 and "devoted") or "friendly"
end
hooks.bond = Bond
hooks.bondLabel = function() local b = Bond(); return b and BOND_LABEL[b] end
local BOND_CHANCE = { wary = 0.75, friendly = 1, devoted = 1.2 }

---------------------------------------------------------------------------
-- Saying things
---------------------------------------------------------------------------
local lastEv, lastAny = {}, 0

local function InInstance()
    local inInst = IsInInstance and IsInInstance()
    return Bool(inInst)
end

local function PetType()
    local fam = Lines.FamilyData and Lines.FamilyData()
    return fam and fam.type, Str(UnitCreatureFamily("pet"))
end

-- One pool of everything that fits: general lines, plus lines for its kind,
-- family and bond (weighted a little higher), never the last few it said.
local recent = {}
local function PickLine(ev, key)
    local typ, fam = PetType()
    local fkey = fam and fam:lower():gsub("[%s%-']", "")
    local pool, weights = {}, {}
    local function Add(list, w)
        for _, l in ipairs(list or {}) do pool[#pool + 1] = l; weights[#weights + 1] = w end
    end
    local h = ev.hungry and A.PetHappiness()
    local trait = Personality()
    if h and h < 3 then
        Add(ev.hungry, 1)
        if trait and trait.events then Add(trait.events[key], 2) end
    else
        Add(ev.lines, 1)
        if typ and ev.types then Add(ev.types[typ], 2) end
        if fkey and ev.families then Add(ev.families[fkey], 3) end
        local bond = Bond()
        if bond and ev[bond] then Add(ev[bond], 2) end
        local trait = Personality()
        if trait and trait.events then Add(trait.events[key], 3) end
        for _, e in ipairs(Quirks()) do if e.q.events then Add(e.q.events[key], 4) end end
    end
    if #pool == 0 then return "" end
    -- skip what it said recently (keep at least two to choose from)
    local mem = recent[key] or {}
    local avoid = {}
    local keep = math.min(#mem, math.max(0, #pool - 2))
    for i = 1, keep do avoid[mem[i]] = true end
    local total = 0
    for i, l in ipairs(pool) do if avoid[l] then weights[i] = 0 end; total = total + weights[i] end
    local r, pick = math.random() * total, pool[#pool]
    for i, l in ipairs(pool) do
        r = r - weights[i]
        if weights[i] > 0 and r <= 0 then pick = l break end
    end
    table.insert(mem, 1, pick)
    for i = #mem, 6, -1 do mem[i] = nil end
    recent[key] = mem
    return pick
end

local function Fill(text, x, y)
    if x then text = text:gsub("%%x", (tostring(x):gsub("%%", "%%%%"))) end
    if y then text = text:gsub("%%y", (tostring(y):gsub("%%", "%%%%"))) end
    return Lines.Fill(text)
end

local function Show(key, text, ev)
    -- reactions to other people go by the Reactions setting, the rest by Chatter
    local id = ((ev and ev.group == "social") and "social:" or "event:") .. key
    if ev and ev.noPet and not UnitExists("pet") then
        if hooks.echo then pcall(hooks.echo, "chatter:" .. id, text, lastPet) end
        return
    end
    Think({ id = id, icon = Pick(ev and ev.icons or { "paw" }), lines = { text }, prio = (ev and ev.important) and 3 or 1,
            cd = 0, color = A.CHAT }, { force = ev and ev.important, follows = ev and ev.follows })
end

-- Speak up about key, if the settings and the dice allow it.
local function Say(key, ctx, force)
    local db, ev = DB(), E[key]
    if not db or not db.enabled or not ev then return false end
    if not force then
        if db.react and db.react[ev.group] == false then return false end
        if not ev.noPet and not A.HasLivePet() then return false end
        local now, p = GetTime(), PRESETS[db.talk] or PRESETS.normal
        if lastEv[key] and now - lastEv[key] < (ev.cd or 120) then return false end
        local inst = InInstance()
        if inst and db.dungeonTalk == "paused" and not ev.important then return false end
        if not ev.important and not ev.direct then
            local gap = p.gap * ((inst and db.dungeonTalk == "spaced") and 3 or 1) * ((IsResting and IsResting()) and 1.5 or 1)
            if now - lastAny < gap then return false end
        end
        local bm = (ev.group ~= "world" and BOND_CHANCE[Bond() or "friendly"]) or 1
        local trait = Personality()
        if trait and trait.chance and trait.chance[ev.group] then bm = bm * trait.chance[ev.group] end
        local _, tkey = Personality()
        if ev.traitChance and tkey and ev.traitChance[tkey] then bm = bm * ev.traitChance[tkey] end
        for _, e in ipairs(Quirks()) do
            local c = e.q.chance and (e.q.chance[key] or e.q.chance[ev.group])
            if c then bm = bm * c end
        end
        local mood = Mood()
        if mood and mood.talk and not ev.important and not ev.direct then bm = bm * mood.talk end
        if math.random() > math.min(1, (ev.chance or 1) * p.mult * bm) then return false end
    end
    lastEv[key], lastAny = GetTime(), GetTime()
    Show(key, Fill(PickLine(ev, key), ctx and ctx.x, ctx and ctx.y), ev)
    return true
end

-- when your hunter pet last said something (companions let it have the moment)
hooks.lastPetLine = function() return lastAny end

local storyBusy, lastStory = false, nil
local function TellStory(where, force)
    local db = DB()
    if not db or storyBusy then return false end
    if not force then
        if db.react and db.react.life == false then return false end
        local now, p = GetTime(), PRESETS[db.talk] or PRESETS.normal
        if InInstance() and db.dungeonTalk ~= "normal" then return false end
        if lastEv["story"] and now - lastEv["story"] < 420 / p.mult then return false end
        if now - lastAny < p.gap then return false end
        if math.random() > math.min(1, 0.5 * p.mult) then return false end
    end
    local pool = {}
    for _, st in ipairs(STORIES[where] or STORIES.camp) do pool[#pool + 1] = st end
    local typ = PetType()
    if typ and STORY_TYPES[typ] and STORY_TYPES[typ][where] then
        for _, st in ipairs(STORY_TYPES[typ][where]) do pool[#pool + 1] = st; pool[#pool + 1] = st end
    end
    local bond = Bond()
    local bs = bond and STORY_BOND[bond] and STORY_BOND[bond][where]
    if bs then for _, st in ipairs(bs) do pool[#pool + 1] = st; pool[#pool + 1] = st end end
    local trait = Personality()
    local ps = trait and trait.stories and trait.stories[where]
    if ps then for _, st in ipairs(ps) do for _ = 1, 3 do pool[#pool + 1] = st end end end
    for _, e in ipairs(Quirks()) do
        local qs = e.q.stories and e.q.stories[where]
        if qs then for _, st in ipairs(qs) do for _ = 1, 3 do pool[#pool + 1] = st end end end
    end
    local story = Pick(pool)
    for _ = 1, 4 do -- not the same story twice in a row
        if story ~= lastStory or #pool < 2 then break end
        story = Pick(pool)
    end
    lastStory = story
    lastEv["story"], lastAny = GetTime(), GetTime()
    storyBusy = true
    for i, line in ipairs(story) do
        C_Timer.After((i - 1) * 7, function()
            if i == #story then storyBusy = false end
            if not A.HasLivePet() or A.InCombat() then storyBusy = false; return end
            Think({ id = "event:story" .. i, icon = Pick({ "paw", "m_pawprints", "m_dots", "m_eye" }),
                    lines = { Fill(line) }, prio = 1, cd = 0, color = A.CHAT })
        end)
    end
    return true
end

-- pause idle bubble chatter in dungeons when asked to
hooks.quiet = function()
    local db = DB()
    return db and db.dungeonTalk == "paused" and InInstance()
end

---------------------------------------------------------------------------
-- Everyone mode: the game only lets addons post chat from a key press, so
-- action lines wait for your next key press or button and are dropped if they go stale.
---------------------------------------------------------------------------
local pubQueue, pubLast = {}, 0
local PUB_STALE, PUB_GAP, PUB_MAX = 20, 4, 3

local catcher = CreateFrame("Frame", "PawnderKeyCatcher", UIParent)
local catcherReady = false
catcher:Hide() -- (hidden until keys pass through it: after a /reload mid-fight it would swallow them all)
local function SetupCatcher()
    if catcherReady or InCombatLockdown() then return end
    -- keys still reach your bindings; we only peek at them
    if pcall(catcher.SetPropagateKeyboardInput, catcher, true) then catcherReady = true; catcher:Show() end
end
local function UpdateCatcher()
    local db = DB()
    SetupCatcher()
    if not catcherReady or InCombatLockdown() then return end
    pcall(catcher.EnableKeyboard, catcher, db and (db.chatChatter == "public" or db.chatReactions == "public") or false)
end
hooks.chatMode = UpdateCatcher
catcher:RegisterEvent("PLAYER_REGEN_ENABLED") -- (set up, or changed, during a fight: do it now)
catcher:SetScript("OnEvent", function() pcall(UpdateCatcher) end)

local function ChatLocked()
    if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown then
        local ok, locked = pcall(C_ChatInfo.InChatMessagingLockdown)
        if ok and locked then return true end
    end
    return InCombatLockdown()
end

-- send what's waiting; only ever called from something you just pressed
local function FlushPublic()
    -- other things that need a button press of yours (bringing your companion back)
    if hooks.onPress then pcall(hooks.onPress) end
    if #pubQueue == 0 then return end
    local now = GetTime()
    if now - pubLast < PUB_GAP or ChatLocked() then return end
    -- everything still fresh goes out together, in order (a reaction and the reply to it)
    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    local q = pubQueue
    pubQueue = {}
    for _, item in ipairs(q) do
        if now - item.t <= PUB_STALE and send then
            pcall(send, item.msg, "EMOTE")
            pubLast = now
        end
    end
end
hooks.flushPublic = FlushPublic
catcher:SetScript("OnKeyDown", FlushPublic)

-- Controllers don't send key presses to addons, so also go out on things a
-- controller does press: action bar buttons (abilities, mounts, food...)
-- and clicks in the world. Pawnder only listens after the click; it doesn't
-- change what the button does.
do
    local BARS = { "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton", "MultiBarRightButton",
                   "MultiBarLeftButton", "MultiBar5Button", "MultiBar6Button", "MultiBar7Button",
                   "PetActionButton", "StanceButton", "BonusActionButton" }
    local hooked = {}
    local function HookBars()
        for _, prefix in ipairs(BARS) do
            for i = 1, 12 do
                local b = _G[prefix .. i]
                if b and not hooked[b] and b.HookScript then
                    hooked[b] = true
                    pcall(b.HookScript, b, "OnClick", function() pcall(FlushPublic) end)
                end
            end
        end
    end
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_LOGIN")
    f:SetScript("OnEvent", function()
        HookBars()
        C_Timer.After(5, HookBars) -- bars some addons build late
        if WorldFrame and WorldFrame.HookScript then
            pcall(WorldFrame.HookScript, WorldFrame, "OnMouseDown", function() pcall(FlushPublic) end)
        end
    end)
end

-- returns true if the line was taken for sending
hooks.public = function(pet, action)
    local db = DB()
    if not db then return false end
    -- "Cletus 's Housecat wags its tail." (the game adds the space before 's)
    table.insert(pubQueue, { msg = "'s " .. pet .. " " .. action, t = GetTime() })
    while #pubQueue > PUB_MAX do table.remove(pubQueue, 1) end
    return true
end

---------------------------------------------------------------------------
-- Favourite food: develops from what you feed it. Each pet is born with a
-- slight taste for one kind of food it eats (those count a bit more), and
-- whatever scores highest, once it's had it a few times, is its favourite.
-- Favourites can change if you feed it something else for long enough.
---------------------------------------------------------------------------
local FAV_MIN = 5
local function Taste(s)
    if s.taste then return s.taste end
    local diets = A.Diets()
    if diets and #diets > 0 then s.taste = diets[math.random(#diets)] end
    return s.taste
end

hooks.favoriteFood = function()
    if not UnitExists("pet") then return nil end
    local s = Stats()
    return s and s.favFood
end

local function Fed(food)
    local s = Stats()
    if not s or not food then return end
    s.foods = s.foods or {}
    s.foodScore = s.foodScore or {}
    local first = not s.foods[food]
    s.foods[food] = (s.foods[food] or 0) + 1
    local kind = A.FoodType(food)
    s.foodScore[food] = (s.foodScore[food] or 0) + ((kind and kind == Taste(s)) and 1.5 or 1)
    local old = s.favFood
    local best, score = Top(s.foodScore)
    local t = PERS and s.personality and PERS.traits[s.personality]
    if best and score >= (t and t.favMin or FAV_MIN) and best ~= old and (not old or score > (s.foodScore[old] or 0) + 2) then
        s.favFood = best
        Moment(s, "m_sparkleheart", (old and "New favourite food: " or "Favourite food: ") .. best)
        C_Timer.After(3, function()
            Say("newfav", { x = best }, true)
            A.Print(("%s has a favourite food now: %s."):format(Str(UnitName("pet")) or "Your pet", best))
            A.UpdateMacros("macroFeed")
        end)
    end
    C_Timer.After(1, function()
        if s.favFood and food == s.favFood and old == s.favFood then Say("feedfav", { x = food })
        elseif first then Say("newfood", { x = food })
        elseif s.favFood and food ~= s.favFood then Say("feedother", { x = food, y = s.favFood }) end
    end)
end

---------------------------------------------------------------------------
-- Friends: other players who pet your pet. Kindness builds up a little
-- each day (so it takes a few visits to become friends), rudeness hurts.
---------------------------------------------------------------------------
local RUDE = { POKE = true, GLARE = true, TEASE = true, SLAP = true, BITE = true, ROAR = true, GROWL = true,
               CHICKEN = true, FART = true }
local NICE = { PET = 1, PAT = 1, HUG = 1.5, CUDDLE = 1.5, KISS = 1.5, LOVE = 1.5, SCRATCH = 1, TICKLE = 1, PRAISE = 1,
               THANK = 0.5, CONGRATULATE = 0.5, CHEER = 0.5, APPLAUD = 0.5, WAVE = 0.5, HELLO = 0.5, BOW = 0.5,
               SALUTE = 0.5, BEG = 0.5 }
local DAILY_MAX = 3
local FRIEND_TIERS = { { 25, "best", "Best friend" }, { 10, "friend", "Friend" }, { 3, "known", "Knows them" } }
local function FriendTier(f)
    if not f then return "stranger" end
    if f.score <= -3 then return "disliked" end
    for _, t in ipairs(FRIEND_TIERS) do if f.score >= t[1] then return t[2] end end
    return "stranger"
end
local TIER_LABEL = { best = "Best friend", friend = "Friend", known = "Knows them", stranger = "Met once", disliked = "Doesn't like them" }

local function Friend(s, who, create)
    s.friends = s.friends or {}
    local f = s.friends[who]
    if not f and create then
        f = { score = 0, count = 0, first = time() }
        s.friends[who] = f
    end
    return f
end

-- called by the gesture code: remember it, say how well it knows them
hooks.friend = function(who, token)
    who = Str(who)
    local s = Stats()
    if not who or not s then return "stranger", false end
    who = who:gsub("%-.*$", "") -- drop the realm
    local f = Friend(s, who, true)
    local before = FriendTier(f)
    local rude = RUDE[token] and true or false
    local today = date("%Y-%m-%d")
    if f.day ~= today then f.day, f.today = today, 0 end
    local t = PERS and s.personality and PERS.traits[s.personality]
    if rude then
        -- loyal personalities forgive friends more easily
        f.score = f.score - ((t and t.loyalFriends and (before == "friend" or before == "best")) and 1 or 2)
    elseif NICE[token] and f.today < DAILY_MAX then
        local gain = math.min(NICE[token] * (t and t.friendRate or 1), DAILY_MAX - f.today)
        f.score, f.today = f.score + gain, f.today + gain
    end
    f.count, f.last = f.count + 1, time()
    local after = FriendTier(f)
    if after ~= before then
        if after == "friend" then Moment(s, "m_twohearts", "Became friends with " .. who)
        elseif after == "best" then Moment(s, "m_sparkleheart", "Best friends with " .. who)
        elseif after == "disliked" then Moment(s, "m_anger", "Decided it doesn't like " .. who) end
        if after == "friend" or after == "best" or after == "disliked" then
            A.Print(("%s %s."):format(Str(UnitName("pet")) or "Your pet",
                after == "disliked" and ("doesn't like " .. who .. " anymore")
                or after == "best" and ("and " .. who .. " are best friends now")
                or ("considers " .. who .. " a friend now")))
        end
    end
    -- the reaction uses how it felt before this gesture, so a slap still stings
    return (after == "disliked" and "disliked") or before, rude
end

local function TopFriends(s, n)
    local list = {}
    for who, f in pairs(s.friends or {}) do
        local t = FriendTier(f)
        if t == "best" or t == "friend" or t == "known" then list[#list + 1] = { who = who, f = f, tier = t } end
    end
    table.sort(list, function(a, b) return a.f.score > b.f.score end)
    while #list > n do table.remove(list) end
    return list
end

hooks.topFriends = function(s, n) return TopFriends(s, n), TIER_LABEL end

-- someone it knows comes along: you target them or they join your group
local function MaybeGreet(who)
    who = Str(who)
    if not who or not A.HasLivePet() then return end
    who = who:gsub("%-.*$", "")
    local s = Stats()
    local f = s and s.friends and s.friends[who]
    if not f then return end
    f.seen = f.seen or 0
    if time() - f.seen < 600 then return end
    local t = FriendTier(f)
    if t == "friend" or t == "best" then f.seen = time(); Say("friendNear", { x = who })
    elseif t == "disliked" then f.seen = time(); Say("foeNear", { x = who }) end
end

-- Which food went into the pet? The cast names it on most clients; if not,
-- the bag item that went down by one right after Feed Pet.
local bagCounts, feeding, feedTarget = {}, nil, nil
local function CountBags()
    local GetNumSlots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
    local GetInfo = C_Container and C_Container.GetContainerItemInfo
    local GetLink = (C_Container and C_Container.GetContainerItemLink) or GetContainerItemLink
    local counts = {}
    if not GetNumSlots then return counts end
    for bag = 0, 4 do
        local ok, n = pcall(GetNumSlots, bag)
        for slot = 1, (ok and n or 0) do
            local name, count
            if GetInfo then
                local ok2, info = pcall(GetInfo, bag, slot)
                if ok2 and type(info) == "table" then
                    count = info.stackCount
                    name = info.hyperlink and info.hyperlink:match("%[(.-)%]")
                end
            end
            if not name and GetLink then
                local ok3, link = pcall(GetLink, bag, slot)
                name = ok3 and type(link) == "string" and link:match("%[(.-)%]") or nil
                if name and GetContainerItemInfo then
                    local ok4, _, c = pcall(GetContainerItemInfo, bag, slot)
                    count = ok4 and c or 1
                end
            end
            if name and A.FoodType(name) then counts[name] = (counts[name] or 0) + (count or 1) end
        end
    end
    return counts
end

local function FeedDone()
    if not feeding then return end
    feeding = nil
    local now = CountBags()
    local food = feedTarget
    if not food then
        for name, c in pairs(bagCounts) do
            if (now[name] or 0) < c then food = name; break end
        end
    end
    feedTarget = nil
    bagCounts = now
    if food then Fed(food) end
end

---------------------------------------------------------------------------
-- Watching the world
---------------------------------------------------------------------------
local ACTION_SPELLS = {
    ["Food"] = "eat", ["Drink"] = "drink", ["Refreshment"] = "eat",
    ["Fishing"] = "fish", ["Herb Gathering"] = "herb", ["Mining"] = "mine", ["Skinning"] = "skin",
    ["First Aid"] = "bandage", ["Hearthstone"] = "hearth", ["Scare Beast"] = "scare",
    ["Aspect of the Cheetah"] = "aspect", ["Aspect of the Pack"] = "aspect",
}

local st = { mounted = false, swimming = false, taxi = false, still = nil, moving = nil, hour = nil,
             fallStart = nil, petDead = false, playerDied = false, inFight = false, petGone = 0 }
local counted, partyDead = {}, {}
local lastZone, lastInstance

local function Remember(key, amount)
    local s = Stats()
    if s then s[key] = (s[key] or 0) + (amount or 1) end
    return s
end

local MILESTONES = { 100, 250, 500, 1000, 2500, 5000 }
local function CheckMilestone(s)
    for _, m in ipairs(MILESTONES) do
        if s.fights >= m and not s.milestones["f" .. m] then
            s.milestones["f" .. m] = true
            Moment(s, "m_star", m .. " fights together")
            Say("milestone", { x = m }, true)
            return
        end
    end
end

local function OnPetDied()
    local s = Remember("deaths")
    local killer, by -- (the gang or the enemy it'll remember; and how to say which one it was)
    for _, u in ipairs({ "pettarget", "target" }) do
        if not killer and UnitExists(u) and Bool(UnitCanAttack("player", u)) then
            killer, by = NS.foes.Who(u), NS.foes.The(u, "a")
        end
    end
    Moment(s, "ghost", by and ("Was killed by " .. by) or "Died in battle")
    if s and killer then
        s.foes = s.foes or {}
        s.foes[killer] = (s.foes[killer] or 0) + 1
        if s.foes[killer] == GrudgeAt(s) then
            Moment(s, "m_anger", "Holds a grudge against " .. killer)
            A.Print(("%s now holds a grudge against %s."):format(Str(UnitName("pet")) or lastPet or "Your pet", killer))
        end
    end
end

local function CheckTargetDeath()
    if not st.inFight or not UnitExists("target") then return end
    if not Bool(UnitIsDead("target")) or Bool(UnitIsPlayer("target")) then return end
    if not Bool(UnitCanAttack("player", "target")) then return end
    local guid = Str(UnitGUID("target"))
    if not guid or counted[guid] then return end
    counted[guid] = true
    local s = Remember("kills")
    local k = Kind("target")
    if s and k then s.killTypes[k] = (s.killTypes[k] or 0) + 1 end
end

local function QuirkMatch(field, name)
    if not name then return nil end
    local low = name:lower()
    for _, e in ipairs(Quirks()) do
        local w = e.q[field]
        if type(w) == "string" then w = { w } end
        for _, word in ipairs(type(w) == "table" and w or {}) do
            if low:find(word, 1, true) then return e.key end
        end
    end
end

local function OnTargetChanged()
    if not UnitExists("target") or not A.HasLivePet() then return end
    do
        local tname = Str(UnitName("target"))
        local qk = QuirkMatch("target", tname)
        if qk and not Bool(UnitIsDead("target")) and Say("quirk_" .. qk, { x = tname }) then return end
    end
    -- someone it holds a grudge against (another player too, if they're the one who did it)
    if Bool(UnitCanAttack("player", "target")) and not Bool(UnitIsDead("target")) then
        local s, who = Stats(), NS.foes.Who("target")
        if s and who and s.foes and (s.foes[who] or 0) >= GrudgeAt(s) and Say("grudge", { x = NS.foes.The("target") }) then return end
    end
    if Bool(UnitIsPlayer("target")) and not Bool(UnitIsUnit and UnitIsUnit("target", "player")) then
        MaybeGreet(UnitName("target"))
        return
    end
    local name = Str(UnitName("target"))
    if Bool(UnitIsDead("target")) then return end
    if Bool(UnitCanAttack("player", "target")) and not Bool(UnitIsPlayer("target")) then
        local c = Str(UnitClassification("target"))
        if c == "rare" or c == "rareelite" or c == "worldboss" then Say("rare", { x = name }) return end
    end
    if Str(UnitCreatureType("target")) == "Critter" and name then
        local qk = QuirkMatch("critter", name)
        if qk and Say("quirk_" .. qk, { x = name:lower() }) then return end
        Say("critter", { x = name:lower() })
        return
    end
    if UnitIsOtherPlayersPet and Bool(UnitIsOtherPlayersPet("target")) and name then
        if hooks.metPet then pcall(hooks.metPet, name, Str(UnitCreatureFamily("target"))) end
        Say("otherpet", { x = name })
    end
end

-- a line about the kind of place you've walked into, now and then (not every zone has one)
local lastBiome
local function CheckBiome()
    local Z = NS.zones
    if not Z or not A.HasLivePet() then return end
    local biome, place = Z.Biome()
    if biome == lastBiome then return end
    lastBiome = biome
    if not biome or biome == "city" then return end -- cities have the town lines already
    C_Timer.After(5, function() Say("biome_" .. biome, { x = place }) end)
end

local function OnZone()
    local zone = Str(GetRealZoneText and GetRealZoneText())
    if not zone or zone == "" or zone == lastZone then return end
    lastZone = zone
    local inst, kind = nil, nil
    if IsInInstance then
        local a, b = IsInInstance()
        inst, kind = Bool(a), Str(b)
    end
    if inst and zone ~= lastInstance then
        lastInstance = zone
        C_Timer.After(4, function() Say(kind == "raid" and "raid" or "dungeon", { x = zone }) end)
        local s = Stats()
        if s and A.HasLivePet() then
            s.instances = s.instances or {}
            if not s.instances[zone] then
                s.instances[zone] = true
                Moment(s, "alert", "Entered " .. zone .. " for the first time")
            end
        end
        return
    end
    if not inst then lastInstance = nil end
    local s = Stats()
    if s and A.HasLivePet() and not s.zones[zone] then
        s.zones[zone] = 0
        Moment(s, "m_pawprints", "Explored " .. zone)
        C_Timer.After(3, function() Say("newzone", { x = zone }) end)
        return
    end
    CheckBiome()
end

-- a year (or more) since Pawnder met this pet; and a month, quietly
local function CheckAnniversary(s)
    s = s or (UnitExists("pet") and Stats())
    if not s or not s.since or not A.HasLivePet() then return end
    local now, met = date("*t"), date("*t", s.since)
    local years = now.year - met.year
    if years >= 1 and now.month == met.month and now.day == met.day and s.annDone ~= now.year then
        s.annDone = now.year
        local name = Str(UnitName("pet")) or lastPet or "Your pet"
        local label = years == 1 and "one year" or (years .. " years")
        A.Print(("It's been %s since you and %s met."):format(label, name))
        Moment(s, "m_sparkleheart", "Together for " .. label)
        C_Timer.After(2, function() Say("anniversary", nil, true) end)
    end
    if not s.monthDone and time() - s.since >= 30 * 86400 then
        s.monthDone = true
        Moment(s, "m_twohearts", "One month together")
    end
end

local HOLIDAYS = { -- rough dates; servers may run them a little differently
    { "winterveil", 12, 15, 1, 2 }, { "hallowsend", 10, 18, 11, 1 },
    { "midsummer", 6, 21, 7, 5 }, { "love", 2, 7, 2, 20 },
}
local function CheckHoliday()
    local db = DB()
    if not db or not A.HasLivePet() then return end
    local t = date("*t")
    local today = date("%Y-%m-%d")
    db.holidaySeen = db.holidaySeen or {}
    if db.holidaySeen[CharKey()] == today then return end
    for _, h in ipairs(HOLIDAYS) do
        local v, a, b = t.month * 100 + t.day, h[2] * 100 + h[3], h[4] * 100 + h[5]
        local inside
        if a <= b then inside = v >= a and v <= b else inside = v >= a or v <= b end -- Winter Veil wraps the new year
        if inside then
            db.holidaySeen[CharKey()] = today
            Say(h[1])
            return
        end
    end
end

local function CheckAbsence()
    local db = DB()
    if not db then return end
    db.lastSeen = db.lastSeen or {}
    local last = db.lastSeen[CharKey()]
    db.lastSeen[CharKey()] = time()
    if last and time() - last > 3 * 86400 then
        C_Timer.After(5, function() Say("missed") end)
    end
end

local OTHER_EMOTES = {
    { " yawns", "yawn" }, { " dances", "dance" }, { " laughs", "laugh" }, { " bursts into song", "sing" },
    { " sings", "sing" }, { " giggles", "laugh" }, { " guffaws", "laugh" },
}

local ev = CreateFrame("Frame")
local EVENTS = {
    "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "PLAYER_UPDATE_RESTING",
    "UNIT_PET", "UNIT_HEALTH", "UNIT_FLAGS", "UNIT_LEVEL", "UNIT_SPELLCAST_SUCCEEDED",
    "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_TARGET_CHANGED", "PLAYER_DEAD",
    "ENCOUNTER_START", "ENCOUNTER_END", "PET_STABLE_SHOW", "TRAINER_SHOW", "MERCHANT_SHOW",
    "CHAT_MSG_TEXT_EMOTE", "CHAT_MSG_MONSTER_SAY", "CHAT_MSG_MONSTER_YELL", "CHAT_MSG_MONSTER_WHISPER",
    "CHAT_MSG_LOOT", "SCREENSHOT_SUCCEEDED", "UNIT_SPELLCAST_SENT", "BAG_UPDATE_DELAYED", "GROUP_ROSTER_UPDATE",
    "UNIT_NAME_UPDATE",
}
for _, e in ipairs(EVENTS) do pcall(ev.RegisterEvent, ev, e) end

local H = {}
-- a freshly tamed pet keeps its wild name until you name it: carry its memories over
function H.UNIT_NAME_UPDATE(unit)
    if unit ~= "pet" then return end
    local new = Str(UnitName("pet"))
    local db = DB()
    if not new or not lastPet or new == lastPet or not db or not db.pets then return end
    local char = db.pets[CharKey()]
    local old = char and char[lastPet]
    if old and not char[new] and (old.fights or 0) < 25 and time() - (old.since or 0) < 6 * 3600 then
        char[new], char[lastPet] = old, nil
        Moment(old, "m_sparkleheart", "Was named " .. new)
    end
    lastPet = new
end
local inGroup = {}
function H.GROUP_ROSTER_UPDATE()
    local now = {}
    local n = (GetNumGroupMembers and GetNumGroupMembers()) or 0
    local prefix = (IsInRaid and IsInRaid()) and "raid" or "party"
    for i = 1, n do
        local name = Str(UnitName(prefix .. i))
        if name then
            now[name] = true
            if not inGroup[name] then C_Timer.After(2, function() MaybeGreet(name) end) end
        end
    end
    inGroup = now
end
function H.UNIT_SPELLCAST_SENT(unit, target, _, spellID)
    if unit ~= "player" or A.SpellName(spellID) ~= "Feed Pet" then return end
    target = Str(target)
    feedTarget = target and target ~= "" and A.FoodType(target) and target or nil
end
function H.BAG_UPDATE_DELAYED()
    if feeding then pcall(FeedDone) else bagCounts = CountBags() end
end
function H.PLAYER_LOGIN()
    UpdateCatcher()
    C_Timer.After(10, function() CheckAbsence(); CheckHoliday() end)
end
function H.PLAYER_ENTERING_WORLD()
    UpdateCatcher()
    C_Timer.After(3, function() if not feeding then bagCounts = CountBags() end end)
    lastZone = nil
    C_Timer.After(2, OnZone)
end
H.ZONE_CHANGED_NEW_AREA = function() C_Timer.After(1, OnZone) end
H.ZONE_CHANGED = function() C_Timer.After(2, function() if not (IsInInstance and select(1, IsInInstance())) then CheckBiome() end end) end
function H.PLAYER_UPDATE_RESTING()
    if IsResting and IsResting() then Say("town") end
end
function H.UNIT_PET(unit)
    if unit ~= "player" then return end
    if UnitExists("pet") then
        local name = Str(UnitName("pet"))
        if name then lastPet = name; Stats(name) end
        local tm = st.taming
        if name and tm and GetTime() - tm.t < 90 then
            st.taming = nil
            local s = Stats(name)
            if s and not s.tamedZone then
                s.tamedZone, s.tamedSub, s.tamedAt, s.wildName = tm.zone, (tm.sub ~= "" and tm.sub ~= tm.zone) and tm.sub or nil, time(), tm.wild
                s.since = time()
                Moment(s, "m_pawprints", "Tamed in " .. (s.tamedSub and (s.tamedSub .. ", ") or "") .. (s.tamedZone or "the wild"))
            end
        end
        st.petDead = Bool(UnitIsDead("pet")) or false
        if st.playerDied and not st.petDead then
            st.playerDied = false
            C_Timer.After(2, function() Say("afterdeath") end)
        end
        C_Timer.After(5, CheckHoliday)
        C_Timer.After(6, function() CheckAnniversary() end)
    else
        local gone = GetTime()
        st.petGone = gone
        -- dismissed (not dead, not you dying, not flying, not zoning): say goodbye
        C_Timer.After(1.5, function()
            if st.petGone ~= gone or UnitExists("pet") or st.petDead or st.taxi then return end
            if Bool(UnitIsDeadOrGhost("player")) or Bool(UnitOnTaxi and UnitOnTaxi("player")) then return end
            if Bool(IsMounted and IsMounted()) then return end
            Say("dismiss")
        end)
    end
end
function H.UNIT_HEALTH(unit)
    if unit == "pet" then
        local dead = Bool(UnitIsDead("pet"))
        if dead == nil then return end
        if dead and not st.petDead then st.petDead = true; OnPetDied()
        elseif not dead and st.petDead then st.petDead = false end
    elseif unit == "target" then
        CheckTargetDeath()
    elseif type(unit) == "string" and unit:find("^party%d$") then
        local dead = Bool(UnitIsDeadOrGhost(unit))
        if dead == nil then return end
        local feign = UnitIsFeignDeath and Bool(UnitIsFeignDeath(unit))
        if dead and not partyDead[unit] and not feign then
            partyDead[unit] = true
            Say("partydeath", { x = Str(UnitName(unit)) or "their friend" })
        elseif not dead then partyDead[unit] = nil end
    end
end
H.UNIT_FLAGS = H.UNIT_HEALTH
function H.UNIT_LEVEL(unit)
    if unit ~= "pet" then return end
    local s = Stats()
    local lvl = SafeNumber(UnitLevel("pet"))
    if s and lvl then
        if s.level and lvl > s.level then Moment(s, "levelup", "Reached level " .. lvl) end
        s.level = lvl
    end
end
function H.UNIT_SPELLCAST_SUCCEEDED(unit, _, spellID)
    if unit ~= "player" then return end
    local name = A.SpellName(spellID)
    if not name then return end
    if name == "Tame Beast" then
        -- remember where, for when the new pet shows up
        st.taming = { t = GetTime(), zone = Str(GetRealZoneText and GetRealZoneText()),
                      sub = Str(GetSubZoneText and GetSubZoneText()), wild = UnitExists("target") and Str(UnitName("target")) or nil }
        return
    end
    if name == "Feed Pet" then
        Remember("feeds")
        feeding = GetTime()
        C_Timer.After(1.5, function() if feeding then pcall(FeedDone) end end)
        return
    end
    if name == "Revive Pet" then
        Remember("revives")
        C_Timer.After(1.5, function() if A.HasLivePet() then Say("revive") end end)
        return
    end
    local key = ACTION_SPELLS[name]
    if not key and name:find("Trap$") then key = "trap" end
    if not key and name:find("^Drink") then key = "drink" end
    if key == "fish" then st.fishedAt = GetTime() end
    if key then Say(key) end
end
function H.PLAYER_REGEN_DISABLED()
    st.inFight = A.HasLivePet() and true or false
end
function H.PLAYER_REGEN_ENABLED()
    UpdateCatcher()
    if st.inFight and A.HasLivePet() then
        local s = Remember("fights")
        if s then CheckMilestone(s) end
        if next(counted) then -- won something: collectors bring you a treasure
            for _, e in ipairs(Quirks()) do
                if e.q.afterFight then C_Timer.After(2, function() Say("quirk_" .. e.key .. "_fight") end) end
            end
        end
    end
    st.inFight = false
    wipe(counted)
end
H.PLAYER_TARGET_CHANGED = function() CheckTargetDeath(); OnTargetChanged() end
function H.PLAYER_DEAD() st.playerDied = true end
function H.ENCOUNTER_START(_, name) Say("boss", { x = Str(name) or "the boss" }) end
function H.ENCOUNTER_END(_, name, _, _, success)
    if success == 1 or success == true then
        local s = Remember("bosses")
        local boss = Str(name)
        if s and boss then
            s.bossSeen = s.bossSeen or {}
            if not s.bossSeen[boss] then s.bossSeen[boss] = true; Moment(s, "m_crown", "Helped defeat " .. boss) end
        end
        Say("bossdown", { x = boss or "boss" })
    end
end
H.PET_STABLE_SHOW = function() Say("stable") end
H.TRAINER_SHOW = function() Say("trainer") end
H.MERCHANT_SHOW = function() Say("merchant") end
H.SCREENSHOT_SUCCEEDED = function() Say("pose") end
function H.CHAT_MSG_TEXT_EMOTE(text)
    text = Str(text)
    if not text or text:find("^You ") then return end
    local pet = Str(UnitName("pet"))
    if pet and text:find(pet, 1, true) then return end -- aimed at the pet: gestures handle it
    if text:find(" at you") or text:find(" you%.") then return end
    for _, e in ipairs(OTHER_EMOTES) do
        local at = text:find(e[1], 1, true)
        if at and at > 1 then Say(e[2], { x = text:sub(1, at - 1) }) return end -- the whole name, first and last
    end
end
local function NpcSays(text, npc)
    text = Str(text)
    local pet = Str(UnitName("pet"))
    if not text or not pet or #pet < 3 then return end
    local safe = pet:gsub("%W", "%%%0")
    if text:find("%f[%w]" .. safe .. "%f[%W]") then Say("named", { x = Str(npc) or "someone" }) end
end
H.CHAT_MSG_MONSTER_SAY, H.CHAT_MSG_MONSTER_YELL, H.CHAT_MSG_MONSTER_WHISPER = NpcSays, NpcSays, NpcSays
function H.CHAT_MSG_LOOT(text)
    text = Str(text)
    if not text or not text:find("^You ") then return end
    -- a catch: loot shortly after casting a line
    if st.fishedAt and GetTime() - st.fishedAt < 35 then
        local item = text:match("%[(.-)%]")
        if item then
            st.fishedAt = nil
            C_Timer.After(0.5, function() Say("catch", { x = item }) end)
        end
    end
    if text:find("|cffa335ee", 1, true) or text:find("|cffff8000", 1, true) then Say("epic") end
end

ev:SetScript("OnEvent", function(_, e, ...)
    if not DB() then return end
    -- not a hunter: no pet of its own to think about (warlock demons, ghouls and
    -- water elementals aren't Pawnder pets). Only the public-chat helper runs.
    if not NS.isHunter() then
        if e == "PLAYER_LOGIN" or e == "PLAYER_ENTERING_WORLD" then pcall(UpdateCatcher) end
        return
    end
    local fn = H[e]
    if fn then pcall(fn, ...) end
end)

-- the little things: mounting, falling, swimming, flying, stories, night and day
local acc, minuteAcc = 0, 0
ev:SetScript("OnUpdate", function(_, elapsed)
    if not NS.isHunter() then return end
    acc = acc + elapsed
    if acc < 0.5 then return end
    local dt = acc
    acc = 0
    if not DB() then return end
    local now = GetTime()

    local taxi = Bool(UnitOnTaxi and UnitOnTaxi("player")) or false
    if st.taxi and not taxi then C_Timer.After(5, function() Say("landed") end) end
    st.taxi = taxi
    if not A.HasLivePet() then st.still, st.moving, st.fallStart = nil, nil, nil return end

    local mounted = Bool(IsMounted and IsMounted()) or false
    if mounted and not st.mounted then Say("mount") end
    st.mounted = mounted

    local swimming = Bool(IsSwimming and IsSwimming()) or false
    if swimming and not st.swimming then Say("swim") end
    st.swimming = swimming

    local falling = Bool(IsFalling and IsFalling())
    if falling then st.fallStart = st.fallStart or now
    elseif st.fallStart then
        if now - st.fallStart >= 1.6 and not swimming and not Bool(UnitIsDeadOrGhost("player")) then Say("fall") end
        st.fallStart = nil
    end

    -- stories when nothing's going on
    if not A.InCombat() and not taxi then
        local speed = SafeNumber((GetUnitSpeed("player"))) or 0
        if speed == 0 then
            st.moving = nil
            st.still = st.still or now
            if now - st.still > 45 then
                if TellStory((IsResting and IsResting()) and "town" or "camp") then st.still = now end
            end
        elseif not mounted then
            st.still = nil
            st.moving = st.moving or now
            if now - st.moving > 90 then TellStory("road"); st.moving = now end
        else
            st.still, st.moving = nil, nil
        end
    end

    -- once a minute: time spent in each place, dawn and dusk
    minuteAcc = minuteAcc + dt
    if minuteAcc >= 60 then
        minuteAcc = 0
        local s, zone = Stats(), lastZone
        if s and zone then s.zones[zone] = (s.zones[zone] or 0) + 1 end
        if s then s.together = (s.together or 0) + 1; Personality(s); Quirks(s); CheckReveal(s); CheckAnniversary(s) end
        local db = DB()
        if db then db.lastSeen = db.lastSeen or {}; db.lastSeen[CharKey()] = time() end
        local bond = Bond()
        if s and bond then
            if s.bond and s.bond ~= bond then
                local up = BOND_RANK[bond] > BOND_RANK[s.bond]
                Say(up and "bondup" or "bonddown", nil, true)
                Moment(s, up and "m_twohearts" or "m_heartdown", "Bond became " .. BOND_LABEL[bond]:lower())
                A.Print(("%s's bond with you: %s."):format(Str(UnitName("pet")) or "Your pet", BOND_LABEL[bond]))
            end
            s.bond = bond
        end
        local hour = GetGameTime and SafeNumber((GetGameTime()))
        if hour then
            if st.hour and st.hour < 6 and hour >= 6 then Say("dawn")
            elseif st.hour and st.hour < 21 and hour >= 21 then Say("night") end
            st.hour = hour
        end
    end
end)

---------------------------------------------------------------------------
-- Slash commands: /pawnder stats | talk | random
---------------------------------------------------------------------------
local function SetTalk(preset)
    local db = DB()
    if not db or not PRESETS[preset] then return end
    db.talk = preset
    db.chatterRate = PRESETS[preset].chatter
end

-- /pawnder cheat ...: poke at your pet's memory to try things out
local function Title(str) return (str:gsub("(%a)([%w']*)", function(a, b) return a:upper() .. b end)) end
local CHEATS_HELP = {
    "care <hunger> <fun> <energy> <love> - set the needs of the companion that's out (0-100)",
    "say <event> - make it react now (fish, catch, boss, newzone, critter, yawn, jealous...)",
    "story [camp|road|town] - tell a little story now",
    "random - do something now",
    "personality <name> - change its personality (sweetheart, goofball, sleepyhead, foodie, explorer, brave heart, shy bean, grump, diva, rascal)",
    "reveal - name its personality and both quirks now",
    "quirk <quirk> [quirk] - give it these quirks (cheat quirks lists them)",
    "mood <mood> - set today's mood (bright cozy silly grumpy restless clingy sleepy)",
    "together <minutes> - set its time together with you",
    "friend <first last> <score> - set how well it knows someone (3 knows, 10 friend, 25 best, -3 dislikes)",
    "favfood <food name> - set its favourite food",
    "set <fights|kills|bosses|feeds|deaths|revives> <number>",
    "anniversary - pretend today is the day you met, a year on",
    "tamed <place> - where you tamed it, if it was before Pawnder (e.g. tamed wetlands)",
    "gender <male|female|none> - he, she, or it",
    "forget - wipe everything Pawnder remembers about this pet",
}
local function Cheat(arg)
    local sub, rest = arg:match("^(%S*)%s*(.-)$")
    local s = UnitExists("pet") and Stats()
    if sub == "" or sub == "help" then
        A.Print("cheats (your pet must be out):")
        for _, l in ipairs(CHEATS_HELP) do print("  /pawnder cheat " .. l) end
        return
    end
    if not s then A.Print("call your pet first.") return end
    local name = Str(UnitName("pet")) or "Your pet"
    if sub == "personality" then
        local arg = rest
        local want
        for _, k in ipairs(PERS.order) do
            local t = PERS.traits[k]
            if arg ~= "" and (k == arg or t.name:lower() == arg or t.name:lower():gsub("%s", "") == arg:gsub("%s", "")) then want = k end
        end
        if not want then
            local names = {}
            for _, k in ipairs(PERS.order) do names[#names + 1] = PERS.traits[k].name:lower() end
            A.Print("usage: /pawnder cheat personality <" .. table.concat(names, " | ") .. ">")
            return
        end
        s.personality, s.revealed = want, true
        A.Print(("%s is a %s."):format(Str(UnitName("pet")) or "Your pet", PERS.traits[want].name))
    elseif sub == "random" then
        TellStory((IsResting and IsResting()) and "town" or "camp", true)
    elseif sub == "say" then
        if not E[rest] then
            local keys = {}
            for k in pairs(E) do keys[#keys + 1] = k end
            table.sort(keys)
            A.Print("events: " .. table.concat(keys, ", "))
            return
        end
        Say(rest, { x = "the thing", y = "the other thing" }, true)
    elseif sub == "story" then
        TellStory(rest ~= "" and rest or "camp", true)
    elseif sub == "reveal" then
        s.together = math.max(s.together or 0, 600)
        Quirks(s)
        CheckReveal(s); CheckReveal(s); CheckReveal(s)
    elseif sub == "quirk" or sub == "quirks" then
        local want = {}
        for k in rest:gmatch("%S+") do if PERS.quirks[k] then want[#want + 1] = k end end
        if #want == 0 then A.Print("quirks: " .. table.concat(PERS.quirkOrder, ", ")) return end
        s.quirks, s.quirksShown = want, #want
        A.Print(name .. "'s quirks: " .. table.concat(want, ", ") .. ".")
    elseif sub == "mood" then
        if not PERS.moods[rest] then A.Print("moods: bright cozy silly grumpy restless clingy sleepy") return end
        s.mood = { day = date("%Y-%m-%d"), key = rest }
        A.Print(name .. " is feeling " .. PERS.moods[rest].name:lower() .. " today.")
    elseif sub == "together" then
        s.together = tonumber(rest) or 0
        A.Print(("%s: %d minutes together."):format(name, s.together))
        CheckReveal(s)
    elseif sub == "friend" then
        local who, score = rest:match("^(.-)%s+(%-?[%d%.]+)$") -- names can be first and last
        if not who or who == "" then A.Print("usage: /pawnder cheat friend <first last> <score>") return end
        who = Title(who)
        s.friends = s.friends or {}
        s.friends[who] = s.friends[who] or { score = 0, count = 0, first = time() }
        s.friends[who].score = tonumber(score)
        A.Print(("%s and %s: %s."):format(name, who, score))
    elseif sub == "favfood" then
        if rest == "" then s.favFood = nil; A.Print(name .. " has no favourite food now.") return end
        local food = Title(rest)
        for k in pairs(s.foods or {}) do if k:lower() == rest then food = k end end
        s.favFood = food
        A.Print(name .. "'s favourite food: " .. food .. ".")
    elseif sub == "set" then
        local stat, n = rest:match("^(%a+)%s+(%d+)$")
        local OK = { fights = true, kills = true, bosses = true, feeds = true, deaths = true, revives = true }
        if not stat or not OK[stat] then A.Print("usage: /pawnder cheat set <fights|kills|bosses|feeds|deaths|revives> <number>") return end
        s[stat] = tonumber(n)
        A.Print(("%s: %s = %s."):format(name, stat, n))
    elseif sub == "gender" then
        if rest ~= "male" and rest ~= "female" and rest ~= "none" then A.Print("usage: /pawnder cheat gender male | female | none") return end
        s.gender = rest
        A.Print(name .. " is " .. (rest == "none" and "an it" or rest) .. " now.")
    elseif sub == "tamed" then
        if rest == "" then A.Print("usage: /pawnder cheat tamed <place>") return end
        local zone, subz = rest:match("^(.-)%s*,%s*(.+)$")
        if zone then s.tamedZone, s.tamedSub = Title(subz), Title(zone) else s.tamedZone, s.tamedSub = Title(rest), nil end
        A.Print(name .. " was tamed in " .. (s.tamedSub and (s.tamedSub .. ", ") or "") .. s.tamedZone .. ".")
    elseif sub == "anniversary" then
        s.since = time() - 365 * 86400
        s.annDone = nil
        CheckAnniversary(s)
    elseif sub == "forget" then
        local db = DB()
        db.pets[CharKey()][name] = nil
        A.Print("Pawnder has forgotten everything about " .. name .. ". It starts fresh now.")
    else
        A.Print("unknown cheat. /pawnder cheat help")
        return
    end
    if hooks.overviewChanged then hooks.overviewChanged() end
end

hooks.slash = function(cmd, arg)
    if cmd == "cheat" then Cheat(arg) return true end
    if cmd == "stats" then
        A.Print("your pet's story:")
        for _, l in ipairs(StatsLines()) do print("  " .. l) end
        return true
    elseif cmd == "talk" and PRESETS[arg] then
        SetTalk(arg)
        A.Print("your pet is now " .. PRESETS[arg].label:lower() .. ".")
        return true
    elseif cmd == "pet" or cmd == "overview" then
        if hooks.openOverview then hooks.openOverview() end
        return true
    end
end

---------------------------------------------------------------------------
-- Settings: Options > AddOns > Pawnder > Personality
---------------------------------------------------------------------------
local function BuildPersonality(container)
    local page = CreateFrame("Frame", nil, container)
    page:SetAllPoints(container)
    page:Hide()
    local refresh = {}
    local function OnRefresh(fn) refresh[#refresh + 1] = fn end
    local function RefreshAll() for _, fn in ipairs(refresh) do pcall(fn) end end
    page:SetScript("OnShow", RefreshAll)

    local function Label(text, template, x, y, w)
        local fs = page:CreateFontString(nil, "ARTWORK", template or "GameFontHighlight")
        fs:SetPoint("TOPLEFT", x, y)
        fs:SetJustifyH("LEFT")
        if w then fs:SetWidth(w) end
        fs:SetText(text)
        return fs
    end
    local function Section(text, x, y)
        local h = Label(text, "GameFontNormalLarge", x, y)
        if NS.uiFont and h then NS.uiFont(h, 16, NS.ui and NS.ui.label) end -- (the window's look: Fredoka, lavender)
        local line = page:CreateTexture(nil, "ARTWORK")
        local ec = NS.ui and NS.ui.edgeHi
        if ec then line:SetColorTexture(ec[1], ec[2], ec[3], 1) else line:SetColorTexture(1, 0.82, 0, 0.35) end
        line:SetPoint("TOPLEFT", x, y - 22)
        line:SetSize(300, 1)
    end
    local function Tip(owner, title, text)
        owner:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(title, 1, 1, 1)
            GameTooltip:AddLine(text, nil, nil, nil, true); GameTooltip:Show()
        end)
        owner:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    local function Radio(text, x, y, get, set, tip)
        local ok, rb = pcall(CreateFrame, "CheckButton", nil, page, "UIRadioButtonTemplate")
        if not ok then rb = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate") end
        rb:SetSize(20, 20)
        rb:SetPoint("TOPLEFT", x, y)
        local fs = page:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        fs:SetPoint("LEFT", rb, "RIGHT", 4, 0)
        fs:SetText(text)
        rb:SetScript("OnClick", function() set(); RefreshAll() end)
        if tip then Tip(rb, text, tip) end
        OnRefresh(function() rb:SetChecked(get()) end)
    end
    local function Check(text, x, y, get, set, tip)
        local cb = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
        cb:SetSize(24, 24)
        cb:SetPoint("TOPLEFT", x, y)
        local fs = cb.Text or cb.text
        if type(fs) ~= "table" then fs = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlight"); fs:SetPoint("LEFT", cb, "RIGHT", 2, 0) end
        fs:SetFontObject("GameFontHighlight")
        fs:SetText(text)
        cb:SetScript("OnClick", function(self) set(self:GetChecked() and true or false); RefreshAll() end)
        if tip then Tip(cb, text, tip) end
        OnRefresh(function() cb:SetChecked(get()) end)
    end

    local db = DB
    local hunter = NS.isHunter()
    Label("Personality", "GameFontNormalHuge", 16, -16)
    Label(hunter and "What your pet and companions notice, how often they speak up, and who sees it."
        or "What your companions notice, how often they speak up, and who sees it.", "GameFontHighlight", 16, -44)

    local L, R = 16, 340
    -- chat ------------------------------------------------------------------
    Section(hunter and "Where your pets speak" or "Where your companions speak", L, -80)
    local MODES = {
        { "off", "Pet frame", "Thought bubbles on the pet frame only. Nothing in chat." },
        { "self", "Personal", "Bubbles, plus the pet's actions in your chat like a creature emote. Only you see them." },
        { "public", "Public", "The pet's actions go out as your emote, so players nearby see them. The game only lets addons post right after you press something, so each one waits for your next key press, action button (controller too) or click, and is dropped if it's too old. Never in combat." },
    }
    local function ChatRow(field, y, noPublic)
        for i, m in ipairs(MODES) do
          if not (noPublic and m[1] == "public") then
            Radio(m[2], L + 4 + (i - 1) * 100, y, function() return db()[field] == m[1] end,
                function() db()[field] = m[1]; UpdateCatcher() end,
                (not hunter and m[1] == "off") and "Only in their scene, the Companion Frame and Pawboy. Nothing in chat." or m[3])
          end
        end
    end
    if hunter then
        Label("Its own chatter", "GameFontNormal", L, -108)
        Label("things it notices, little stories, its life", "GameFontDisableSmall", L + 112, -110, 200)
        ChatRow("chatChatter", -126)
    else -- companions' own thoughts are care reminders: never public
        Label("Their thoughts", "GameFontNormal", L, -108)
        Label("little thoughts and care reminders, only for you", "GameFontDisableSmall", L + 100, -110, 210)
        ChatRow("chatChatter", -126, true)
    end
    Label("Reactions to people", "GameFontNormal", L, -158)
    Label("/pet, /hug, /kiss, other players and pets", "GameFontDisableSmall", L + 136, -160, 180)
    ChatRow("chatReactions", -176)
    -- (the example uses your own name and your pet's, as the emote would read)
    local me = UnitName and UnitName("player") or "You"
    local petName = (UnitName and UnitName("pet")) or "your pet"
    Label(hunter and ('Public: players nearby see "%s \'s %s wags its tail."'):format(me or "You", petName)
        or "Public: players nearby see your companion's reactions as your emote.", "GameFontDisableSmall", L, -206, 310)

    -- how often ---------------------------------------------------------------
    Section("How often", L, -236)
    local order = { "quiet", "calm", "normal", "chatty" }
    for i, key in ipairs(order) do
        Radio(PRESETS[key].label, L + 4 + ((i - 1) % 2) * 140, -264 - math.floor((i - 1) / 2) * 24,
            function() return db().talk == key end, function() SetTalk(key) end)
    end
    Label("In dungeons and raids:", "GameFontHighlight", L, -320)
    local dmodes = { { "paused", "Paused" }, { "spaced", "Spaced out" }, { "normal", "Normal" } }
    for i, m in ipairs(dmodes) do
        Radio(m[2], L + 4 + (i - 1) * 100, -342, function() return db().dungeonTalk == m[1] end,
            function() db().dungeonTalk = m[1] end,
            i == 1 and "Only big moments (arriving, bosses, deaths). No idle chatter." or nil)
    end

    -- reacts to ---------------------------------------------------------------
    Section("Reacts to", R, -80)
    local groups = {
        { "life", "Its own life", "Being dismissed, revived, flying, little stories on the road, at camp and in town. Also your companions' own little thoughts and care reminders." },
        { "actions", "What you do", "Eating, drinking, fishing, gathering, bandages, mounting, falls, swimming, traps, your hearthstone, stables, trainers, shiny loot, screenshots." },
        { "world", "The world", "New places, dungeons and raids, bosses, rares, critters, towns, dawn and nightfall, holidays." },
        { "social", "Other people", "Players nearby yawning, dancing, laughing or singing, NPCs saying its name, party members dying, other hunters' pets, your companion pet (and getting jealous when you fuss over it). Also other players fussing over your companion." },
        { "memory", "Its memories", "Grudges against the gang or enemy that keeps killing it, fight milestones, missing you after a few days away, noticing when your bond grows, and its favourite food." },
    }
    if not hunter then -- what applies to companions
        groups = {
            { "life", "Their own thoughts", "Little thoughts while they're out with you, and reminders when they need something." },
            { "social", "Other people", "Other players /pet, /hug or /dance at them, and become their fans." },
        }
    end
    for i, g in ipairs(groups) do
        Check(g[2], R, -106 - (i - 1) * 24, function() return db().react[g[1]] ~= false end,
            function(v) db().react[g[1]] = v end, g[3])
    end


    return page
end

---------------------------------------------------------------------------
-- Overview: Options > AddOns > Pawnder > Your Pet
---------------------------------------------------------------------------
local MEDIA = "Interface\\AddOns\\Pawnder\\Media\\"
local HAPPY = { "Unhappy", "Content", "Happy" }
local DIET_ICON = { meat = "vfood_meat", fish = "vfood_fish", bread = "vfood_bread", cheese = "vfood_cheese",
                    fruit = "vfood_fruit", fungus = "vfood_fungus" }

local function Minutes(m)
    if not m or m < 1 then return nil end
    if m < 60 then return m .. "m" end
    return ("%dh %dm"):format(math.floor(m / 60), m % 60)
end

local function BuildPetPage(container)
    local page = CreateFrame("Frame", nil, container)
    page:SetAllPoints(container)
    page:Hide()
    local viewName -- nil: the pet you have out
    local W, SCENE_H = 648, 172
    local Box = hooks.roundBox or function() end

    local function Text(parent, template, x, y, w, justify)
        local fs = parent:CreateFontString(nil, "ARTWORK", template)
        fs:SetPoint("TOPLEFT", x, y)
        if w then fs:SetWidth(w) end
        fs:SetJustifyH(justify or "LEFT")
        return fs
    end
    local function Card(x, y, w, h)
        if hooks.card then return hooks.card(page, x, y, w, h) end
        local f = CreateFrame("Frame", nil, page)
        f:SetPoint("TOPLEFT", x, y); f:SetSize(w, h)
        return f
    end

    -----------------------------------------------------------------------
    -- the scene: your pet in a painting of where you are
    -----------------------------------------------------------------------
    local sc = hooks.buildScene(page, 16, -12, W, SCENE_H)
    local plate = sc.plate
    local levelBadge = plate:CreateTexture(nil, "ARTWORK")
    levelBadge:SetTexture(MEDIA .. "level_badge")
    levelBadge:SetSize(24, 24)
    levelBadge:SetPoint("TOPLEFT", 10, -10)
    local levelText = plate:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    levelText:SetPoint("CENTER", levelBadge)
    local name = plate:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    if NS.uiFont then NS.uiFont(name, 19) end
    name:SetPoint("LEFT", levelBadge, "RIGHT", 6, 0)
    name:SetWordWrap(false)
    name:SetJustifyH("LEFT")
    -- just the symbol, as tall as the name's letters
    local gender = plate:CreateTexture(nil, "ARTWORK")
    gender:SetPoint("LEFT", name, "RIGHT", 4, 0)
    local who = Text(plate, "GameFontHighlightSmall", 12, -40, 188)
    who:SetWordWrap(false)
    local whereLine = Text(plate, "GameFontHighlightSmall", 12, -55, 188)
    whereLine:SetWordWrap(false)
    whereLine:SetTextColor(0.62, 0.55, 0.64)
    local hearts = {}
    for i = 1, 3 do
        local h = plate:CreateTexture(nil, "ARTWORK")
        h:SetSize(14, 14)
        h:SetPoint("TOPLEFT", 10 + (i - 1) * 14, -71)
        h:SetTexture(MEDIA .. "m_heart")
        hearts[i] = h
    end
    local bondText = Text(plate, "GameFontHighlightSmall", 60, -72, 140)
    bondText:SetWordWrap(false)
    local loyalLine = Text(plate, "GameFontHighlightSmall", 12, -88, 188)
    loyalLine:SetWordWrap(false)
    -- its personality and first quirk, in little tags at the bottom (hover for more)
    local function Tag(r, g, b)
        local f = CreateFrame("Frame", nil, plate)
        f:SetSize(80, 18)
        Box(f, { r * 0.35, g * 0.3, b * 0.35, 0.95 }, { r, g, b, 1 }, 1, 9)
        f.text = f:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        if NS.uiFont then NS.uiFont(f.text, 11) end
        f.text:SetPoint("CENTER")
        f.text:SetTextColor(math.min(1, r + 0.15), math.min(1, g + 0.15), math.min(1, b + 0.15))
        f.Set = function(self, t)
            self.text:SetText(t)
            self:SetWidth(math.min(188, (self.text:GetStringWidth() or 40) + 16))
            self:SetShown(t ~= nil and t ~= "")
        end
        return f
    end
    -- personality on its own line, then its quirks (as many lines as they need, up to two)
    local chip = Tag(0.91, 0.75, 0.35)
    chip:SetPoint("TOPLEFT", 10, -106)
    local quirkTags = {}
    for i = 1, 5 do quirkTags[i] = Tag(0.72, 0.6, 0.95) end
    local function LayQuirks(names)
        for _, t in ipairs(quirkTags) do t:Set(nil) end
        local x, row = 10, 0
        for i, q in ipairs(names) do
            local t = quirkTags[i]
            if not t then break end
            t:Set(q)
            if x > 10 and x + t:GetWidth() > 200 then x, row = 10, row + 1 end
            -- out of room: say how many are left (the tooltip lists them all)
            if row > 1 then
                t:Set(nil)
                quirkTags[i - 1]:Set(("+%d more"):format(#names - i + 2))
                return
            end
            if i == #quirkTags and i < #names then t:Set(("+%d more"):format(#names - i + 1)) end
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", x, -128 - row * 22)
            x = x + t:GetWidth() + 5
        end
    end
    local tipLines = {}
    plate:EnableMouse(true)
    plate:SetScript("OnEnter", function(self)
        if #tipLines == 0 then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
        GameTooltip:SetText(tipLines[1], 1, 0.82, 0)
        for i = 2, #tipLines do GameTooltip:AddLine(tipLines[i], 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    plate:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- stance, in the corner while it's out
    local stance = CreateFrame("Frame", nil, sc.front)
    stance:SetPoint("BOTTOMRIGHT", -12, 12)
    stance:SetSize(130, 22)
    Box(stance, { 0.08, 0.05, 0.1, 0.85 }, { 0.41, 0.28, 0.52, 1 }, 1, 11)
    local stanceText = stance:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    stanceText:SetPoint("CENTER")
    local STANCE = { PET_MODE_PASSIVE = "Passive", PET_MODE_DEFENSIVE = "Defensive", PET_MODE_AGGRESSIVE = "Aggressive",
                     PET_MODE_ASSIST = "Assist" }
    local forget -- the window's Forget button lives in the corner when the pet isn't out
    page.PlaceForget = function(b)
        forget = b
        b:SetParent(sc.front)
        b:ClearAllPoints()
        b:SetPoint("BOTTOMRIGHT", -12, 12)
        b:SetFrameLevel((sc.front:GetFrameLevel() or 1) + 2)
    end

    -----------------------------------------------------------------------
    -- condition: four bars in a row, and what it eats
    -----------------------------------------------------------------------
    local cond = Card(16, -SCENE_H - 24, W, 64)
    if hooks.sectionTitle then hooks.sectionTitle(cond, "Condition", "medicine")
    else Text(cond, "GameFontNormal", 10, -8):SetText("Condition") end
    local dietIcons = {}
    for i = 1, 6 do
        local t = cond:CreateTexture(nil, "ARTWORK")
        t:SetSize(18, 18)
        t:SetPoint("TOPRIGHT", -10 - (6 - i) * 20, -5)
        dietIcons[i] = t
    end
    local eatsLabel = cond:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    local BAR_W = (W - 20 - 3 * 16) / 4
    local BARS = { { "health", "Health", { 0.44, 0.75, 0.37 } }, { "happy", "Happiness", { 0.88, 0.63, 0.29 } },
                   { "xp", "Experience", { 0.61, 0.48, 0.88 } }, { "loyalty", "Loyalty", { 0.91, 0.56, 0.69 } } }
    local bars = {}
    for i, def in ipairs(BARS) do
        local x = 10 + (i - 1) * (BAR_W + 16)
        local label = Text(cond, "GameFontHighlightSmall", x, -28)
        label:SetText(def[2])
        local word = Text(cond, "GameFontHighlightSmall", x, -28, BAR_W, "RIGHT")
        local bar
        if hooks.meter then
            bar = hooks.meter(cond, x, -42, BAR_W, def[3]) -- (in segments, like Pawboy's)
        else
            local bg = cond:CreateTexture(nil, "ARTWORK")
            bg:SetPoint("TOPLEFT", x, -42); bg:SetSize(BAR_W, 9); bg:SetColorTexture(0.1, 0.07, 0.05, 1)
            bar = CreateFrame("StatusBar", nil, cond)
            bar:SetPoint("TOPLEFT", bg); bar:SetSize(BAR_W, 9)
            bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8"); bar:SetStatusBarColor(unpack(def[3]))
        end
        bar:SetMinMaxValues(0, 100)
        bars[def[1]] = { bar = bar, word = word }
    end

    -----------------------------------------------------------------------
    -- stat tiles
    -----------------------------------------------------------------------
    local TILES = { { "fights", "Fights", "target" }, { "kills", "Kills", "trophy" }, { "bosses", "Bosses", "rosette" },
                    { "places", "Places", "map" }, { "feeds", "Meals", "meat" }, { "deaths", "Deaths", "think_grumpy" } }
    local TOP_TILES = -SCENE_H - 24 - 64 - 10
    local tiles = {}
    for i, def in ipairs(TILES) do
        local t = Card(16 + (i - 1) * 109, TOP_TILES, 103, 44)
        local ic = t:CreateTexture(nil, "ARTWORK")
        ic:SetSize(28, 28); ic:SetPoint("LEFT", 7, 0)
        local hasIcon = NS.PbIcon and NS.PbIcon(ic, def[3])
        if not hasIcon then ic:Hide() end
        local n = t:CreateFontString(nil, "ARTWORK", "GameFontHighlightLarge")
        if NS.uiFont then NS.uiFont(n, 18) end
        n:SetPoint("TOP", hasIcon and 16 or 0, -5)
        local l = t:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
        l:SetPoint("BOTTOM", hasIcon and 16 or 0, 6)
        l:SetText(def[2])
        tiles[def[1]] = n
    end

    -----------------------------------------------------------------------
    -- likes and dislikes, and its story: both cards to the bottom
    -----------------------------------------------------------------------
    local L, R, Wd = 16, 354, 310
    local TOPY = TOP_TILES - 44 - 12
    local CARD_H = 534 + TOPY - 12
    local likes, story = Card(L, TOPY, Wd, CARD_H), Card(R, TOPY, Wd, CARD_H)
    if hooks.sectionTitle then hooks.sectionTitle(likes, "Likes & dislikes", "think_love")
    else Text(likes, "GameFontNormal", 10, -8):SetText("Likes & dislikes") end
    local ROWS = { "tamed", "food", "place", "prey", "grudge", "friends", "today" }
    local rows = {}
    for i, key in ipairs(ROWS) do
        local y = -28 - (i - 1) * 21
        rows[key] = { k = Text(likes, "GameFontNormalSmall", 10, y, 120), v = Text(likes, "GameFontHighlightSmall", 112, y, Wd - 122, "RIGHT") }
        rows[key].v:SetWordWrap(false)
    end
    if hooks.sectionTitle then hooks.sectionTitle(story, "Recent moments", "book")
    else Text(story, "GameFontNormal", 10, -8):SetText("Recent moments") end
    local moments = {}
    for i = 1, 8 do
        local y = -28 - (i - 1) * 20
        moments[i] = { icon = story:CreateTexture(nil, "ARTWORK"), text = Text(story, "GameFontHighlightSmall", 34, y - 2, Wd - 96),
                       date = Text(story, "GameFontDisableSmall", Wd - 60, y - 2, 50, "RIGHT") }
        moments[i].icon:SetPoint("TOPLEFT", 10, y + 1)
        moments[i].icon:SetSize(18, 18)
        moments[i].text:SetWordWrap(false)
    end

    local function Short(list, n)
        if #list <= n then return table.concat(list, ", ") end
        local out = {}
        for i = 1, n do out[i] = list[i] end
        return table.concat(out, ", ") .. (" +%d"):format(#list - n)
    end

    local function Refresh()
        local db = DB()
        if not db then return end
        local current = Str(UnitName("pet"))
        local char = db.pets and db.pets[CharKey()] or {}
        local nameShown = viewName or current or lastPet
        if not nameShown then for k in pairs(char) do nameShown = k break end end
        local s = nameShown and char[nameShown]
        if nameShown == current then s = Stats() end
        local live = nameShown ~= nil and nameShown == current and UnitExists("pet")
        local CARE = NS.care

        if forget then forget:SetShown(s ~= nil and not live) end
        stance:SetShown(live and true or false)

        if not s then
            if CARE then sc.SetArt("home") end
            sc.Show("portrait", nil, MEDIA .. "paw")
            name:SetText("No pet yet"); levelBadge:Hide(); levelText:SetText(""); gender:Hide()
            who:SetText("Call your pet and Pawnder will start remembering its story.")
            bondText:SetText(""); chip:Hide(); LayQuirks({}); whereLine:SetText(""); loyalLine:SetText(""); tipLines = {}
            for _, h in ipairs(hearts) do h:Hide() end
            sc.SetBubble(nil)
            for _, n in pairs(tiles) do n:SetText("-") end
            for _, r in pairs(rows) do r.k:SetText(""); r.v:SetText("") end
            for _, m in ipairs(moments) do m.icon:Hide(); m.text:SetText(""); m.date:SetText("") end
            return
        end

        -- scene: out with you, its 3D self where you are; otherwise a portrait at home
        local artKey, zone = "home", nil
        if live and CARE then artKey, zone = CARE.AreaArt() end
        if CARE then sc.SetArt(artKey) end
        local famIcon = hooks.familyIcon and hooks.familyIcon(s.family) or (MEDIA .. "paw")
        if live then
            sc.Show("unit", "pet", famIcon, Str(UnitGUID("pet")) or nameShown)
        else
            sc.Show("portrait", nil, famIcon)
        end

        -- name plate
        name:SetText(nameShown)
        name:SetWidth(math.min(150, (name:GetStringWidth() or 100) + 2))
        levelText:SetText(s.level or "")
        levelBadge:SetShown(s.level ~= nil)
        if s.gender == "male" or s.gender == "female" then
            local _, size = name:GetFont()
            size = math.floor((size or 16) + 0.5)
            gender:SetSize(size, size)
            gender:SetTexture(MEDIA .. (s.gender == "male" and "gender_m_plain" or "gender_f_plain")); gender:Show()
        else
            gender:Hide()
        end
        local days = math.floor((time() - (s.since or time())) / 86400)
        local together = days < 1 and "met today" or (days .. (days == 1 and " day" or " days") .. " together")
        who:SetText((s.family and (s.family .. "  ·  ") or "") .. together)
        if live then
            if artKey == "home" then whereLine:SetText("Resting indoors")
            else
                local tod = CARE and select(4, CARE.Tint())
                whereLine:SetText((zone or (CARE and CARE.ArtLabel[artKey]) or "Out and about") .. (tod and ("  ·  " .. tod) or ""))
            end
        else
            whereLine:SetText("Not out right now")
        end
        local bond = live and Bond() or s.bond
        local rank = bond and BOND_RANK[bond] or 0
        for i, h in ipairs(hearts) do
            h:SetShown(bond ~= nil)
            h:SetDesaturated(i > rank)
            h:SetAlpha(i > rank and 0.35 or 1)
        end
        bondText:SetText(bond and BOND_LABEL[bond] or "")
        local extra, happy = {}, nil
        if live then
            local lvl = SafeNumber((A.PetLoyalty and A.PetLoyalty()))
            if lvl then extra[#extra + 1] = "Loyalty " .. lvl end
            happy = A.PetHappiness()
            if happy and HAPPY[happy] then extra[#extra + 1] = HAPPY[happy] end
        end
        loyalLine:SetText(table.concat(extra, "  ·  "))

        local trait = Personality(s)
        local qn = {}
        for _, e in ipairs(Quirks(s) or {}) do if e.shown then qn[#qn + 1] = e.q.name end end
        local today = s.revealed and live and Mood(s)
        if trait and s.revealed then
            chip:Set(trait.name)
            LayQuirks(qn)
            tipLines = { trait.name, trait.blurb }
            if #qn > 0 then tipLines[#tipLines + 1] = "Quirks: " .. table.concat(qn, ", ") end
            if today then tipLines[#tipLines + 1] = "Today: " .. today.name end
        else
            chip:Set("Personality: ?")
            LayQuirks({})
            tipLines = { "Personality: ?", "Shows after some time together." }
        end


        -- its thought: the same one as its bubble on the pet frame
        local CONTENT = { 0.5, 0.76, 0.48 }
        if live then
            local th = A.LastThought and A.LastThought()
            local text
            if th and th.pet == nameShown then
                local action = A.Lines and A.Lines.VerbAction and A.Lines.VerbAction(th.raw)
                text = action and (nameShown .. " " .. action) or (th.raw:gsub("^%*(.-)%*$", "%1"))
            end
            local col = (happy == 1) and { 0.6, 0.64, 0.68 } or CONTENT
            sc.SetBubble(text or (nameShown .. " sticks close to you."), th and th.icon or "m_sun", col)
            sc.SetDim(happy == 1 and 0.22 or 0)
            sc.SetIdle(happy == 1)
        else
            sc.SetBubble(nameShown .. " is waiting for you to call.", "m_zzz", { 0.73, 0.67, 0.58 })
            sc.SetDim(0)
        end

        -- stance
        if live then
            -- (not "A.PetStance and A.PetStance()": that keeps only the first answer)
            local mode, cmd
            if A.PetStance then mode, cmd = A.PetStance() end
            local word = (cmd == "PET_ACTION_WAIT") and "Staying" or STANCE[mode] or "Defensive"
            stanceText:SetText("|cffb9ab95Stance:|r |cff8fb7e8" .. word .. "|r")
            stance:SetWidth((stanceText:GetStringWidth() or 100) + 20)
        end

        -- condition
        local function SetBar(key, pct, word)
            local b = bars[key]
            b.bar:SetValue(math.max(0, math.min(100, pct or 0)))
            b.word:SetText(word or "")
            b.bar:SetAlpha(live and 1 or 0.4)
            b.word:SetAlpha(live and 1 or 0.6)
        end
        if live then
            local hp, hpMax = SafeNumber(UnitHealth("pet")), SafeNumber(UnitHealthMax("pet"))
            SetBar("health", hp and hpMax and hpMax > 0 and hp / hpMax * 100 or 100,
                hp and (BreakUpLargeNumbers and BreakUpLargeNumbers(hp) or tostring(hp)) or "")
            SetBar("happy", happy and happy / 3 * 100 or 0, happy and HAPPY[happy] or "")
            local cur, max
            if A.PetExperience then cur, max = A.PetExperience() end
            if cur and max and max > 0 then SetBar("xp", cur / max * 100, ("%d%%"):format(math.floor(cur / max * 100)))
            else SetBar("xp", 100, "Max") end
            local lvl = SafeNumber((A.PetLoyalty and A.PetLoyalty()))
            SetBar("loyalty", lvl and lvl / 6 * 100 or 0, lvl and ("Level " .. lvl) or "")
        else
            for key in pairs(bars) do SetBar(key, 0, "") end
            bars.health.word:SetText("|cff999999Not out|r")
        end
        local diets = live and A.Diets() or {}
        local valid = {}
        for _, d in ipairs(diets) do if DIET_ICON[d] and #valid < 6 then valid[#valid + 1] = DIET_ICON[d] end end
        for _, t in ipairs(dietIcons) do t:Hide() end
        local n = #valid
        for i, file in ipairs(valid) do
            local t = dietIcons[6 - n + i]
            t:SetTexture(MEDIA .. file); t:Show()
        end
        eatsLabel:ClearAllPoints()
        if n > 0 then
            eatsLabel:SetPoint("RIGHT", dietIcons[6 - n + 1], "LEFT", -6, 0)
            eatsLabel:SetText("Eats")
        else
            eatsLabel:SetPoint("TOPRIGHT", cond, "TOPRIGHT", -10, -9)
            eatsLabel:SetText(live and "" or "Call it to see what it eats")
        end

        -- tiles
        local places = 0
        for _ in pairs(s.zones or {}) do places = places + 1 end
        local vals = { fights = s.fights, kills = s.kills, bosses = s.bosses, places = places, feeds = s.feeds, deaths = s.deaths }
        for k, n in pairs(tiles) do
            local v = vals[k] or 0
            n:SetText(BreakUpLargeNumbers and BreakUpLargeNumbers(v) or tostring(v))
        end

        -- likes
        local function Row(key, label, value)
            rows[key].k:SetText(label)
            rows[key].v:SetText(value or "")
        end
        if s.tamedZone then
            Row("tamed", "Tamed in", (s.tamedSub and (s.tamedSub .. ", ") or "") .. s.tamedZone)
        else
            Row("tamed", "Tamed in", "|cff999999Before Pawnder met it|r")
        end
        if s.favFood then
            Row("food", "Favourite food", ("%s  |cff999999x%d|r"):format(s.favFood, s.foods and s.foods[s.favFood] or 0))
        else
            local top = Top(s.foodScore)
            Row("food", "Favourite food", top and ("|cff999999Leaning toward|r " .. top) or "|cff999999Still deciding|r")
        end
        local place, mins = Top(s.zones)
        Row("place", "Favourite place", place and (place .. (Minutes(mins) and ("  |cff999999" .. Minutes(mins) .. "|r") or "")) or "|cff999999Out exploring|r")
        local prey, kills = Top(s.killTypes)
        Row("prey", "Hunts most", prey and ("%s  |cff999999%d|r"):format(Plural(prey), kills) or "|cff999999Nothing yet|r")
        local g = Grudges(s)
        for i, who in ipairs(g) do g[i] = who:gsub("^the ", "") end -- (short, for the card)
        Row("grudge", "Grudge against", #g > 0 and Short(g, 2) or "|cff999999Nobody. Yet.|r")
        local fr = {}
        if hooks.topFriends then fr = hooks.topFriends(s, 3) end
        local names = {}
        for _, e in ipairs(fr or {}) do names[#names + 1] = e.who end
        Row("friends", "Friends", #names > 0 and Short(names, 2) or "|cff999999Just you|r")
        Row("today", "Today", today and today.name or (s.revealed and "|cff999999Call it to see|r" or "|cff999999?|r"))

        -- moments
        local list = s.moments or {}
        for i, m in ipairs(moments) do
            local e = list[i]
            if e then
                if hooks.momentIcon then hooks.momentIcon(m.icon, e.icon) else m.icon:SetTexture(MEDIA .. (e.icon or "paw")) end
                m.icon:Show()
                m.text:SetText(e.text); m.date:SetText(date("%b %d", e.t))
            else
                m.icon:Hide(); m.text:SetText(i == 1 and "|cff999999Nothing yet. Go on an adventure!|r" or ""); m.date:SetText("")
            end
        end
    end

    -- keep it live while you look at it
    local ticker
    page:SetScript("OnShow", function()
        pcall(Refresh)
        if ticker then ticker:Cancel() end
        ticker = C_Timer.NewTicker(5, function() if page:IsVisible() then pcall(Refresh) end end)
    end)
    page:SetScript("OnHide", function() if ticker then ticker:Cancel(); ticker = nil end end)
    page.ShowPet = function(_, n) viewName = n; Refresh() end
    page.Shown = function() return viewName or Str(UnitName("pet")) or lastPet end
    hooks.overviewChanged = function()
        if page:IsShown() then pcall(Refresh) end
        if hooks.windowChanged then pcall(hooks.windowChanged) end
    end
    local prevThought = hooks.thought
    hooks.thought = function(th)
        if prevThought then pcall(prevThought, th) end
        if page:IsVisible() then pcall(Refresh) end
    end
    local prevScene = hooks.sceneChanged
    hooks.sceneChanged = function()
        if prevScene then pcall(prevScene) end
        if page:IsVisible() then sc.Invalidate(); pcall(Refresh) end
    end
    local watch = CreateFrame("Frame", nil, page)
    for _, e in ipairs({ "UNIT_PET", "UNIT_LEVEL", "UNIT_HAPPINESS", "PET_BAR_UPDATE" }) do pcall(watch.RegisterEvent, watch, e) end
    watch:SetScript("OnEvent", function() if page:IsShown() then pcall(Refresh) end end)

    return page
end

hooks.openOverview = function() if hooks.openWindow then hooks.openWindow("pet") end end

NS.events = { Say = Say, TellStory = TellStory, Stats = Stats, StatsLines = StatsLines, E = E,
              BuildPetPage = BuildPetPage, BuildPersonality = BuildPersonality, CharKey = CharKey,
              Moment = function(...) return Moment(...) end, Personality = Personality, Plural = Plural }
