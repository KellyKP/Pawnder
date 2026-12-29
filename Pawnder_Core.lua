-- Pawnder: the shared core. Loaded first, so every other file reads the same
-- definitions instead of keeping its own copy:
--   NS.needs  - the four needs: order, words, Pawboy's colours, art, how fast they drain...
--   NS.moods  - companion moods: words, icons, bubble colours, and the 12 mood faces
-- Add a need or a mood here and the care code, the window, the Companion Frame,
-- Pawboy and the shop all pick it up.
local _, NS = ...

---------------------------------------------------------------------------
-- Needs
---------------------------------------------------------------------------
local N = {
    LOW = 35,   -- under this, it wants something
    EMPTY = 10, -- under this, it really does
    -- the order they're listed, everywhere (window meters, Pawboy, nudges)
    order = { "hunger", "fun", "energy", "love" },
    list = {
        hunger = {
            label = "Hunger", color = { 0.99, 0.58, 0.32 }, -- Pawboy's orange
            art = "food",                -- Pawboy's meter art (pb_m_food_*)
            shopIcon = "icon_food",      -- its icon in the shop
            mood = "peckish",            -- how it feels when this one runs low
            act = "feed",                -- what fills it
            drain = 60, start = 80,      -- minutes to run out (Normal pace); where a new companion starts
            words = { "Full", "Fine", "Peckish", "Starving" }, -- 85+, LOW+, EMPTY+, under EMPTY
            nudge = { "I'm hungry!", "Snack time?" },
        },
        fun = {
            label = "Fun", color = { 0.81, 0.6, 0.91 }, -- lilac
            art = "play", shopIcon = "icon_play", mood = "bored", act = "play",
            drain = 45, start = 80,
            words = { "Thrilled", "Fine", "Bored", "So bored" },
            nudge = { "I'm bored! Play?", "Play with me?" },
        },
        energy = {
            label = "Energy", color = { 0.98, 0.76, 0.21 }, -- amber
            art = "energy", shopIcon = "icon_energy", mood = "sleepy", act = "nap",
            drain = 90, start = 90,
            words = { "Rested", "Okay", "Sleepy", "Exhausted" },
            nudge = { "So sleepy...", "Nap time?" },
        },
        love = {
            label = "Love", color = { 0.98, 0.52, 0.62 }, -- pink
            art = "love", shopIcon = "icon_love", mood = "lonely", act = "cuddle",
            drain = 60, start = 80,
            words = { "Adored", "Loved", "Lonely", "Forgotten" },
            nudge = { "Notice me?", "Cuddle?" },
        },
    },
}
function N.Get(id) return N.list[id] end
-- every need in order: for id, def in N.Each() do ... end
function N.Each()
    local i = 0
    return function()
        i = i + 1
        local id = N.order[i]
        if id then return id, N.list[id] end
    end
end
-- the word for how full it is ("Full", "Peckish"...)
function N.Word(id, v)
    local w = N.list[id] and N.list[id].words
    if not w then return "" end
    if v >= 85 then return w[1] end
    if v >= N.LOW then return w[2] end
    if v >= N.EMPTY then return w[3] end
    return w[4]
end
-- which need an action fills ("feed" -> "hunger")
function N.ForAction(act)
    for id, def in pairs(N.list) do if def.act == act then return id end end
end
-- the average of its needs (0-100), from a care table
function N.Average(k)
    if not k then return 0 end
    local sum = 0
    for _, id in ipairs(N.order) do sum = sum + (k[id] or 0) end
    return sum / #N.order
end
NS.needs = N

---------------------------------------------------------------------------
-- Moods and faces
---------------------------------------------------------------------------
local M = {
    -- what Pawnder calls each mood
    word = { content = "Happy", peckish = "Peckish", bored = "Bored", sleepy = "Sleepy", lonely = "Lonely",
             sad = "Sad", verysad = "Very sad", napping = "Cosy" },
    -- the little icon beside a line, for moods and for what you did
    icon = { content = "m_sun", peckish = "m_whereham", bored = "m_question2", sleepy = "m_zzz", lonely = "m_heartdown",
             sad = "m_rain", verysad = "m_tear", cheered = "m_rainbow", feed = "m_ham", full = "m_ham", drink = "m_ham",
             play = "m_sparklepaw", tired = "m_zzz", cuddle = "m_twohearts", nap = "m_zzz", napping = "m_zzz" },
    -- the border colour of its bubble and mood tag
    color = { content = { 0.5, 0.76, 0.48 }, peckish = { 0.91, 0.78, 0.29 }, bored = { 0.91, 0.78, 0.29 },
              sleepy = { 0.91, 0.78, 0.29 }, lonely = { 0.91, 0.78, 0.29 }, sad = { 0.6, 0.64, 0.68 },
              verysad = { 0.48, 0.53, 0.59 }, napping = { 0.73, 0.67, 0.58 }, cheered = { 0.91, 0.75, 0.35 } },
    -- Kelly's mood faces (Media/pw_faces, 512x128: 64px faces, 8 a row): its place in the sheet,
    -- the word, what it's after, and the colour that line is written in
    FACE_FILE = "pw_faces",
    faces = {
        happy     = { 0, "Happy", "All good", { 0.45, 0.88, 0.68 } },
        content   = { 1, "Content", "Doing fine", { 0.62, 0.88, 0.42 } },
        excited   = { 2, "Excited", "Cheered right up", { 1, 0.84, 0.3 } },
        hungry    = { 3, "Hungry", "Really needs food", { 1, 0.56, 0.4 } },
        peckish   = { 4, "Peckish", "Wants a snack", { 0.98, 0.76, 0.3 } },
        playful   = { 5, "Playful", "Loved that!", { 1, 0.56, 0.72 } },
        bored     = { 6, "Bored", "Wants to play", { 0.78, 0.68, 0.98 } },
        sleepy    = { 7, "Sleepy", "Wants a nap", { 0.56, 0.72, 1 } },
        tired     = { 8, "Tired", "Worn right out", { 0.5, 0.64, 0.96 } },
        cosy      = { 9, "Cosy", "Having a nap", { 0.74, 0.62, 1 } },
        needscare = { 10, "Sad", "Needs looking after", { 1, 0.52, 0.58 } },
        verysad   = { 10, "Very sad", "Really needs you", { 1, 0.45, 0.52 } },
        lonely    = { 11, "Lonely", "Wants a cuddle", { 0.62, 0.66, 1 } },
    },
}
-- which face fits: its mood, made finer by how its needs stand
-- (k: its care table; recent: "cheered" or "played" within the last minute, or nil)
function M.Face(mood, k, recent)
    if mood == "content" then
        if recent == "cheered" then return "excited" end
        if recent == "played" then return "playful" end
        return N.Average(k) >= 70 and "happy" or "content"
    elseif mood == "peckish" and k and (k.hunger or 0) < N.EMPTY then return "hungry"
    elseif mood == "sleepy" and k and (k.energy or 0) < N.EMPTY then return "tired"
    elseif mood == "napping" then return "cosy"
    elseif mood == "sad" then return "needscare" end
    return M.faces[mood] and mood or "content"
end
-- where a face is in the sheet, as texture coordinates
function M.FaceCoords(face)
    local f = M.faces[face] or M.faces.content
    local x, y = (f[1] % 8) * 64, math.floor(f[1] / 8) * 64
    return x / 512, (x + 64) / 512, y / 128, (y + 64) / 128
end
NS.moods = M

---------------------------------------------------------------------------
-- Pawboy designs
---------------------------------------------------------------------------
-- each Pawboy design's accent (the main bright colour of its shell, all at one brightness):
-- Pawnder's menus and dialogs tint their header with the design you're carrying
local DESIGN_TINT = {
    default = { 0.66, 0.29, 0.78 },
    alliance = { 0.20, 0.44, 0.78 },
    atomic_purple = { 0.67, 0.35, 0.78 },
    bubblegum = { 0.78, 0.43, 0.58 },
    glacier = { 0.39, 0.62, 0.78 },
    horde = { 0.78, 0.20, 0.24 },
    indigo = { 0.47, 0.24, 0.78 },
    kiwi = { 0.65, 0.78, 0.27 },
    lavender = { 0.66, 0.28, 0.78 },
    lime = { 0.44, 0.78, 0.20 },
    ocean = { 0.23, 0.64, 0.78 },
    smoke = { 0.63, 0.43, 0.78 },
    spiral = { 0.78, 0.34, 0.20 },
    starfall = { 0.47, 0.36, 0.78 },
    stickerbomb = { 0.20, 0.73, 0.78 },
    tangerine_pop = { 0.78, 0.34, 0.20 },
    watermelon = { 0.78, 0.25, 0.47 },
}
NS.designTint = function(id) return DESIGN_TINT[id] or DESIGN_TINT.default end

---------------------------------------------------------------------------
-- The message pipeline: how a line from your pet or companion reaches you, the same way everywhere.
--   msg.Name(name)            its name as you see it (the nickname, if it has one)
--   msg.Line(name, line)      "Kitten stretches." / "...zzz" (a line that starts with ... stands alone)
--   msg.Speech(name, text)    "*stretches*" becomes "Kitten stretches", anything else "Kitten: text"
--   msg.Color(text)           bubbles only: the companion's name green, treats and toys berry
--   msg.Hold(kind)            how long a bubble stays: thoughts 5s, notices 4s, alarms 20s
--   msg.Think(c, text, icon, key)  its latest thought (Pawboy, the Companion Frame and the window show it)
--   msg.Chat(text)            your chat frame, private, if its chatter goes there
NS.msg = {}
local msg = NS.msg
local HOLD = { thought = 5, notice = 4, need = 4, daily = 4, alarm = 20 }
msg.Hold = function(kind) return HOLD[kind] or HOLD.notice end
msg.Name = function(name)
    local C = NS.companions
    return (C and C.Display and name and C.Display(name)) or name
end
msg.Line = function(name, line)
    if type(line) ~= "string" then return nil end
    if line:sub(1, 3) == "..." then return line end
    return msg.Name(name) .. " " .. line
end
msg.Speech = function(name, text)
    local act = text:match("^%*(.+)%*$")
    return act and (msg.Name(name) .. " " .. act) or (msg.Name(name) .. ": " .. text)
end
msg.Think = function(c, text, icon, key)
    local CARE = NS.care
    if CARE and CARE.Care and c then
        local k = CARE.Care(c)
        k.thought = { text = text, icon = icon or "m_dots", key = key or (CARE.Mood and CARE.Mood(c)) or "happy", t = time() }
    end
    local hooks = NS.api and NS.api.hooks
    if hooks and hooks.windowChanged then pcall(hooks.windowChanged) end
end
msg.Chat = function(text)
    local db = NS.api and NS.api.db and NS.api.db()
    local mode = db and db.chatChatter
    if mode == "off" or mode == "frame" or not DEFAULT_CHAT_FRAME then return end
    local col = ChatTypeInfo and ChatTypeInfo.MONSTER_EMOTE or { r = 1, g = 0.5, b = 0.25 }
    DEFAULT_CHAT_FRAME:AddMessage(text, col.r, col.g, col.b)
end

-- colour (bubbles only: chat and emotes get plain text). Dark enough to read on the bubble's cream.
local NAME_HEX, ITEM_HEX = "ff237a35", "ffa8325f"
local function Esc(s) return (s:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")) end
local colorIn, colorOut, colorKey
msg.Color = function(text)
    if type(text) ~= "string" or text == "" or text:find("|c", 1, true) then return text end
    local C = NS.companions
    local n = C and C.Current and C.Current()
    local key = n and C.Display(n) or ""
    if text == colorIn and key == colorKey then return colorOut end
    local rawText = text
    local words = {}
    if n then
        words[#words + 1] = { C.Display(n), NAME_HEX }
        if C.Nick(n) then words[#words + 1] = { n, NAME_HEX } end
    end
    local Wl = NS.wallet
    for _, list in ipairs({ Wl and Wl.TREATS or {}, Wl and Wl.TOYS or {} }) do
        for _, it in ipairs(list) do
            if type(it[2]) == "string" then
                words[#words + 1] = { it[2], ITEM_HEX }
                words[#words + 1] = { it[2]:lower(), ITEM_HEX }
            end
        end
    end
    table.sort(words, function(a, b) return #a[1] > #b[1] end) -- (longest first: "Paw Ball" before "Paw")
    local held = {}
    for _, w in ipairs(words) do
        text = text:gsub(Esc(w[1]), function(m)
            held[#held + 1] = "|c" .. w[2] .. m .. "|r"
            return "\001" .. #held .. "\002"
        end)
    end
    local out = text:gsub("\001(%d+)\002", function(i) return held[tonumber(i)] end)
    colorIn, colorOut, colorKey = rawText, out, key
    return out
end

---------------------------------------------------------------------------
-- Who a pet holds a grudge against: one gang, tribe or clan ("the Defias Brotherhood"),
-- or one enemy by name ("Timber Wolf", "Hogger"). Never a whole kind of creature.
--   foes.Who(unit)   the key to remember it by (and how it's shown), and its own name
--   foes.The(unit)   its name inside a sentence: "the Defias Thug", "the Timber Wolf", "Hogger"
-- Tribes are told by the enemy's name (English clients; elsewhere it goes by the name alone).
NS.foes = {}
local foes = NS.foes
local TRIBES = {
    ["the Defias Brotherhood"] = { "Defias" }, ["the Syndicate"] = { "Syndicate" },
    ["the Scarlet Crusade"] = { "Scarlet" }, ["the Twilight's Hammer"] = { "Twilight" },
    ["the Venture Company"] = { "Venture Co" }, ["the Bloodsail Buccaneers"] = { "Bloodsail" },
    ["the Southsea pirates"] = { "Southsea" }, ["the Burning Blade"] = { "Burning Blade" },
}
local CLANS = { -- "the Riverpaw gnolls" and so on
    gnolls = { "Riverpaw", "Mosshide", "Rothide", "Shadowhide", "Mudsnout", "Woodpaw" },
    orcs = { "Blackrock", "Dragonmaw" }, dwarves = { "Dark Iron", "Shadowforge" },
    trolls = { "Bloodscalp", "Skullsplitter", "Witherbark", "Vilebranch", "Sandfury", "Frostmane", "Smolderthorn",
               "Firetree", "Winterax", "Hakkari", "Gurubashi", "Atal'ai" },
    ogres = { "Crushridge", "Boulderfist", "Dustbelcher", "Mosh'Ogg", "Mo'grosh", "Gordunni", "Dreadmaul", "Splinter Fist", "Firegut" },
    centaurs = { "Kolkar", "Magram", "Gelkis", "Galak", "Maraudine" }, tauren = { "Grimtotem" },
    quilboar = { "Bristleback", "Razormane", "Razorfen", "Death's Head" },
    furbolgs = { "Thistlefur", "Foulweald", "Blackwood", "Gnarlpine", "Deadwood", "Winterfall", "Timbermaw" },
    satyrs = { "Xavian", "Jadefire", "Felmusk" }, murlocs = { "Bluegill", "Greymist", "Mirefin" },
    naga = { "Wrathtail", "Spitelash", "Strashaz", "Daggerspine", "Stormscale" },
    harpies = { "Windfury", "Witchwing", "Bloodfury", "Northspring" },
    kobolds = { "Tunnel Rat" }, troggs = { "Rockjaw", "Stonesplinter", "Stonevault" },
    worgen = { "Moonrage", "Nightbane" },
}
for race, clans in pairs(CLANS) do
    for _, clan in ipairs(clans) do TRIBES["the " .. clan .. " " .. race] = { clan } end
end
-- (animals and totems with a tribe's word in their name aren't in it: a Twilight Runner is just a cat)
local NOT_FOLK = { Beast = true, Critter = true, Totem = true, ["Non-combat Pet"] = true }
local function Safe(f, unit)
    local ok, v = pcall(f, unit)
    if not ok or (issecretvalue and issecretvalue(v)) then return nil end
    return v
end
local function Tribe(unit, name)
    if Safe(UnitIsPlayer, unit) or NOT_FOLK[Safe(UnitCreatureType, unit) or ""] then return nil end
    for label, words in pairs(TRIBES) do
        for _, w in ipairs(words) do
            if name:sub(1, #w) == w and not name:sub(#w + 1, #w + 1):find("%a") then return label end
        end
    end
end
foes.Who = function(unit)
    local name = Safe(UnitName, unit)
    if type(name) ~= "string" or name == "" then return nil end
    return Tribe(unit, name) or name, name
end
foes.The = function(unit, article)
    local name = Safe(UnitName, unit)
    if type(name) ~= "string" or name == "" then return nil end
    if Safe(UnitIsPlayer, unit) then return name end
    -- one of many gets "the" (or "a"); a name of its own doesn't: only when we can tell it's one of many
    local family = Safe(UnitCreatureFamily, unit)
    local class = Safe(UnitClassification, unit)
    local own = class == "rare" or class == "rareelite" or class == "worldboss"
    local many = Tribe(unit, name) or (type(family) == "string" and name:sub(-#family) == family)
    if own or not many then return name end
    if article == "a" then return (name:find("^[AEIOU]") and "an " or "a ") .. name end
    return "the " .. name
end
