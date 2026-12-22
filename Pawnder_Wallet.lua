-- Pawnder: CareCoins, and everything they buy.
-- Looking after your companion earns CareCoins: 10 for a care action when
-- that need was below 75, more for cheering it up, a daily bonus with a
-- streak, and one-time milestones. They're kept for your whole account and
-- spent in Pawboy's shop (Pawnder_Shop.lua): Pawboy designs, treats and toys.
--
-- Treats come in four grades. The free one is always in your bag; the rest
-- cost 1, 5 or 10 and you can hold 10 of each. Better treats fill more and
-- slow that need down for a while. Toys are kept in your toy box: Play asks
-- which one (w.toy remembers the last, to pick it first). Each companion slowly
-- learns a favourite treat and toy, which count double.
--
-- Also here: Pawboy's reminders (a chirp and a bubble over the status widget
-- when your companion needs something) and your own alarms.
local _, NS = ...
local A, C = NS.api, NS.companions
if not A or not C or not NS.care then return end
local hooks, Pick = A.hooks, A.Pick
local CARE = NS.care
local function DB() return A.db() end

---------------------------------------------------------------------------
-- What's for sale. Prices and effects are a first pass; easy to tune here.
---------------------------------------------------------------------------
-- grade: how much a treat does, how much it slows that need afterwards, and for how long
local GRADES = {
    free = { price = 0, mult = 1, slow = nil, label = "FREE" },
    normal = { price = 1, mult = 1.25, slow = 0.85, mins = 15 },
    tasty = { price = 5, mult = 1.6, slow = 0.7, mins = 30 },
    super = { price = 10, mult = 2.1, slow = 0.5, mins = 60 },
}
local BAG_MAX = 10
local BASE = 30 -- what a plain snack's worth of a need is

-- { id, name, art, grade, { need = weight } } (art: the picture in Media's shop sheet)
local TREATS = {
    { "kibble", "Kibble Bone", "t_biscuit_bone", "free", { hunger = 1.15 } },
    { "cookie", "Paw Cookie", "t_paw_cookie", "normal", { hunger = 0.9, love = 0.4 } },
    { "jerky", "Boar Jerky", "t_jerky", "normal", { hunger = 1.2 } },
    { "brie", "Dalaran Sharp", "t_cheese", "normal", { hunger = 1.1, fun = 0.2 } },
    { "apple", "Shiny Red Apple", "t_apple", "normal", { hunger = 0.8, energy = 0.4 } },
    { "crisps", "Fishy Crisps", "t_fish_cracker", "normal", { hunger = 1, fun = 0.3 } },
    { "berries", "Bramble Berries", "t_berries", "normal", { hunger = 0.7, fun = 0.5 } },
    { "taffy", "Paw Taffy", "t_paw_candy", "normal", { fun = 0.8, hunger = 0.4 } },
    { "cupcake", "Gnomish Cupcake", "t_cupcake", "tasty", { hunger = 0.9, love = 0.7 } },
    { "donut", "Sprinkle Donut", "t_donut", "tasty", { hunger = 0.9, fun = 0.7 } },
    { "honey", "Mulgore Honey", "t_honey", "tasty", { hunger = 0.8, energy = 0.7 } },
    { "macarons", "Elfin Macarons", "t_macarons", "tasty", { hunger = 0.7, love = 0.9 } },
    { "raptor", "Roast Raptor", "t_drumstick", "tasty", { hunger = 1.4 } },
    { "salmon", "Grilled Salmon", "t_salmon", "tasty", { hunger = 1.2, energy = 0.3 } },
    { "satchel", "Mystery Satchel", "t_mystery_bag", "tasty", { mystery = 1 } },
    { "cake", "Celebration Cake", "t_birthday_cake", "super", { hunger = 0.9, love = 0.9, fun = 0.7 } },
    { "frostbone", "Frostbone Chew", "t_frosty_bone", "super", { hunger = 0.9, fun = 1 } },
    { "bonbon", "Arcane Bonbon", "t_crystal_treat", "super", { energy = 1.2, hunger = 0.6 } },
    { "darter", "Golden Darter", "t_golden_fish", "super", { hunger = 1.2, love = 0.7 } },
    { "stew", "Westfall Stew", "t_stew", "super", { hunger = 1.3, energy = 0.9 } },
}
-- toys: { id, name, art, price, fun multiplier, energy per game (negative: tiring) }
local TOYS = {
    { "yarn", "Ball of Yarn", "y_yarn", 0, 1, -5 },
    { "pawball", "Paw Ball", "y_paw_ball", 40, 1.1, -5 },
    { "mouse", "Catnip Mouse", "y_toy_mouse", 40, 1.1, -5 },
    { "rope", "Knotted Rope", "y_rope_knot", 40, 1.1, -5 },
    { "spiky", "Spiky Ball", "y_spiky_ball", 40, 1.15, -6 },
    { "disc", "Flying Disc", "y_frisbee", 60, 1.25, -8 },
    { "tugring", "Tug Ring", "y_tug_ring", 60, 1.2, -6 },
    { "feather", "Gryphon Feather", "y_feather_wand", 120, 1.3, -4 },
    { "teddy", "Stitched Teddy", "y_teddy", 120, 1.2, -2 },
    { "fishy", "Fish Plushie", "y_fish_plush", 120, 1.25, -4 },
    { "bunny", "Spring Bunny", "y_bunny_plush", 120, 1.25, -4 },
    { "frog", "Frog Plushie", "y_frog_plush", 120, 1.25, -4 },
    { "octo", "Octo Plushie", "y_octopus_plush", 120, 1.25, -4 },
    { "windup", "Clockwork Cat", "y_windup_cat", 150, 1.4, -6 },
    { "cushion", "Paw Cushion", "y_paw_cushion", 150, 0.9, 8 },
    { "murloc", "Murloc Plushie", "y_murloc_plush", 250, 1.5, -3 },
    { "whelp", "Whelpling Plush", "y_dragon_plush", 250, 1.5, -3 },
    { "phoenix", "Al'ar Plushie", "y_phoenix_plush", 250, 1.5, -3 },
    { "hobby", "Hobby Boar", "y_hobby_boar", 250, 1.6, -7 },
    { "chest", "Treasure Chest", "y_treasure_chest", 300, 1.5, -4 },
}
-- Pawboy designs: { id, name, price }
local DESIGNS = {
    { "default", "Default", 0 }, { "lavender", "Lavender", 600 }, { "horde", "Horde", 1000 }, { "alliance", "Alliance", 1000 },
    { "indigo", "Indigo", 800 }, { "spiral", "Spiral", 900 }, { "lime", "Lime", 800 }, { "atomic_purple", "Atomic Purple", 1000 },
    { "glacier", "Glacier", 1200 }, { "watermelon", "Watermelon", 1200 }, { "tangerine_pop", "Tangerine Pop", 1200 },
    { "smoke", "Smoke", 1000 }, { "bubblegum", "Bubblegum", 1000 }, { "kiwi", "Kiwi", 1000 }, { "ocean", "Ocean", 1200 },
    { "starfall", "Starfall", 1500 }, { "stickerbomb", "Stickerbomb", 1500 },
}
-- Straps: hung off Pawboy's right ear, swinging (Pawnder_Widget.lua). { id, name, price }
-- { id, name, price, knot = how far down its knot starts (of its length), slots = five charm mounts, bottom to top (right, left, right, left, right):
--   { which piece, how far along it, how far across (+ right) } in the Default's units }
local STRAPS = {
    { "pink_paw", "Pink Paw", 300, knot = 0.097, slots = { { 4, 38.5, 8.3 }, { 4, 17.8, -7.7 }, { 3, 68.2, 7.6 }, { 3, 47.4, -6.0 }, { 3, 26.7, 6.2 } } },
    { "blue_star", "Blue Star", 350, knot = 0.101, slots = { { 4, 38.5, 8.1 }, { 4, 17.8, -7.3 }, { 3, 68.2, 7.7 }, { 3, 47.4, -5.4 }, { 3, 26.7, 6.9 } } },
    { "starry_purple", "Starry Night", 450, knot = 0.100, slots = { { 4, 38.5, 7.9 }, { 4, 17.8, -7.4 }, { 3, 68.2, 7.5 }, { 3, 47.4, -6.4 }, { 3, 26.7, 6.9 } } },
    { "vine_bell", "Vine Bell", 450, knot = 0.098, slots = { { 4, 38.5, 7.6 }, { 4, 17.8, -13.8 }, { 3, 68.2, 10.1 }, { 3, 47.4, -2.7 }, { 3, 26.7, 2.8 } } },
    { "red_tassel", "Red Tassel", 400, knot = 0.099, slots = { { 4, 38.5, 7.9 }, { 4, 17.8, -6.9 }, { 3, 68.2, 6.9 }, { 3, 47.4, -5.1 }, { 3, 26.7, 6.0 } } },
    { "ocean_shell", "Ocean Shell", 450, knot = 0.100, slots = { { 4, 38.5, 8.6 }, { 4, 17.8, -6.4 }, { 3, 68.2, 7.5 }, { 3, 47.4, -5.8 }, { 3, 26.7, 5.8 } } },
    { "sunflower", "Sunflower", 450, knot = 0.100, slots = { { 4, 38.5, 7.7 }, { 4, 17.8, -6.5 }, { 3, 68.2, 6.6 }, { 3, 47.4, -7.1 }, { 3, 26.7, 4.8 } } },
    { "black_paw", "Black Paw", 350, knot = 0.097, slots = { { 4, 38.5, 7.6 }, { 4, 17.8, -8.9 }, { 3, 68.2, 6.5 }, { 3, 47.4, -9.3 }, { 3, 26.7, 4.8 } } },
    { "cosmos", "Cosmos", 500, knot = 0.114, slots = { { 4, 38.5, 3.9 }, { 4, 17.8, -7.8 }, { 3, 68.2, 3.8 }, { 3, 47.4, -7.5 }, { 3, 26.7, 3.0 } } },
    { "rainbow_cloud", "Rainbow Cloud", 500, knot = 0.121, slots = { { 4, 38.5, 3.6 }, { 4, 17.8, -5.0 }, { 3, 68.2, 3.4 }, { 3, 47.4, -3.6 }, { 3, 26.7, 2.1 } } },
    { "ember", "Ember", 500, knot = 0.117, slots = { { 4, 38.5, 6.2 }, { 4, 17.8, -5.0 }, { 3, 68.2, 5.6 }, { 3, 47.4, -4.9 }, { 3, 26.7, 4.6 } } },
    { "snowflake", "Snowflake", 450, knot = 0.119, slots = { { 4, 38.5, 4.7 }, { 4, 17.8, -7.0 }, { 3, 68.2, 4.5 }, { 3, 47.4, -6.7 }, { 3, 26.7, 3.3 } } },
    { "sakura", "Sakura", 450, knot = 0.121, slots = { { 4, 38.5, 4.1 }, { 4, 17.8, -5.4 }, { 3, 68.2, 5.2 }, { 3, 47.4, -5.2 }, { 3, 26.7, 2.6 } } },
    { "bamboo_panda", "Bamboo Panda", 550, knot = 0.107, slots = { { 4, 38.5, 6.7 }, { 4, 17.8, -5.3 }, { 3, 68.2, 5.7 }, { 3, 47.4, -3.8 }, { 3, 26.7, 5.1 } } },
    { "koi", "Koi Pond", 550, knot = 0.109, slots = { { 4, 38.5, 5.9 }, { 4, 17.8, -3.4 }, { 3, 68.2, 4.2 }, { 3, 47.4, -3.3 }, { 3, 26.7, 3.9 } } },
    { "amethyst", "Amethyst", 500, knot = 0.112, slots = { { 4, 38.5, 6.0 }, { 4, 17.8, -5.7 }, { 3, 68.2, 5.2 }, { 3, 47.4, -5.2 }, { 3, 26.7, 4.3 } } },
    { "prism", "Prism", 550, knot = 0.119, slots = { { 4, 38.5, 6.5 }, { 4, 17.8, -4.2 }, { 3, 68.2, 6.0 }, { 3, 47.4, -2.8 }, { 3, 26.7, 3.9 } } },
    { "gears", "Clockwork", 550, knot = 0.104, slots = { { 4, 38.5, 6.3 }, { 4, 17.8, -4.2 }, { 3, 68.2, 5.9 }, { 3, 47.4, -4.3 }, { 3, 26.7, 4.4 } } },
    { "alliance", "Alliance", 700, knot = 0.124, slots = { { 4, 38.5, 4.4 }, { 4, 17.8, -7.1 }, { 3, 68.2, 7.2 }, { 3, 47.4, -6.5 }, { 3, 26.7, 6.0 } } },
    { "horde", "Horde", 700, knot = 0.123, slots = { { 4, 38.5, 5.8 }, { 4, 17.8, -7.1 }, { 3, 68.2, 6.4 }, { 3, 47.4, -6.9 }, { 3, 26.7, 6.1 } } },
    { "dragon", "Red Dragon", 750, knot = 0.121, slots = { { 4, 38.5, 5.1 }, { 4, 17.8, -7.7 }, { 3, 68.2, 5.8 }, { 3, 47.4, -7.5 }, { 3, 26.7, 6.1 } } },
    { "moon_vine", "Moonvine", 650, knot = 0.139, slots = { { 4, 38.5, 5.0 }, { 4, 17.8, -5.9 }, { 3, 68.2, 6.2 }, { 3, 47.4, -5.1 }, { 3, 26.7, 5.8 } } },
    { "druid", "Wildheart", 650, knot = 0.123, slots = { { 4, 38.5, 4.7 }, { 4, 17.8, -6.6 }, { 3, 68.2, 4.0 }, { 3, 47.4, -6.2 }, { 3, 26.7, 7.0 } } },
    { "lich_king", "Lich King", 800, knot = 0.131, slots = { { 4, 38.5, 3.5 }, { 4, 17.8, -6.2 }, { 3, 68.2, 6.9 }, { 3, 47.4, -5.8 }, { 3, 26.7, 6.2 } } },
    { "light", "Holy Light", 700, knot = 0.120, slots = { { 4, 38.5, 5.3 }, { 4, 17.8, -5.5 }, { 3, 68.2, 6.8 }, { 3, 47.4, -6.3 }, { 3, 26.7, 4.9 } } },
    { "fel", "Fel", 750, knot = 0.134, slots = { { 4, 38.5, 4.4 }, { 4, 17.8, -6.3 }, { 3, 68.2, 6.6 }, { 3, 47.4, -7.2 }, { 3, 26.7, 5.8 } } },
    { "ironforge", "Ironforge", 650, knot = 0.128, slots = { { 4, 38.5, 5.9 }, { 4, 17.8, -5.4 }, { 3, 68.2, 4.6 }, { 3, 47.4, -2.8 }, { 3, 26.7, 5.3 } } },
    { "murloc", "Murloc", 750, knot = 0.122, slots = { { 4, 38.5, 7.4 }, { 4, 17.8, -5.2 }, { 3, 68.2, 7.1 }, { 3, 47.4, -6.2 }, { 3, 26.7, 6.6 } } },
}
-- Charms: little things that hang off a strap's five mounts, each swinging on its own. { id, name, price }
local CHARMS = {
    { "paw_medal", "Paw Medal", 150 },
    { "kitty", "Kitty", 180 },
    { "pup", "Pup", 180 },
    { "fishbone", "Fishbone", 120 },
    { "yarn", "Yarn Ball", 120 },
    { "bell", "Bell", 120 },
    { "gem_heart", "Gem Heart", 200 },
    { "star", "Star", 150 },
    { "crescent", "Crescent Moon", 180 },
    { "red_potion", "Healing Potion", 150 },
    { "blue_potion", "Mana Potion", 150 },
    { "crystal", "Crystal", 180 },
    { "amethyst", "Amethyst", 200 },
    { "clover", "Lucky Clover", 150 },
    { "sakura", "Sakura", 150 },
    { "hibiscus", "Hibiscus", 150 },
    { "sunflower", "Sunflower", 150 },
    { "mushroom", "Mushroom", 120 },
    { "acorn", "Acorn", 120 },
    { "oak_leaf", "Oak Leaf", 120 },
    { "maple", "Maple Leaf", 120 },
    { "snowflake", "Snowflake", 150 },
    { "raindrop", "Raindrop", 120 },
    { "flame", "Flame", 150 },
    { "lightning", "Lightning", 150 },
    { "cloud", "Cloud", 120 },
    { "skull", "Skull", 180 },
    { "pumpkin", "Jack-o'-Lantern", 200 },
    { "ghost", "Ghost", 180 },
    { "bat", "Bat", 180 },
    { "whelp", "Dragon Whelp", 250 },
    { "wing", "Feather Wing", 150 },
    { "halo", "Halo", 200 },
    { "winged_heart", "Winged Heart", 200 },
    { "world_tree", "World Tree", 300 },
    { "void_eye", "Void Eye", 300 },
    { "sunburst", "Sunburst", 250 },
    { "cog", "Cog", 150 },
    { "ale", "Ale", 120 },
    { "drumstick", "Drumstick", 120 },
    { "apple", "Apple", 100 },
    { "cheese", "Cheese", 100 },
    { "steak", "Steak", 120 },
    { "muffin", "Blueberry Muffin", 120 },
    { "cupcake", "Cupcake", 120 },
    { "cake", "Strawberry Cake", 150 },
    { "fish", "Fish", 100 },
    { "shrimp", "Shrimp", 100 },
    { "chest", "Treasure Chest", 250 },
    { "coin_pouch", "Coin Pouch", 150 },
    { "coins", "Gold Coins", 200 },
    { "gem_pouch", "Gem Pouch", 200 },
    { "scroll", "Scroll", 150 },
    { "spellbook", "Spellbook", 200 },
    { "compass", "Compass", 180 },
    { "lantern", "Lantern", 180 },
    { "anchor", "Anchor", 150 },
    { "alliance", "Alliance", 350 },
    { "horde", "Horde", 350 },
    { "royal_banner", "Royal Banner", 300 },
    { "murloc", "Murloc", 400 },
    { "boar", "Boar", 250 },
    { "gryphon", "Gryphon", 300 },
    { "watchtower", "Watchtower", 250 },
    { "anvil", "Anvil", 200 },
    { "wild_paw", "Wild Paw", 300 },
    { "moon_bloom", "Moon Bloom", 300 },
    { "phoenix", "Phoenix Crest", 350 },
    { "lich_king", "Lich King", 400 },
    { "fel", "Fel Wings", 350 },
    { "blaze", "Blazing Sigil", 300 },
    { "dragon_egg", "Dragon Egg", 350 },
    { "arcane_rune", "Arcane Rune", 300 },
    { "watcher", "Watcher Eye", 300 },
    { "moonshard", "Moonshard", 300 },
    { "violet_banner", "Violet Banner", 250 },
    { "hoard", "Treasure Hoard", 350 },
    { "arcane_map", "Arcane Map", 250 },
    { "tabard", "Guild Tabard", 250 },
    { "tent", "Tent", 200 },
    { "cookfire", "Cooking Fire", 200 },
    { "bobber", "Fishing Bobber", 180 },
    { "pickaxe", "Pickaxe", 180 },
    { "backpack", "Backpack", 180 },
    { "campsite", "Campsite", 200 },
    { "cauldron", "Cauldron", 250 },
    { "crate", "Supply Crate", 200 },
    { "hearthstone", "Hearthstone", 300 },
}
local BY_ID = { treat = {}, toy = {}, design = {}, strap = {}, charm = {} }
for _, t in ipairs(TREATS) do BY_ID.treat[t[1]] = t end
for _, t in ipairs(TOYS) do BY_ID.toy[t[1]] = t end
for _, t in ipairs(DESIGNS) do BY_ID.design[t[1]] = t end
for _, t in ipairs(STRAPS) do BY_ID.strap[t[1]] = t end
for _, t in ipairs(CHARMS) do BY_ID.charm[t[1]] = t end

---------------------------------------------------------------------------
-- The wallet (whole account; survives a settings reset)
---------------------------------------------------------------------------
local CARE_COINS, CHEER_COINS, MILESTONE_COINS = 10, 25, 50
local DAILY_CAP = 250 -- care coins per day; normal play never gets near it
local function Today() return date("%Y-%m-%d") end
local function Yesterday() return date("%Y-%m-%d", time() - 86400) end

local function Wallet()
    local db = DB()
    if not db then return nil end
    local w = db.wallet
    if type(w) ~= "table" then w = {}; db.wallet = w end
    w.coins = w.coins or 0
    w.bag = w.bag or {}
    w.toys = w.toys or {}
    w.toys.yarn = true
    w.toy = (w.toy and w.toys[w.toy]) and w.toy or "yarn"
    w.designs = w.designs or {}
    w.designs.default = true
    w.wearing = (w.wearing and w.designs[w.wearing]) and w.wearing or "default"
    w.straps = w.straps or {}
    w.strap = (w.strap and w.straps[w.strap]) and w.strap or "none" -- (no strap until you pick one)
    w.charms = w.charms or {}
    w.charmOn = w.charmOn or {} -- [mount 1-5] = charm id (mount 1 is the lowest)
    w.styles = w.styles or {} -- [1-5] = { name, design, strap, charms = { [mount] = id } } (My Style)
    for i = 1, 5 do if w.charmOn[i] and not w.charms[w.charmOn[i]] then w.charmOn[i] = nil end end
    w.alarms = w.alarms or {}
    return w
end

-- Pawboy's own settings (sound, fun, reminders), with defaults
local SET_DEFAULTS = { talk = true, music = true, musicVol = 4, hush = true, boot = true, text = "normal", motion = true,
                       needs = true, chatToo = false, chirp = "cheer", quiet = "off", alarmChirp = "open" }
local function Set(key, value)
    local db = DB()
    db.pb = db.pb or {}
    if value ~= nil then db.pb[key] = value end
    local v = db.pb[key]
    if v == nil then return SET_DEFAULTS[key] end
    return v
end

local function Changed()
    if hooks.walletChanged then pcall(hooks.walletChanged) end
end

local function Fmt(n)
    local s = tostring(math.floor(n or 0))
    while true do
        local t, k = s:gsub("^(%d+)(%d%d%d)", "%1,%2")
        s = t
        if k == 0 then break end
    end
    return s
end

-- add coins; reason is for the little pop on Pawboy ("+10")
local function Earn(n, reason, capped)
    local w = Wallet()
    if not w or n <= 0 then return 0 end
    if capped then
        if w.day ~= Today() then w.day, w.today = Today(), 0 end
        n = math.min(n, DAILY_CAP - (w.today or 0))
        if n <= 0 then return 0 end
        w.today = (w.today or 0) + n
    end
    w.coins = w.coins + n
    w.total = (w.total or 0) + n
    if hooks.coinsEarned then pcall(hooks.coinsEarned, n, reason) end
    Changed()
    return n
end

local function Spend(n)
    local w = Wallet()
    if not w or w.coins < n then return false end
    w.coins = w.coins - n
    Changed()
    return true
end

---------------------------------------------------------------------------
-- Daily bonus: the first time you look after a companion each day (or open
-- Pawboy with one out). Comes back every day you play; a streak makes it grow.
---------------------------------------------------------------------------
local function CheckDaily()
    local w = Wallet()
    if not w or not CARE or CARE.Pace() == "off" or not C.Current() then return nil end
    local today = Today()
    if w.lastDaily == today then return nil end
    w.streak = (w.lastDaily == Yesterday()) and ((w.streak or 0) + 1) or 1
    w.bestStreak = math.max(w.bestStreak or 0, w.streak)
    w.lastDaily = today
    local amount = math.min(50, 20 + 5 * (w.streak - 1))
    Earn(amount, "daily")
    local text = ("Daily bonus! +%d CareCoins"):format(amount) .. (w.streak > 1 and (" (" .. w.streak .. "-day streak)") or "")
    if hooks.pawboyNotice then pcall(hooks.pawboyNotice, text, "daily") end
    A.Print(text .. ".")
    return amount
end

---------------------------------------------------------------------------
-- Favourites: each companion slowly learns one from what you share with it
---------------------------------------------------------------------------
local FAV_AT = { treat = 6, toy = 8 }
local function Learn(c, kind, id)
    local k = CARE.Care(c)
    k.likes = k.likes or { treat = {}, toy = {} }
    local likes = k.likes[kind]
    likes[id] = (likes[id] or 0) + 1
    local favKey = kind == "treat" and "favTreat" or "favToy"
    local cur = k[favKey]
    -- the free ones can't be favourites; a clear new winner can take over
    if (kind == "treat" and id == "kibble") or (kind == "toy" and id == "yarn") then return nil end
    if (not cur and likes[id] >= FAV_AT[kind]) or (cur and cur ~= id and likes[id] >= (likes[cur] or 0) + FAV_AT[kind]) then
        k[favKey] = id
        local item = BY_ID[kind][id]
        C.Moment(c, kind == "treat" and "m_ham" or "m_sparklepaw", "Picked a favourite: " .. item[2])
        return item[2]
    end
end

local function Fav(c, kind)
    local k = CARE.Care(c)
    return kind == "treat" and k.favTreat or k.favToy
end

-- what sharing a treat does: gain per need, and the line it says
local MYSTERY = NS.needs.order -- (a mystery treat helps one need at random)
local function TreatEffect(c, id)
    local w = Wallet()
    id = id or "kibble"
    local t = BY_ID.treat[id]
    if not t or not w then return nil end
    if id ~= "kibble" then
        if (w.bag[id] or 0) <= 0 then return nil end
        w.bag[id] = w.bag[id] - 1
        if w.bag[id] <= 0 then w.bag[id] = nil end
    end
    local g = GRADES[t[4]]
    local fav = Fav(c, "treat") == id
    local mult = g.mult * (fav and 2 or 1)
    local weights = t[5]
    if weights.mystery then
        weights = { hunger = 0.8 }
        local extra = MYSTERY[math.random(#MYSTERY)]
        weights[extra] = (weights[extra] or 0) + 0.8
    end
    local gain = {}
    for n, wgt in pairs(weights) do gain[n] = math.floor(BASE * wgt * mult + 0.5) end
    -- better treats slow those needs down for a while
    if g.slow then
        local k = CARE.Care(c)
        k.slow = k.slow or {}
        for n in pairs(gain) do
            local cur = k.slow[n]
            local untilT = time() + g.mins * 60 * (fav and 1.5 or 1)
            if not cur or (cur.f or 1) >= g.slow or (cur.u or 0) < time() then k.slow[n] = { f = g.slow, u = untilT } end
        end
    end
    local newFav = Learn(c, "treat", id)
    local name = t[2]
    local line
    if newFav then line = "has decided: " .. name .. " is the best treat in Azeroth!"
    elseif fav then line = Pick({ "gobbles up the " .. name .. ". Its favourite!", "does a happy dance over the " .. name .. "." })
    else line = Pick({ "munches the " .. name .. " happily.", "eats every crumb of the " .. name .. ".", "sniffs the " .. name .. ", then wolfs it down.",
        "crunches on the " .. name .. "." }) end -- (every snack names its treat, the free kibble too)
    Changed()
    return { gain = gain, line = line, icon = (fav or newFav) and "m_sparkleheart" or "m_ham", fav = fav, newFav = newFav, id = id }
end

local function ToyEffect(c)
    local w = Wallet()
    local id = w and w.toy or "yarn"
    local t = BY_ID.toy[id]
    if not t then return nil end
    local fav = Fav(c, "toy") == id
    local fun = math.floor(30 * t[5] * (fav and 2 or 1) + 0.5)
    local energy = t[6]
    local newFav = Learn(c, "toy", id)
    local name = t[2]
    local line
    if newFav then line = "has a favourite toy now: the " .. name .. "!"
    elseif fav then line = Pick({ "goes wild for the " .. name .. ". Its favourite!", "pounces on the " .. name .. ", thrilled." })
    else line = Pick({ "chases the " .. name .. " around.", "plays with the " .. name .. ", delighted.", "bats the " .. name .. " back to you.",
        "pounces on the " .. name .. ".", "tumbles over the " .. name .. ", then does it again." }) end -- (every play names its toy, the free yarn too)
    return { fun = fun, energy = energy, line = line, icon = (fav or newFav) and "m_sparkleheart" or "m_sparklepaw", fav = fav, newFav = newFav, id = id }
end

---------------------------------------------------------------------------
-- Earning from care (called by Pawnder_Care.lua after a care action)
---------------------------------------------------------------------------
local MILESTONES = { meals = { 25, 100, 250 }, games = { 25, 100, 250 }, cuddles = { 25, 100, 250 }, naps = { 10, 50 }, cheered = { 5, 25 } }
local MILESTONE_WORD = { meals = "meals shared", games = "games played", cuddles = "cuddles", naps = "naps", cheered = "cheer-ups" }
local function Cared(c, what, before, cheered)
    CheckDaily()
    if (before or 100) < 75 then Earn(CARE_COINS, what, true) end
    if cheered then Earn(CHEER_COINS, "cheer", true) end
    local k = CARE.Care(c)
    k.paid = k.paid or {}
    for stat, list in pairs(MILESTONES) do
        for _, at in ipairs(list) do
            local key = stat .. at
            if (k[stat] or 0) >= at and not k.paid[key] then
                k.paid[key] = true
                Earn(MILESTONE_COINS, "milestone")
                if hooks.pawboyNotice then pcall(hooks.pawboyNotice, ("%d %s! +%d CareCoins"):format(at, MILESTONE_WORD[stat], MILESTONE_COINS), "milestone") end
            end
        end
    end
end

---------------------------------------------------------------------------
-- Buying and using
---------------------------------------------------------------------------
local function TreatPrice(t) return GRADES[t[4]].price end

-- returns ok, why ("full" | "coins" | "owned" | "free"); n: how many (treats only, default 1)
local function Buy(kind, id, n)
    local w = Wallet()
    local item = BY_ID[kind] and BY_ID[kind][id]
    if not w or not item then return false, "none" end
    if kind == "treat" then
        n = math.max(1, math.floor(tonumber(n) or 1))
        if item[4] == "free" then return false, "free" end
        if (w.bag[id] or 0) + n > BAG_MAX then return false, "full" end
        if not Spend(TreatPrice(item) * n) then return false, "coins" end
        w.bag[id] = (w.bag[id] or 0) + n
    elseif kind == "toy" then
        if w.toys[id] then return false, "owned" end
        if not Spend(item[4]) then return false, "coins" end
        w.toys[id] = true
    elseif kind == "design" then
        if w.designs[id] then return false, "owned" end
        if not Spend(item[3]) then return false, "coins" end
        w.designs[id] = true
    elseif kind == "strap" then
        if w.straps[id] then return false, "owned" end
        if not Spend(item[3]) then return false, "coins" end
        w.straps[id] = true
    elseif kind == "charm" then
        if w.charms[id] then return false, "owned" end
        if not Spend(item[3]) then return false, "coins" end
        w.charms[id] = true
    end
    Changed()
    return true
end

local function UseToy(id)
    local w = Wallet()
    if w and w.toys[id] then w.toy = id; Changed(); return true end
end

local function Wear(id)
    local w = Wallet()
    if w and w.designs[id] then
        w.wearing = id
        Changed()
        if hooks.designChanged then pcall(hooks.designChanged, id) end
        if hooks.widgetChanged then pcall(hooks.widgetChanged) end -- (the Companion Frame wears it too)
        if NS.kit and NS.kit.Retint then pcall(NS.kit.Retint) end -- (and open menus and dialogs: their header tint)
        return true
    end
end

-- treats in your bag, in shop order (the free one first)
local function BagList()
    local w = Wallet()
    local out = { TREATS[1] }
    for i = 2, #TREATS do
        local t = TREATS[i]
        if w and (w.bag[t[1]] or 0) > 0 then out[#out + 1] = t end
    end
    return out
end

---------------------------------------------------------------------------
-- Reminders: while Pawboy is put away, your companion's needs come through
-- as a chirp and a bubble over the status widget. One nudge per need until
-- it's looked after; never in combat, dungeons or raids, or quiet hours.
---------------------------------------------------------------------------
local QUIET = { off = nil, ["22-07"] = { 22, 7 }, ["23-08"] = { 23, 8 }, ["21-06"] = { 21, 6 }, ["00-09"] = { 0, 9 } }
local QUIET_ORDER = { "off", "22-07", "23-08", "21-06", "00-09" }
local function QuietNow()
    local q = QUIET[Set("quiet")]
    if not q then return false end
    local h = tonumber(date("%H"))
    if q[1] < q[2] then return h >= q[1] and h < q[2] end
    return h >= q[1] or h < q[2]
end
local function Busy()
    if InCombatLockdown and InCombatLockdown() then return true end
    local inst = IsInInstance and select(2, IsInInstance())
    return inst == "party" or inst == "raid" or inst == "pvp" or inst == "arena"
end

local CHIRPS = { "cheer", "open", "select", "snack", "play", "cuddle" }
local CHIRP_LABEL = { cheer = "CHEER", open = "OPEN", select = "BEEP", snack = "SNACK", play = "PLAY", cuddle = "CUDDLE" }
local function Chirp(name) NS.kit.Sound(name, "pawboy") end -- (the kit's sound player)

local NEED_NUDGE = {} -- (what it says when a need runs low, from the core)
for id, def in NS.needs.Each() do NEED_NUDGE[id] = def.nudge end
local nudged = {}
local function CheckNeeds()
    if not Set("needs") or not CARE or CARE.Pace() == "off" or DB().careOff then return end
    local name = C.Current()
    local c = name and C.Get(name)
    if not c then return end
    local k = CARE.Care(c)
    local open = PawnderPawboy and PawnderPawboy:IsShown()
    for _, n in ipairs(CARE.NEEDS) do
        local v = k[n] or 100
        if v >= CARE.LOW + 15 then nudged[n] = nil end
    end
    if open or Busy() or QuietNow() then return end
    for _, n in ipairs(CARE.NEEDS) do
        if (k[n] or 100) < CARE.LOW and not nudged[n] then
            nudged[n] = true
            Chirp(Set("chirp"))
            local text = ((NS.companions and NS.companions.Display and NS.companions.Display(name)) or name) .. ": " .. Pick(NEED_NUDGE[n])
            local ok, shown = pcall(hooks.pawboyNotice or function() return false end, text, "need")
            if not (ok and shown) then A.Print(text) end
            return -- one at a time
        end
    end
end

-- Alarms: a time and a short note. Chirps and shows the note at that time.
local function AlarmText(a) return ("%02d:%02d"):format(a.h, a.m) end
local function CheckAlarms()
    local w = Wallet()
    if not w or #w.alarms == 0 then return end
    local now = date("*t")
    local today = Today()
    for _, a in ipairs(w.alarms) do
        if a.on and a.h == now.hour and a.m == now.min and a.last ~= today then
            a.last = today
            if not a.rep then a.on = false end
            Chirp(Set("alarmChirp")); C_Timer.After(0.5, function() Chirp(Set("alarmChirp")) end)
            local text = "Alarm " .. AlarmText(a) .. ((a.note and a.note ~= "") and (": " .. a.note) or "")
            if hooks.pawboyNotice then pcall(hooks.pawboyNotice, text, "alarm") end
            A.Print(text)
            if RaidNotice_AddMessage and RaidWarningFrame then
                pcall(RaidNotice_AddMessage, RaidWarningFrame, "Pawboy: " .. text, { r = 0.85, g = 0.7, b = 1 })
            end
            Changed()
        end
    end
end

local function AddAlarm(h, m, note, rep)
    local w = Wallet()
    if not w then return end
    if #w.alarms >= 8 then return false end
    table.insert(w.alarms, { h = h, m = m, note = note or "", rep = rep and true or false, on = true })
    table.sort(w.alarms, function(x, y) return x.h * 60 + x.m < y.h * 60 + y.m end)
    Changed()
    return true
end

C_Timer.NewTicker(15, function()
    pcall(CheckNeeds)
    pcall(CheckAlarms)
end)

-- the care reminders in chat: Pawboy's bubble takes their place unless you want both
local function ChatReminders() return not Set("needs") or Set("chatToo") end

-- a strap you own, or "none" to take it off
local function WearStrap(id)
    local w = Wallet()
    if w and (id == "none" or w.straps[id]) then
        w.strap = id
        Changed()
        if hooks.strapChanged then pcall(hooks.strapChanged, id) end
        return true
    end
end

-- hang a charm you own on a mount (1-5), or "none" to take that one off. A charm hangs on
-- one mount at a time: putting it somewhere else moves it there.
local function WearCharm(slot, id)
    local w = Wallet()
    if not w or not slot or slot < 1 or slot > 5 then return end
    if id ~= "none" and not w.charms[id] then return end
    if id ~= "none" then for i = 1, 5 do if w.charmOn[i] == id then w.charmOn[i] = nil end end end
    w.charmOn[slot] = id ~= "none" and id or nil
    Changed()
    if hooks.charmsChanged then pcall(hooks.charmsChanged) end
    return true
end

-- My Style: five slots to save what you're wearing (Pawboy, strap, charms) and put it back on
local function StyleName(i)
    local w = Wallet(); local st = w and w.styles[i]
    return st and st.name and st.name ~= "" and st.name or ("Style " .. i)
end
local function SaveStyle(i)
    local w = Wallet()
    if not w or i < 1 or i > 5 then return end
    local old = w.styles[i]
    local st = { name = old and old.name, design = w.wearing or "default", strap = w.strap or "none", charms = {} }
    for m = 1, 5 do st.charms[m] = w.charmOn[m] end
    w.styles[i] = st
    Changed()
    return true
end
-- puts the slot on; only things you still own (anything else is left as it is)
local function LoadStyle(i)
    local w = Wallet(); local st = w and w.styles[i]
    if not st or not st.design then return end
    if st.design ~= w.wearing and w.designs[st.design] then
        w.wearing = st.design
        if hooks.designChanged then pcall(hooks.designChanged, st.design) end
        if hooks.widgetChanged then pcall(hooks.widgetChanged) end
    end
    if st.strap == "none" or w.straps[st.strap] then
        w.strap = st.strap
        if hooks.strapChanged then pcall(hooks.strapChanged, st.strap) end
    end
    for m = 1, 5 do
        local id = st.charms and st.charms[m]
        w.charmOn[m] = (id and w.charms[id]) and id or nil
    end
    Changed()
    if hooks.charmsChanged then pcall(hooks.charmsChanged) end
    return true
end
local function RenameStyle(i, name)
    local w = Wallet()
    if not w or i < 1 or i > 5 then return end
    w.styles[i] = w.styles[i] or {}
    w.styles[i].name = (name or ""):gsub("^%s+", ""):gsub("%s+$", ""):sub(1, 14)
    Changed()
end

---------------------------------------------------------------------------
NS.wallet = {
    TREATS = TREATS, TOYS = TOYS, DESIGNS = DESIGNS, STRAPS = STRAPS, WearStrap = WearStrap,
    CHARMS = CHARMS, WearCharm = WearCharm,
    StyleName = StyleName, SaveStyle = SaveStyle, LoadStyle = LoadStyle, RenameStyle = RenameStyle,
    Style = function(i) local w = Wallet(); return w and w.styles[i] end,
    Charm = function(slot) local w = Wallet(); return w and w.charmOn[slot] or "none" end,
    Strap = function() local w = Wallet(); return w and w.strap or "none" end, GRADES = GRADES, BAG_MAX = BAG_MAX, BY_ID = BY_ID,
    Wallet = Wallet, Coins = function() local w = Wallet(); return w and w.coins or 0 end, Fmt = Fmt,
    Earn = Earn, Spend = Spend, Buy = Buy, UseToy = UseToy, Wear = Wear, Wearing = function() local w = Wallet(); return w and w.wearing or "default" end,
    ToyCount = function() local w = Wallet(); local n = 0; for _ in pairs(w and w.toys or {}) do n = n + 1 end; return n end,
    TreatPrice = TreatPrice, TreatEffect = TreatEffect, ToyEffect = ToyEffect,
    ToyCost = function() local w = Wallet(); local t = BY_ID.toy[w and w.toy or "yarn"]; return t and t[6] or -5 end, Cared = Cared, BagList = BagList,
    Fav = Fav, CheckDaily = CheckDaily, Set = Set, Chirp = Chirp, CHIRPS = CHIRPS, CHIRP_LABEL = CHIRP_LABEL,
    QUIET_ORDER = QUIET_ORDER, AddAlarm = AddAlarm, AlarmText = AlarmText, ChatReminders = ChatReminders,
    Changed = Changed,
}

-- /pawnder coins | /pawnder alarm <hh:mm> [note] | /pawnder alarm list | /pawnder alarm clear
do
    local prev = hooks.slash
    hooks.slash = function(cmd, arg)
        if cmd == "coins" or cmd == "carecoins" then
            local w = Wallet()
            A.Print(("%s CareCoins. Daily streak: %d day%s."):format(Fmt(w.coins), w.streak or 0, (w.streak or 0) == 1 and "" or "s"))
            return true
        elseif cmd == "alarm" or cmd == "alarms" then
            local w = Wallet()
            local low = arg:lower() -- (the note keeps its capitals; the words list/clear/daily don't care)
            if low == "" or low == "list" then
                if #w.alarms == 0 then A.Print("no alarms. /pawnder alarm 20:00 raid at 8") return true end
                for i, a in ipairs(w.alarms) do
                    A.Print(("%d. %s %s%s%s"):format(i, AlarmText(a), a.note or "", a.rep and " (daily)" or "", a.on and "" or " (off)"))
                end
                return true
            elseif low == "clear" then
                wipe(w.alarms); Changed(); A.Print("alarms cleared.") return true
            end
            local h, m, rest = arg:match("^(%d%d?):(%d%d)%s*(.*)$")
            h, m = tonumber(h), tonumber(m)
            if not h or h > 23 or m > 59 then
                A.Print("usage: /pawnder alarm 20:00 raid at 8   (add 'daily' at the end to repeat) | list | clear") return true
            end
            local rep = rest:lower():match("%s*daily$") and true
            if rep then rest = rest:gsub("%s*[Dd][Aa][Ii][Ll][Yy]$", "") end
            if AddAlarm(h, m, rest:sub(1, 40), rep) then A.Print(("alarm set for %02d:%02d%s."):format(h, m, rep and ", every day" or ""))
            else A.Print("Pawboy holds 8 alarms at most.") end
            return true
        elseif cmd == "cheat" and arg:match("^coins") then
            local n = tonumber(arg:match("(%-?%d+)")) or 1000
            local w = Wallet()
            w.coins = math.max(0, w.coins + n); Changed()
            A.Print("CareCoins: " .. Fmt(w.coins) .. ".")
            return true
        end
        return prev and prev(cmd, arg)
    end
end
