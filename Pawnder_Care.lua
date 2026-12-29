-- Pawnder: caring for your companion pet, a little like a pocket pet.
-- While a companion is out it gets hungry, bored, sleepy and lonely. You
-- look after it from its page in the Pawnder window, or the way you'd play
-- anyway: eat or drink with it out, /dance or /cheer at it, /pet or /hug it,
-- sit down or rest in an inn. Nothing bad ever happens: it only gets sad,
-- and cheers up again when you look after it.
-- Needs only change while it's out, and come back while it naps at home.
-- Also picks the backdrop for its scene: your zone's painting from the
-- game's dressing room, or the cosy room at home.
local _, NS = ...
local A, EV = NS.api, NS.events
if not A or not EV or not NS.companions then return end
local hooks, Pick, IsSecret = A.hooks, A.Pick, A.IsSecret
local C = NS.companions
local function Str(v) return type(v) == "string" and not IsSecret(v) and v or nil end
local function DB() return A.db() end

-- the needs, their thresholds and how fast they drain all come from the core (Pawnder_Core.lua)
local N, M = NS.needs, NS.moods
local NEEDS = N.order
local LOW, EMPTY = N.LOW, N.EMPTY
local DRAIN, NEED_MOOD, ACT_NEED = {}, {}, {}
for id, def in N.Each() do DRAIN[id] = def.drain; NEED_MOOD[id] = def.mood; ACT_NEED[def.act] = id end
local PACES = { relaxed = 0.5, normal = 1, needy = 1.6 }
local PACE_ORDER = { "relaxed", "normal", "needy", "off" }
local PACE_LABEL = { relaxed = "Relaxed", normal = "Normal", needy = "Needy", off = "Off" }

local function Pace()
    local db = DB()
    if db and db.careOff then return "off" end -- companion care switched off altogether
    local p = db and db.carePace or "relaxed"
    return PACES[p] and p or (p == "off" and "off" or "relaxed")
end

-- Contextual pause: needs hold still while you're AFK, in a dungeon or in a raid (one switch, in
-- settings and in Pawboy's). Returns why it's paused ("AFK", "in a dungeon", "in a raid"), or nil.
local function Paused()
    local db = DB()
    if not (db and db.pauseNeeds) then return nil end
    local kind = IsInInstance and Str((select(2, IsInInstance())))
    if kind == "party" then return "in a dungeon" end
    if kind == "raid" then return "in a raid" end
    local afk = UnitIsAFK and UnitIsAFK("player")
    if not IsSecret(afk) and afk then return "AFK" end
    return nil
end

---------------------------------------------------------------------------
-- What it thinks. %n is its name. No narrator: just what it does.
---------------------------------------------------------------------------
local THOUGHTS = {
    content = { "trots along at your heels.", "looks around at everything.", "bounces a little.",
                "sniffs a flower, then sneezes.", "watches a butterfly go by.", "keeps pace with you, very proud of it." },
    peckish = { "stares hard at your backpack.", "sniffs at your pockets.", "looks at you, then at your bags, then at you.",
                "sits down in front of you. Snack time?" },
    bored = { "rolls a pebble back and forth.", "nudges a little stone toward you.", "flops over with a sigh.",
              "watches you, waiting for a game." },
    sleepy = { "yawns a tiny yawn.", "blinks slowly. Very slowly.", "trails behind, eyes half closed.",
               "sits down and nods off for a second." },
    lonely = { "looks up at you and waits.", "stays close to your feet.", "bumps against your leg.",
               "follows so close it nearly trips you." },
    sad = { "sits down and looks at the ground.", "trails behind, head low.", "doesn't look up.",
            "stops and waits to be noticed." },
    verysad = { "sighs a tiny sigh.", "sighs.", "sits very still.", "looks at you, then away." },
    cheered = { "...and just like that, all is forgiven.", "perks right up!", "is back to its happy self.",
                "wiggles all over. Everything is fine again." },
    feed = { "gobbles up the snack.", "munches happily.", "eats every crumb, then checks for more." },
    full = { "sniffs the snack and turns away. Full.", "is too full for another bite." },
    drink = { "laps up a little of your drink.", "shares a sip." },
    play = { "chases the game, delighted.", "pounces on nothing at all.", "races in a circle and back." },
    tired = { "is too sleepy to play.", "watches the game from the ground." },
    cuddle = { "leans into the cuddle.", "snuggles in close.", "goes all soft." },
    nap = { "curls up for a nap.", "settles down and closes its eyes." },
    napping = { "is napping at home.", "is curled up by the fire at home.", "is dreaming about snacks at home." },
}
-- mechanical companions don't sniff or yawn
local MECH = {
    peckish = { "beeps at your backpack.", "rattles a little. Low on oil?" },
    sleepy = { "whirs slower and slower.", "blinks its little lights, dim." },
    feed = { "clicks happily. Fuelled up." },
    nap = { "powers down for a nap." },
}
-- its moods' words, icons and bubble colours (the core's)
local MOOD_ICON, MOOD_WORD, MOOD_COLOR = M.icon, M.word, M.color

-- the kind of place you're in (Pawnder_Zones.lua): its own little thoughts there
do
    local Z = NS.zones
    local ICON = { snow = "m_rain", desert = "m_sun", jungle = "m_leaf", swamp = "m_huff", spooky = "m_eye",
                   forest = "m_leaf", plains = "m_grass", fire = "m_fire", strange = "m_question2", inn = "m_zzz",
                   beach = "m_fish", city = "m_magnify" }
    for biome, lines in pairs(Z and Z.CompanionLines or {}) do
        THOUGHTS["biome_" .. biome] = lines
        MOOD_ICON["biome_" .. biome] = ICON[biome] or "m_pawprints"
        if Z.CompanionMech[biome] then MECH["biome_" .. biome] = Z.CompanionMech[biome] end
    end
end
local function Biome()
    if not NS.zones then return nil end
    local inst = IsInInstance and select(2, IsInInstance())
    if inst == "party" or inst == "raid" or inst == "pvp" or inst == "arena" then return nil end
    return (NS.zones.Biome())
end

---------------------------------------------------------------------------
-- Its needs
---------------------------------------------------------------------------
local function Care(c)
    if not c then return nil end
    if not c.care then
        c.care = { t = time(), meals = 0, games = 0, cuddles = 0, naps = 0, cheered = 0, best = 0 }
        for id, def in N.Each() do c.care[id] = def.start end
    end
    return c.care
end

local function MoodOf(k)
    local lows, empties, sum, lowest, lowestV = 0, 0, 0, nil, 101
    for _, n in ipairs(NEEDS) do
        local v = k[n] or 0
        sum = sum + v
        if v < LOW then lows = lows + 1 end
        if v < EMPTY then empties = empties + 1 end
        if v < lowestV then lowest, lowestV = n, v end
    end
    if empties >= 2 or (empties >= 1 and sum / #NEEDS < 30) then return "verysad" end
    if empties >= 1 or lows >= 2 then return "sad" end
    if lows == 1 then return NEED_MOOD[lowest] end
    return "content"
end

local Word = N.Word

local function Clamp(v) return math.max(0, math.min(100, v)) end

-- coming back out after a nap at home: rested, and never in a bad way after a long break
local function Wake(k)
    local away = math.max(0, time() - (k.t or time())) / 60
    k.energy = Clamp((k.energy or 0) + away * 0.5)
    if away > 8 * 60 then
        for _, n in ipairs(NEEDS) do k[n] = math.max(k[n] or 0, 70) end
    end
    k.t = time()
end

---------------------------------------------------------------------------
-- Talking: the bubble in its scene always; chat only for what you should
-- know about (never public: this is between you and it)
---------------------------------------------------------------------------
local state = { name = nil, mood = nil, nextTalk = 0 }

local function Line(c, key)
    local pool = (c.kind == "mech" and MECH[key]) or THOUGHTS[key]
    return pool and Pick(pool)
end

-- a line only you see, in your chat window (care is always private)
local Private = NS.msg.Chat -- (the message pipeline: Pawnder_Core.lua)
local function Say(name, c, key, toChat)
    local text = NS.msg.Line(name, Line(c, key))
    if not text then return end
    NS.msg.Think(c, text, MOOD_ICON[key] or "m_dots", key)
    if toChat then Private(text) end
end

local function EndStreak(k)
    if k.streakStart then
        k.best = math.max(k.best or 0, time() - k.streakStart)
        k.streakStart = nil
    end
end

-- after needs change: new mood, streaks, cheering up
local function Settle(name, c, quiet)
    local k = Care(c)
    local mood = MoodOf(k)
    local was = k.mood
    k.mood = mood
    if mood == "content" then
        k.streakStart = k.streakStart or time()
    else
        EndStreak(k)
    end
    if mood == "sad" or mood == "verysad" then k.wasSad = true end
    if was and was ~= mood then
        if k.wasSad and mood == "content" then
            k.wasSad = nil
            k.cheered = (k.cheered or 0) + 1
            C.Moment(c, "m_rainbow", "Cheered up again")
            Say(name, c, "cheered", not state.hush)
        elseif not quiet and mood ~= "content" then
            Say(name, c, mood, not NS.wallet or NS.wallet.ChatReminders())
        end
        state.nextTalk = GetTime() + math.random(360, 540)
    end
end

-- how often it speaks up, by the Personality & Chat setting (bigger: less often)
local TALK_SCALE = { quiet = 2, calm = 1.4, normal = 1, chatty = 0.6 }

-- needs run down while it's out
local function Tick()
    local name = C.Current()
    local c = name and C.Get(name)
    if not c or Pace() == "off" then return end
    local k = Care(c)
    local now = time()
    local mins = math.min(5, math.max(0, (now - (k.t or now)) / 60))
    k.t = now
    if mins > 0 then
        local pace = PACES[Pace()]
        local resting = IsResting and IsResting()
        local paused = Paused()
        if paused then -- (a treat's slow spell waits too)
            for _, sl in pairs(k.slow or {}) do if sl.u and sl.u > now then sl.u = sl.u + mins * 60 end end
        end
        for _, n in ipairs(NEEDS) do
            local rate = 100 / DRAIN[n] * pace
            -- a good treat slows that need for a while (Pawnder_Wallet.lua)
            local sl = k.slow and k.slow[n]
            if sl then
                if now < (sl.u or 0) then rate = rate * (sl.f or 1) else k.slow[n] = nil end
            end
            if n == "fun" and resting then rate = rate * 0.5 end
            if paused then rate = 0 end
            if n == "energy" and resting then rate = -1.5 end -- towns and inns are restful (paused or not)
            k[n] = Clamp((k[n] or 0) - rate * mins)
        end
    end
    Settle(name, c)
    -- now and then, a thought; a reminder in chat while it needs something.
    -- Personality & Chat decides: its own thoughts on or off, how often, and in dungeons
    local db = DB()
    local inst = IsInInstance and select(2, IsInInstance())
    inst = inst == "party" or inst == "raid"
    local thoughtsOn = not (db and db.react and db.react.life == false)
    local paused = inst and db and db.dungeonTalk == "paused"
    if thoughtsOn and not paused and GetTime() >= state.nextTalk and not (InCombatLockdown and InCombatLockdown()) then
        local mood = k.mood or "content"
        local biome = mood == "content" and Biome()
        if biome and math.random() < 0.4 then Say(name, c, "biome_" .. biome, false)
        else Say(name, c, mood, mood ~= "content" and (not NS.wallet or NS.wallet.ChatReminders())) end
        local often = TALK_SCALE[db and db.talk or "normal"] or 1
        if inst and db and db.dungeonTalk == "spaced" then often = often * 3 end
        state.nextTalk = GetTime() + (mood == "content" and math.random(180, 320) or math.random(360, 540)) * often
    end
end

---------------------------------------------------------------------------
-- Looking after it
---------------------------------------------------------------------------
local cooldown = {}
local function Ready(what, secs)
    local now = GetTime()
    if cooldown[what] and now - cooldown[what] < secs then return false end
    cooldown[what] = now
    return true
end

-- what = "feed" | "drink" | "play" | "cuddle" | "nap"; returns true when it reacted
-- quiet: show the reaction in its scene only (care buttons, eating, sitting);
-- emotes at it are already in chat, so their reactions go there too
-- treat: a treat from your bag to share (feed only); nil is a plain snack
-- One way care looks and sounds, wherever you gave it (Pawboy, the window, the Companion Frame's menu,
-- the treat bag and toy box, /pet and friends): its sound once, then its little act everywhere it shows.
local CARE_SOUND = { feed = "care_feed", play = "care_play", cuddle = "care_cuddle", nap = "care_nap",
                     cheered = "cheer", pet = "care_pet" }
local function Feedback(key, how)
    local kind = (how == "pet" and key ~= "cheered") and "pet" or key -- (stroking it: petting's own sound and sparkle)
    NS.kit.Sound(CARE_SOUND[kind] or "select", "pawboy")
    if hooks.companionAnim then pcall(hooks.companionAnim, key) end
    if hooks.widgetAnim then pcall(hooks.widgetAnim, key, kind) end
end

local function Do(what, quiet, treat, how)
    local name = C.Current()
    local c = name and C.Get(name)
    if not c or Pace() == "off" then return false end
    local k = Care(c)
    Tick()
    local key = what
    local W = NS.wallet
    local need = ACT_NEED[what]
    local before = need and (k[need] or 0)
    local extra -- what the wallet says about it (a favourite, a new favourite...)
    if what == "feed" then
        if (k.hunger or 0) >= 92 then key = "full"
        else
            local fx = W and W.TreatEffect(c, treat)
            if fx then
                for n, v in pairs(fx.gain) do k[n] = Clamp((k[n] or 0) + v) end
                extra = fx
            else k.hunger = Clamp(k.hunger + 35) end
            k.meals = (k.meals or 0) + 1
            if k.meals == 10 or k.meals == 50 or k.meals == 100 then C.Moment(c, "m_ham", k.meals .. " meals shared") end
        end
    elseif what == "drink" then
        k.hunger = Clamp(k.hunger + 10)
    elseif what == "play" then
        local cost = W and W.ToyCost() or -5
        if (k.energy or 0) < EMPTY and cost < 0 then key = "tired"
        else
            local fx = W and W.ToyEffect(c)
            k.fun = Clamp(k.fun + (fx and fx.fun or 30)); k.energy = Clamp(k.energy + cost); k.love = Clamp(k.love + 5)
            k.games = (k.games or 0) + 1
            extra = fx
        end
    elseif what == "cuddle" then
        k.love = Clamp(k.love + 30); k.cuddles = (k.cuddles or 0) + 1
    elseif what == "nap" then
        k.energy = Clamp(k.energy + 40); k.naps = (k.naps or 0) + 1
    end
    local cheeredBefore = k.cheered or 0
    state.hush = quiet
    Settle(name, c, true)
    state.hush = false
    local cheered = (k.cheered or 0) > cheeredBefore
    -- CareCoins for real care (Pawnder_Wallet.lua)
    if W and key == what and need then pcall(W.Cared, c, what, before, cheered, extra) end
    -- what you did, with what (the toy or treat), even when it cheered it up (the cheer still shows in its
    -- little dance); with nothing to name, cheering up says its own line
    if not cheered or (extra and extra.line) then
        if extra and extra.line then
            local k2 = Care(c)
            k2.thought = { text = NS.msg.Line(name, extra.line), icon = extra.icon or MOOD_ICON[key] or "m_dots", key = key, t = time() }
            if not quiet then Private(k2.thought.text) end
            if hooks.windowChanged then pcall(hooks.windowChanged) end
        else
            Say(name, c, key, not quiet)
        end
        Feedback(cheered and "cheered" or key, how)
    else
        Feedback("cheered", how)
    end
    return true
end

-- /pet, /hug, /dance... at it (from Pawnder_Companions): counts as care.
-- Quietly: its emote reaction is the chat line; care itself is never public.
hooks.companionCare = function(target, mood, how)
    if target ~= C.Current() or Pace() == "off" then return false end
    if mood == "nice" and Ready("cuddle", 20) then return Do("cuddle", true, nil, how) end
    if mood == "party" and Ready("play", 20) then return Do("play", true, nil, how) end
    return false
end

---------------------------------------------------------------------------
-- Bringing it back: when nothing is out (after a loading screen, a flight,
-- dying...), your next button press summons whoever was out last. Not if
-- you put it away yourself: then it waits until you take one out again.
---------------------------------------------------------------------------
local auto = { dismissed = false, world = 0, died = 0, tried = 0 }
local function CharKey() return EV.CharKey and EV.CharKey() or "?" end
local function AutoOn() local db = DB(); return db and db.careAutoSummon ~= false end
local function Last()
    local db = DB()
    return db and db.careLast and db.careLast[CharKey()]
end

local function NothingOut()
    if not (C_PetJournal and C_PetJournal.GetSummonedPetGUID) then return false end
    local ok, guid = pcall(C_PetJournal.GetSummonedPetGUID)
    return ok and not guid
end

local FindGUID -- below
local function AutoSummon()
    if not AutoOn() or auto.dismissed then return end
    local now = GetTime()
    if now - auto.tried < 10 or now - auto.world < 3 then return end
    local name = Last()
    if not name or C.Current() or not NothingOut() then return end
    if (InCombatLockdown and InCombatLockdown()) or UnitIsDeadOrGhost("player") or (UnitOnTaxi and UnitOnTaxi("player"))
        or (IsStealthed and IsStealthed()) or (IsFlying and IsFlying()) or (UnitInVehicle and UnitInVehicle("player"))
        or (UnitCastingInfo and UnitCastingInfo("player")) or (UnitChannelInfo and UnitChannelInfo("player")) then return end
    local c = C.Get(name)
    local guid = c and FindGUID(name, c)
    if not guid or not C_PetJournal.SummonPetByGUID then return end
    auto.tried = now
    pcall(C_PetJournal.SummonPetByGUID, guid)
    C_Timer.After(1, C.CheckJournal)
end
hooks.onPress = function() pcall(AutoSummon) end

do
    local f = CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_DEAD" }) do pcall(f.RegisterEvent, f, e) end
    f:SetScript("OnEvent", function(_, e)
        if e == "PLAYER_DEAD" then auto.died = GetTime() else auto.world = GetTime() end
    end)
end

hooks.companionOut = function(name)
    local db = DB()
    if db then db.careLast = db.careLast or {}; db.careLast[CharKey()] = name end
    auto.dismissed = false
    local c = C.Get(name)
    if not c then return end
    local k = Care(c)
    Wake(k)
    k.mood = MoodOf(k)
    state.nextTalk = GetTime() + 20
end
hooks.companionGone = function(name, swappedFor, afterFlight)
    -- gone on its own (loading screen, flight, death) or put away by you?
    if not swappedFor then
        local now = GetTime()
        local byGame = afterFlight or now - auto.world < 20 or now - auto.died < 20 or UnitIsDeadOrGhost("player")
            or (UnitOnTaxi and UnitOnTaxi("player"))
        auto.dismissed = not byGame
    end
    local c = C.Get(name)
    if not c then return end
    local k = Care(c)
    EndStreak(k)
    k.t = time()
    k.thought = nil
    if swappedFor then C.Moment(c, "m_zzz", "Went home for a nap. Swapped for " .. swappedFor) end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "UNIT_SPELLCAST_SUCCEEDED", "CHAT_MSG_TEXT_EMOTE", "PLAYER_LOGIN" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, e, a1, _, a3)
    if e == "PLAYER_LOGIN" then
        C_Timer.NewTicker(30, function() pcall(Tick) end)
        -- whoever was out when you logged out napped meanwhile
        C_Timer.After(4, function()
            local name = C.Current()
            if name and C.Get(name) then hooks.companionOut(name) end
        end)
        -- the journal is the only way to notice it was put away
        C_Timer.NewTicker(5, function() if C.Current() then C.CheckJournal() end end)
        return
    end
    if not C.Current() then return end
    if e == "UNIT_SPELLCAST_SUCCEEDED" and a1 == "player" then
        -- sitting down to eat or drink: it gets some too
        local spell = A.SpellName(a3)
        if spell == "Food" or spell == "Food & Drink" or spell == "Refreshment" then
            if Ready("eat", 30) then Do("feed", true) end
        elseif spell == "Drink" then
            if Ready("eat", 30) then Do("drink", true) end
        end
    elseif e == "CHAT_MSG_TEXT_EMOTE" then
        local text = Str(a1)
        if text == "You sit down." and Ready("sit", 600) then Do("nap", true) end
    end
end)

---------------------------------------------------------------------------
-- Taking it out from its page (pet journal companions)
---------------------------------------------------------------------------
FindGUID = function(name, c)
    if c and c.petGUID then return c.petGUID end
    if not (C_PetJournal and C_PetJournal.GetNumPets and C_PetJournal.GetPetInfoByIndex) then return nil end
    local ok, n = pcall(C_PetJournal.GetNumPets)
    if not ok or type(n) ~= "number" then return nil end
    for i = 1, n do
        local ok2, petID, _, owned, custom, _, _, _, species = pcall(C_PetJournal.GetPetInfoByIndex, i)
        if ok2 and petID and owned ~= false and (Str(custom) == name or Str(species) == name) then
            if c then c.petGUID = petID end
            return petID
        end
    end
end

local function CanTakeOut(name)
    local c = C.Get(name)
    return c and FindGUID(name, c) and C_PetJournal and C_PetJournal.SummonPetByGUID and true or false
end
local function TakeOut(name)
    if InCombatLockdown and InCombatLockdown() then A.Print("companions can't be taken out in combat.") return end
    local c = C.Get(name)
    local guid = c and FindGUID(name, c)
    if not guid then A.Print("summon " .. name .. " from your pet journal or bags.") return end
    local ok = pcall(C_PetJournal.SummonPetByGUID, guid)
    if not ok then A.Print("the game didn't let Pawnder summon " .. name .. ".") end
    C_Timer.After(1, C.CheckJournal)
end

---------------------------------------------------------------------------
-- Scenes: where it is right now
---------------------------------------------------------------------------
-- the dressing room's paintings, one per starting area, matched to zones
local ZONE_ART = {
    ["Elwynn Forest"] = "human", ["Westfall"] = "human", ["Redridge Mountains"] = "human", ["Stormwind City"] = "human",
    ["Loch Modan"] = "human", ["Hillsbrad Foothills"] = "human", ["The Hinterlands"] = "human", ["Arathi Highlands"] = "tauren",
    ["Dun Morogh"] = "dwarf", ["Ironforge"] = "dwarf", ["Alterac Mountains"] = "dwarf", ["Winterspring"] = "dwarf",
    ["Gnomeregan"] = "gnome",
    ["Teldrassil"] = "nightelf", ["Darnassus"] = "nightelf", ["Darkshore"] = "nightelf", ["Ashenvale"] = "nightelf",
    ["Felwood"] = "nightelf", ["Moonglade"] = "nightelf", ["Azshara"] = "nightelf", ["Feralas"] = "nightelf",
    ["Durotar"] = "orc", ["Orgrimmar"] = "orc", ["The Barrens"] = "orc", ["Tanaris"] = "orc", ["Silithus"] = "orc",
    ["Badlands"] = "orc", ["Searing Gorge"] = "orc", ["Burning Steppes"] = "orc", ["Blasted Lands"] = "orc",
    ["Desolace"] = "orc",
    ["Mulgore"] = "tauren", ["Thunder Bluff"] = "tauren", ["Thousand Needles"] = "tauren", ["Stonetalon Mountains"] = "tauren",
    ["Stranglethorn Vale"] = "troll", ["Un'Goro Crater"] = "troll", ["Swamp of Sorrows"] = "troll",
    ["Dustwallow Marsh"] = "troll", ["Wetlands"] = "troll",
    ["Tirisfal Glades"] = "scourge", ["Undercity"] = "scourge", ["Silverpine Forest"] = "scourge",
    ["Western Plaguelands"] = "scourge", ["Eastern Plaguelands"] = "scourge", ["Duskwood"] = "scourge",
    ["Deadwind Pass"] = "scourge",
}
local FILE_RACE = { human = "Human", dwarf = "Dwarf", gnome = "Gnome", nightelf = "NightElf", orc = "Orc",
                    scourge = "Scourge", tauren = "Tauren", troll = "Troll" }
local ART_LABEL = { human = "Forest", dwarf = "Snow", gnome = "Snow", nightelf = "Moonlit woods", orc = "Desert",
                    scourge = "Gloom", tauren = "Plains", troll = "Jungle", home = "Home" }
local override -- /pawnder scene <art>

local function AreaArt()
    if override then return override end
    local zone = Str(GetRealZoneText and GetRealZoneText()) or Str(GetZoneText and GetZoneText())
    if IsResting and IsResting() and IsIndoors and IsIndoors() then return "home", zone end
    if zone and ZONE_ART[zone] then return ZONE_ART[zone], zone end
    -- elsewhere (dungeons, new places): your own race's painting
    local _, race = UnitRace("player")
    race = type(race) == "string" and race:lower() or "human"
    if race == "undead" then race = "scourge" end
    return FILE_RACE[race] and race or "human", zone
end

-- day / dusk / night, from the game's clock
local function Tint()
    local h = GetGameTime and GetGameTime() or 12
    if h >= 21 or h < 5 then return 0.55, 0.6, 0.8, "Night" end
    if h >= 18 or h < 7 then return 0.95, 0.78, 0.7, (h >= 18) and "Dusk" or "Dawn" end
    return 1, 1, 1, "Day"
end

-- how to draw a painting: { atlas = name } | { tiles = { 4 files } } | { file = path }
local function ArtSource(art)
    if art == "home" then return { file = "Interface\\AddOns\\Pawnder\\Media\\scene_home", w = 1024, h = 256 } end
    local atlas = "dressingroom-background-" .. art
    if C_Texture and C_Texture.GetAtlasInfo then
        local ok, info = pcall(C_Texture.GetAtlasInfo, atlas)
        if ok and type(info) == "table" and (info.width or 0) > 0 then return { atlas = atlas, w = info.width, h = info.height } end
    end
    local base = "Interface\\DressUpFrame\\DressUpBackground-" .. (FILE_RACE[art] or "Human")
    return { tiles = { base .. "1", base .. "2", base .. "3", base .. "4" }, w = 320, h = 384 }
end

---------------------------------------------------------------------------
-- For the companion's page and slash commands
---------------------------------------------------------------------------
NS.care = {
    NEEDS = NEEDS, Care = Care, Word = Word, MoodWord = MOOD_WORD, MoodColor = MOOD_COLOR, MoodIcon = MOOD_ICON,
    Pace = Pace, PaceLabel = PACE_LABEL, Paused = Paused,
    CyclePace = function()
        local db = DB()
        local cur, i = Pace(), 1
        for k, p in ipairs(PACE_ORDER) do if p == cur then i = k end end
        db.carePace = PACE_ORDER[i % #PACE_ORDER + 1]
        if db.carePace ~= "off" then
            local name = C.Current()
            local c = name and C.Get(name)
            if c then Care(c).t = time() end
        end
        if hooks.windowChanged then pcall(hooks.windowChanged) end
    end,
    Do = Do, Feedback = Feedback, Tick = function() pcall(Tick) end, LOW = LOW, Clamp = Clamp, Settle = Settle,
    AutoOn = AutoOn,
    ToggleAuto = function()
        local db = DB()
        db.careAutoSummon = not AutoOn()
        if hooks.windowChanged then pcall(hooks.windowChanged) end
        return db.careAutoSummon
    end,
    Mood = function(c) return MoodOf(Care(c)) end,
    Napping = function(name, c) -- a thought for a companion at home
        local k = Care(c)
        if not k.napThought or time() - k.napThought.t > 600 then
            k.napThought = { text = NS.msg.Line(name, Pick(THOUGHTS.napping)), t = time() }
        end
        return k.napThought.text
    end,
    Streak = function(c)
        local k = Care(c)
        local cur = (k.streakStart and C.Current() and C.Get(C.Current()) == c) and (time() - k.streakStart) or 0
        return math.max(k.best or 0, cur)
    end,
    AreaArt = AreaArt, ArtLabel = ART_LABEL, ArtSource = ArtSource, Tint = Tint,
    CanTakeOut = CanTakeOut, TakeOut = TakeOut,
}

-- the backdrop follows you around
do
    local f = CreateFrame("Frame")
    for _, e in ipairs({ "ZONE_CHANGED", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED_INDOORS", "PLAYER_UPDATE_RESTING" }) do
        pcall(f.RegisterEvent, f, e)
    end
    -- walking somewhere new: now and then a thought about the place (not every time)
    local lastBiome, said = nil, {}
    local function NewPlace()
        local biome = Biome()
        if biome == lastBiome then return end
        lastBiome = biome
        local name = C.Current()
        local c = name and C.Get(name)
        local db = DB()
        if not biome or not c or Pace() == "off" or (db and db.react and db.react.life == false) then return end
        if said[biome] and GetTime() - said[biome] < 900 then return end
        if math.random() > 0.6 or (InCombatLockdown and InCombatLockdown()) then return end
        said[biome] = GetTime()
        Say(name, c, "biome_" .. biome, false)
    end
    f:SetScript("OnEvent", function()
        if hooks.sceneChanged then pcall(hooks.sceneChanged) end
        C_Timer.After(4, function() pcall(NewPlace) end)
    end)
end

-- /pawnder scene <forest|snow|...|home|auto>, /pawnder cheat care <hunger> <fun> <energy> <love>
do
    local BY_WORD = { forest = "human", snow = "dwarf", woods = "nightelf", moonlit = "nightelf", desert = "orc",
                      gloom = "scourge", plains = "tauren", jungle = "troll", home = "home" }
    for art in pairs(FILE_RACE) do BY_WORD[art] = art end
    local prev = hooks.slash
    hooks.slash = function(cmd, arg)
        if (cmd == "scene" or cmd == "scenes") and arg:match("^zoom") then
            local v = tonumber(arg:match("^zoom%s+([%d%.]+)"))
            local db = DB()
            if not v then A.Print("usage: /pawnder scene zoom <0.5-2>  (1 = normal, bigger = closer). Now " .. (db.sceneZoom or 1) .. ".") return true end
            db.sceneZoom = math.max(0.5, math.min(2, v))
            for _, sc in ipairs(hooks.sceneFit or {}) do pcall(sc.Fit) end
            A.Print("scene zoom: " .. db.sceneZoom .. ".")
            return true
        elseif cmd == "autosummon" or cmd == "bringback" then
            local db = DB()
            if arg == "on" then db.careAutoSummon = true elseif arg == "off" then db.careAutoSummon = false
            else db.careAutoSummon = not AutoOn() end
            A.Print("bring your companion back: " .. (AutoOn() and "on" or "off") .. ".")
            if hooks.windowChanged then pcall(hooks.windowChanged) end
            return true
        elseif cmd == "scene" or cmd == "scenes" then
            if arg == "" or arg == "next" then
                local order = { "human", "dwarf", "gnome", "nightelf", "orc", "scourge", "tauren", "troll", "home" }
                local i = 0
                for k, a in ipairs(order) do if a == override then i = k end end
                override = order[i % #order + 1]
            elseif arg == "auto" then
                override = nil
            elseif BY_WORD[arg] then
                override = BY_WORD[arg]
            else
                A.Print("usage: /pawnder scene [next | auto | forest | snow | woods | desert | gloom | plains | jungle | home | " ..
                    "human | dwarf | gnome | nightelf | orc | scourge | tauren | troll]")
                return true
            end
            A.Print(override and ("companion scene: " .. override .. " (" .. ART_LABEL[override] .. "). /pawnder scene auto to follow your zone again.")
                or "companion scene follows your zone again.")
            if hooks.sceneChanged then pcall(hooks.sceneChanged) end
            if hooks.openWindow and C.Current() then hooks.openWindow("comp:" .. C.Current()) end
            return true
        elseif cmd == "cheat" and arg:match("^care") then
            local name = C.Current()
            local c = name and C.Get(name)
            if not c then A.Print("take a companion out first.") return true end
            local v = {}
            for n in arg:gmatch("%d+") do v[#v + 1] = Clamp(tonumber(n)) end
            if #v ~= 4 then A.Print("usage: /pawnder cheat care <hunger> <fun> <energy> <love>   (0-100 each)") return true end
            local k = Care(c)
            for i, n in ipairs(NEEDS) do k[n] = v[i] end
            k.t = time()
            Settle(name, c)
            A.Print(("%s: hunger %d, fun %d, energy %d, love %d (%s)."):format(NS.companions.Display(name), v[1], v[2], v[3], v[4], MOOD_WORD[k.mood] or k.mood))
            if hooks.windowChanged then pcall(hooks.windowChanged) end
            return true
        end
        return prev and prev(cmd, arg)
    end
end
