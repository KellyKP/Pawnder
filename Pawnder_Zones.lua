-- Pawnder: what kind of place you're in, so pets and companions can react to it.
-- Snow, desert, jungle, swamp, spooky, forest, plains, fire, strange (Outland's
-- odder corners), cities and inns. Zones are matched by name (and a few subzone
-- words), so a zone that isn't listed simply gets no special lines.
-- Hunter pets and companions each have their own lines: the hunter ones are in
-- Pawnder_Events.lua's style (*...*), companions' in Pawnder_Care.lua's.
local _, NS = ...

local BIOME = {}
local function Add(biome, list) for _, z in ipairs(list) do BIOME[z] = biome end end

Add("snow", { "Dun Morogh", "Winterspring", "Alterac Mountains", "Alterac Valley", "Dragonblight", "Icecrown",
              "The Storm Peaks", "Zul'Drak", "Wintergrasp", "Hrothgar's Landing", "Coldarra", "Frostfire Ridge" })
Add("desert", { "Tanaris", "Silithus", "Durotar", "Desolace", "Badlands", "Thousand Needles", "Uldum",
                "Shimmering Flats", "Ahn'Qiraj: The Fallen Kingdom" })
Add("jungle", { "Stranglethorn Vale", "Northern Stranglethorn", "The Cape of Stranglethorn", "Un'Goro Crater",
                "Sholazar Basin", "Feralas", "Isle of Thunder", "Krasarang Wilds" })
Add("swamp", { "Swamp of Sorrows", "Dustwallow Marsh", "Wetlands", "Zangarmarsh", "The Lost Isles" })
Add("spooky", { "Duskwood", "Tirisfal Glades", "Silverpine Forest", "Western Plaguelands", "Eastern Plaguelands",
                "Deadwind Pass", "Felwood", "Ghostlands", "Shadowmoon Valley", "Gilneas", "Isle of Quel'Danas" })
Add("forest", { "Elwynn Forest", "Ashenvale", "Teldrassil", "Darkshore", "Grizzly Hills", "Hillsbrad Foothills",
                "Eversong Woods", "Azuremyst Isle", "Bloodmyst Isle", "Terokkar Forest", "Mount Hyjal",
                "Stonetalon Mountains", "Redridge Mountains", "Moonglade", "The Hinterlands", "Howling Fjord",
                "Crystalsong Forest" })
Add("plains", { "Westfall", "Mulgore", "The Barrens", "Northern Barrens", "Southern Barrens", "Arathi Highlands",
                "Nagrand", "Borean Tundra", "Loch Modan", "Azshara" })
Add("fire", { "Burning Steppes", "Searing Gorge", "Blackrock Mountain", "Hellfire Peninsula", "Firelands" })
Add("strange", { "Netherstorm", "Blade's Edge Mountains", "Twisting Nether" })
Add("city", { "Stormwind City", "Ironforge", "Darnassus", "Orgrimmar", "Thunder Bluff", "Undercity",
              "Silvermoon City", "The Exodar", "Shattrath City", "Dalaran" })

-- subzones that say more than their zone does
local SUB_WORDS = { { "inn", "inn" }, { "tavern", "inn" }, { "graveyard", "spooky" }, { "crypt", "spooky" },
                    { "cemetery", "spooky" }, { "beach", "beach" }, { "shore", "beach" }, { "strand", "beach" },
                    { "coast", "beach" } }

local function Str(v)
    local IsSecret = NS.api and NS.api.IsSecret
    if type(v) ~= "string" or v == "" then return nil end
    if IsSecret and IsSecret(v) then return nil end
    return v
end

-- the kind of place you're in now (or nil), and the zone's name
local function Biome()
    local zone = Str(GetRealZoneText and GetRealZoneText()) or Str(GetZoneText and GetZoneText())
    local sub = Str(GetSubZoneText and GetSubZoneText())
    if sub then
        local low = sub:lower()
        for _, w in ipairs(SUB_WORDS) do
            if low:find(w[1], 1, true) then return w[2], sub end
        end
    end
    if IsResting and IsResting() and IsIndoors and IsIndoors() and not (zone and BIOME[zone] == "city") then
        return "inn", sub or zone
    end
    return zone and BIOME[zone], zone
end

-- hunter pets: *lines*, fitted to the pet's body like the rest (%p you, %x the place)
local PET = {
    snow = { "*shakes snow off its back.*", "*leaves a trail of pawprints in the snow.*", "*fluffs up against the cold.*",
             "*sneezes at a snowflake.*", "*presses close to %p for warmth.*" },
    desert = { "*pants in the heat.*", "*walks in %p's shadow to keep cool.*", "*digs in the sand, finds more sand.*",
               "*squints at the shimmering heat.*" },
    jungle = { "*sniffs at a giant leaf.*", "*jumps at every rustle in the vines.*", "*watches the bright birds overhead.*",
               "*shakes off the damp.*" },
    swamp = { "*wrinkles its nose at the bog.*", "*steps carefully around the mud.*", "*snaps at a buzzing fly.*",
              "*shakes off the swamp water, right next to %p.*" },
    spooky = { "*stays very close to %p here.*", "*growls softly at nothing.*", "*stares into the dark between the trees.*",
               "*flattens its ears. It doesn't like %x.*" },
    forest = { "*sniffs every tree in %x.*", "*rolls in the fallen leaves.*", "*chases a squirrel up a tree.*",
               "*breathes in the forest air.*" },
    plains = { "*runs ahead through the long grass.*", "*watches the wide open sky.*", "*sniffs the wind across %x.*",
               "*bounds through the grass, then waits for %p.*" },
    fire = { "*keeps well away from the lava.*", "*pads gingerly over the hot rocks.*", "*coughs at the ash.*" },
    strange = { "*stares up at the strange sky.*", "*sniffs the odd air of %x, very unsure.*", "*sticks close to %p. This place is weird.*" },
    inn = { "*flops down by the fire.*", "*sniffs toward the kitchen.*", "*curls up under the nearest table.*" },
    beach = { "*chases the waves, then runs from them.*", "*digs in the sand.*", "*sniffs at a washed-up shell.*" },
    city = { "*weaves between all the legs.*", "*sniffs at every doorway.*" },
}
local PET_TYPES = {
    snow = { reptile = { "*goes slow and grumpy in the cold.*" }, feline = { "*shakes each paw after every step.*" } },
    desert = { reptile = { "*finds a hot rock and refuses to leave it.*" } },
    swamp = { reptile = { "*slides into the swamp water, perfectly happy.*" } },
}

-- companions: what it does (its name goes in front)
local COMPANION = {
    snow = { "shivers and fluffs up.", "leaves tiny prints in the snow.", "tries to catch a snowflake.",
             "sneezes at the cold.", "huddles against your boots." },
    desert = { "pants a little in the heat.", "hides in your shadow.", "digs in the sand.", "squints in the sun." },
    jungle = { "hops at every rustle.", "stares up at the big leaves.", "watches the bright birds." },
    swamp = { "tiptoes around a puddle.", "wrinkles its nose at the bog smell.", "snaps at a buzzing fly." },
    spooky = { "stays very close to you here.", "jumps at a shadow.", "doesn't like this place one bit." },
    forest = { "sniffs at a mossy log.", "rolls in the fallen leaves.", "watches a squirrel go by." },
    plains = { "bounces through the long grass.", "chases the wind.", "looks out over the open fields." },
    fire = { "keeps well back from the lava.", "coughs at the ash.", "hops over the hot rocks." },
    strange = { "stares at the strange sky.", "isn't sure about this place at all." },
    inn = { "warms up by the fire.", "sniffs toward the kitchen.", "curls up under a table." },
    beach = { "chases the waves, then runs away from them.", "digs in the sand.", "finds a little shell." },
    city = { "looks around at all the people.", "weaves between the passers-by." },
}
local COMPANION_MECH = {
    snow = { "creaks a little in the cold." }, desert = { "whirs, a bit warm." }, swamp = { "squeaks. Mud in the gears." },
}

NS.zones = {
    Biome = Biome,
    PetLines = PET,
    PetTypes = PET_TYPES,
    CompanionLines = COMPANION,
    CompanionMech = COMPANION_MECH,
}
