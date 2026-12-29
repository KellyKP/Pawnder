-- Pawnder: your companions' inner lives, the same as hunter pets get.
-- * A personality (weighted by what it is: cats are mostly divas and rascals,
--   whelps mostly brave or goofy...), two quirks and a mood each day, all from
--   Pawnder_Personality.lua. Felt in its lines straight away, but only named once
--   you've spent some time together (90 minutes out), its quirks later still.
-- * Its reactions when you or other players /pet, /hug, /poke... it: by what it is,
--   its personality, its mood today, and who's doing it. Kindness from someone builds
--   up a day at a time into friendship; rudeness builds into a grudge.
-- * It notices the world now and then (new places, dawn and nightfall, towns,
--   critters, other pets, eating, a long fall, a swim, mounting up), less often
--   than a hunter pet does.
-- Its lines go to chat by your Reactions (people) and Chatter (the world) settings,
-- and float over the companion widget.
-- %n it, %p you (or whoever's fussing over it), %x what it noticed.
local _, NS = ...
local A = NS.api
if not A or not NS.companions then return end
local hooks, Pick, IsSecret = A.hooks, A.Pick, A.IsSecret
local PERS = NS.PERSONALITY
local function Str(v) return type(v) == "string" and not IsSecret(v) and v or nil end
local function DB() return A.db() end

local LIFE = {}
NS.companionLife = LIFE

---------------------------------------------------------------------------
-- What each kind of companion does (fitted to its body like hunter pets' lines)
---------------------------------------------------------------------------
-- kind -> the hunter pet family (or type) whose body it shares, for fitting lines
local BODY = {
    cat = { "cat" }, bird = { "owl" }, chicken = { nil, "avian" }, rodent = { nil, "beast" }, rabbit = { nil, "beast" },
    snake = { nil, "reptile" }, croc = { "crocolisk" }, raptor = { "raptor" }, frog = { nil, "reptile" },
    bug = { nil, "arthropod" }, whelp = { nil, "reptile" }, spider = { "spider" }, dog = { "wolf" }, bear = { "bear" },
    pig = { "boar" }, turtle = { "turtle" }, crab = { "crab" }, skunk = { nil, "beast" }, deer = { nil, "beast" },
    farm = { nil, "beast" },
}

-- reactions, by kind and by what was done (nice / hi / party / rude)
local REACT = {
    cat = { nice = { "*purrs and rubs against %p's leg.*", "*flops over and shows its belly.*", "*kneads the air happily.*",
                     "*headbutts %p's hand for more.*", "*closes its eyes and purrs like a little engine.*" },
            hi = { "*blinks slowly at %p.*", "*flicks its tail at %p.*", "*meows a tiny hello.*" },
            party = { "*bats at %p's flailing hands.*", "*pounces on %p's shadow.*", "*watches %p, deeply unimpressed.*" },
            rude = { "*hisses and puffs up.*", "*swats %p with a paw.*", "*flattens its ears and stalks off.*", "*knocks something of %p's over. Pointedly.*" } },
    bird = { nice = { "*fluffs up its feathers happily.*", "*nibbles %p's finger.*", "*leans into the scratch, eyes half closed.*",
                      "*whistles a happy little tune.*" },
             hi = { "*bobs its head at %p.*", "*chirps hello.*", "*tilts its head at %p, curious.*" },
             party = { "*bobs and whistles along.*", "*flaps and squawks with joy.*", "*dances along the nearest perch.*" },
             rude = { "*squawks indignantly.*", "*pecks %p.*", "*turns its back on %p, feathers ruffled.*" } },
    chicken = { nice = { "*clucks contentedly.*", "*settles down like it's sitting on an egg.*", "*makes a soft happy bawk.*" },
                hi = { "*clucks at %p.*", "*cocks its head and stares at %p.*" },
                party = { "*flaps around in circles.*", "*runs in a very proud little loop.*" },
                rude = { "*bawks and flaps away.*", "*pecks %p's boot. Hard.*" } },
    rodent = { nice = { "*squeaks happily.*", "*sniffs %p's fingers for snacks.*", "*washes its face, very pleased.*",
                        "*stuffs its cheeks, just in case.*" },
               hi = { "*sits up on its hind legs.*", "*twitches its whiskers at %p.*" },
               party = { "*chitters excitedly.*", "*scampers in circles.*" },
               rude = { "*squeaks and hides.*", "*chatters furiously at %p.*" } },
    rabbit = { nice = { "*wiggles its nose happily.*", "*binkies in a little circle.*", "*flops over sideways, utterly content.*",
                        "*nudges %p's hand with its nose.*" },
               hi = { "*twitches its ears at %p.*", "*sits up tall to see %p.*" },
               party = { "*hops in circles.*", "*does a twisty jump in the air.*" },
               rude = { "*thumps its foot angrily.*", "*turns around and shows %p its fluffy behind.*" } },
    snake = { nice = { "*coils around %p's wrist.*", "*flicks its tongue curiously.*", "*rests its head on %p's hand.*",
                       "*loops itself into a happy knot.*" },
              hi = { "*raises its head.*", "*tastes the air near %p.*" },
              party = { "*sways side to side.*", "*sways along, hypnotised.*" },
              rude = { "*hisses.*", "*coils up tight and glares.*" } },
    croc = { nice = { "*thumps its tail happily.*", "*opens its jaws in a big toothy smile.*", "*rolls over for a belly rub.*",
                      "*makes a happy little rumble deep in its chest.*", "*nudges %p with its snout.*" },
             hi = { "*opens one eye at %p.*", "*swishes its tail in greeting.*", "*clacks its jaws hello.*" },
             party = { "*waddles in a happy circle.*", "*wiggles its whole tail.*", "*snaps along to the beat.*" },
             rude = { "*hisses, jaws wide.*", "*snaps at %p's fingers.*", "*whips its tail at %p.*" } },
    raptor = { nice = { "*chirrups and nuzzles %p.*", "*bobs its head happily.*", "*leans into %p's hand.*" },
               hi = { "*screeches a little hello.*", "*tilts its head at %p.*" },
               party = { "*hops from foot to foot.*", "*chases its tail.*" },
               rude = { "*hisses and flares its crest.*", "*nips at %p.*" } },
    frog = { nice = { "*ribbits contentedly.*", "*puffs out its throat happily.*", "*blinks slowly, very pleased.*" },
             hi = { "*blinks at %p.*", "*croaks hello.*" },
             party = { "*hops up and down.*", "*hops in a little circle.*" },
             rude = { "*croaks rudely.*", "*hops away from %p.*" } },
    bug = { nice = { "*waves its antennae.*", "*skitters in a happy little circle.*", "*clicks contentedly.*" },
            hi = { "*waves an antenna.*", "*clicks hello.*" },
            party = { "*skitters around wildly.*", "*does a very small, very fast dance.*" },
            rude = { "*plays dead.*", "*hisses, wings out.*" } },
    mech = { nice = { "*whirs happily.*", "*emits a pleased little beep.*", "*purrs, gears humming.*", "*blinks its lights in a happy pattern.*" },
             hi = { "*beeps twice.*", "*whirs and turns toward %p.*" },
             party = { "*spins in place, gears clicking.*", "*plays a tinny little tune.*" },
             rude = { "*sparks and buzzes angrily.*", "*makes an error noise at %p.*" } },
    whelp = { nice = { "*puffs a tiny smoke ring.*", "*chirps and nuzzles %p.*", "*curls its tail around %p's arm.*",
                       "*rumbles a tiny dragon purr.*" },
              hi = { "*flaps its little wings.*", "*squeaks a dragony hello.*" },
              party = { "*does a wobbly loop in the air.*", "*breathes a little puff of celebration.*" },
              rude = { "*sneezes a tiny spark at %p.*", "*roars. It's very small.*" } },
    spider = { nice = { "*clicks happily.*", "*raises two legs for a hug.*", "*spins a tiny heart-shaped web.*" },
               hi = { "*raises a leg at %p.*", "*waves several legs.*" },
               party = { "*taps all eight feet.*", "*does an eight-legged jig.*" },
               rude = { "*rears up, fangs out.*", "*scuttles off in a huff.*" } },
    dog = { nice = { "*wags its whole body.*", "*licks %p's hand.*", "*rolls over for belly rubs.*", "*leans its whole weight on %p.*" },
            hi = { "*yips at %p.*", "*wags at %p.*" },
            party = { "*chases its tail.*", "*bounces around %p, barking.*" },
            rude = { "*growls a tiny growl.*", "*whines and backs away.*" } },
    ooze = { nice = { "*jiggles happily.*", "*leaves a slimy trail of affection.*", "*wobbles into %p's hand.*" },
             hi = { "*wobbles.*", "*blorps hello.*" },
             party = { "*bounces.*", "*jiggles to the beat.*" },
             rude = { "*gloops sadly.*", "*splatters on %p's boots.*" } },
    bear = { nice = { "*rolls over, delighted.*", "*hugs %p's leg.*", "*chews happily on %p's sleeve.*" },
             hi = { "*waves a paw.*", "*sits up and stares at %p.*" },
             party = { "*tumbles over.*", "*rolls around like a furry ball.*" },
             rude = { "*sits down and pouts.*", "*growls a little rumbly growl.*" } },
    demon = { nice = { "*looks pleased, in a menacing sort of way.*", "*purrs like a small furnace.*", "*allows it. Graciously.*" },
              hi = { "*cackles.*", "*bows, a bit too deeply.*" },
              party = { "*does an evil little jig.*", "*cackles and stomps along.*" },
              rude = { "*glares with burning eyes.*", "*adds %p to a list.*" } },
    pig = { nice = { "*oinks happily.*", "*flops in the dirt, blissful.*", "*snuffles %p's pockets.*" },
            hi = { "*snorts at %p.*", "*wiggles its snout.*" },
            party = { "*wiggles its curly tail.*", "*trots in a happy circle.*" },
            rude = { "*squeals and trots off.*", "*snorts at %p, offended.*" } },
    turtle = { nice = { "*stretches its neck out, slowly.*", "*blinks with great contentment.*", "*leans into it. Eventually.*" },
               hi = { "*blinks. Eventually.*", "*pokes its head out at %p.*" },
               party = { "*shuffles. Very slowly.*", "*taps a foot. Once.*" },
               rude = { "*pulls into its shell.*", "*refuses to come out for %p.*" } },
    murloc = { nice = { "*gurgles happily. Mrgle!*", "*hugs %p's leg. Mrglglgl!*", "*flaps its fins, delighted.*" },
               hi = { "*waves a flipper. Mrglglgl!*", "*gargles hello.*" },
               party = { "*dances a murloc dance.*", "*mrgls along at the top of its lungs.*" },
               rude = { "*gurgles angrily.*", "*throws a little tantrum. Mrrrgl!*" } },
    snowman = { nice = { "*beams a coal smile.*", "*shivers happily. Somehow.*" }, hi = { "*waves a twig arm.*" },
                party = { "*spins and sheds a little snow.*" }, rude = { "*drops its carrot nose.*" } },
    elf = { nice = { "*giggles.*", "*hums a jolly tune.*" }, hi = { "*waves merrily.*" }, party = { "*jingles all the way.*" },
            rude = { "*sticks out its tongue.*" } },
    deer = { nice = { "*nuzzles %p's hand.*", "*rests its head on %p's shoulder.*" }, hi = { "*lifts its head.*" },
             party = { "*prances.*" }, rude = { "*bolts.*" } },
    farm = { nice = { "*leans into %p.*", "*moos softly.*" }, hi = { "*stares placidly.*" }, party = { "*chews thoughtfully.*" },
             rude = { "*ignores %p.*" } },
    skunk = { nice = { "*raises its tail happily. Uh oh.*", "*snuggles up. Smells fine. Mostly.*" }, hi = { "*sniffs %p.*" },
              party = { "*stamps its feet.*" }, rude = { "*raises its tail. Run.*" } },
    crab = { nice = { "*clacks its claws happily.*", "*blows happy little bubbles.*", "*waves both claws at %p.*" },
             hi = { "*waves a claw.*", "*scuttles sideways toward %p.*" },
             party = { "*scuttles side to side.*", "*clacks its claws in rhythm.*" },
             rude = { "*pinches %p.*", "*scuttles off sideways in a huff.*" } },
    other = { nice = { "*seems to like that.*", "*leans into %p's hand.*", "*looks up at %p, happy.*", "*wiggles with joy.*" },
              hi = { "*looks up at %p.*", "*perks up at %p.*", "*gives %p a curious look.*" },
              party = { "*watches curiously.*", "*bounces along.*", "*joins in, sort of.*" },
              rude = { "*backs away from %p.*", "*looks hurt.*", "*sulks.*" } },
}
LIFE.REACT = REACT

-- who's doing it changes things
local REL = {
    newface = { "*sniffs %p carefully. A new friend?*", "*peeks at %p, then decides {pthey}'re alright.*",
                "*isn't sure about %p yet, but allows it.*", "*studies %p's face, very seriously.*" },
    regular = { "*perks up: it's %p again!*", "*remembers %p.*", "*knows that hand. It's %p.*" },
    friend = { "*lights up at the sight of %p.*", "*goes straight to %p for more.*", "*knows exactly who %p is, and leans in.*",
               "*wiggles all over. It's %p!*" },
    best = { "*greets %p like an old friend.*", "*would follow %p anywhere.*", "*climbs right into %p's arms.*",
             "*has been waiting for %p all day.*" },
    grudgeNice = { "*lets %p, but keeps one eye open.*", "*turns its back on %p. Not forgiven.*", "*remembers what %p did.*",
                   "*accepts it from %p, stiffly.*" },
    grudgeRude = { "*expected nothing less from %p.*", "*glares at %p. Again.*", "*isn't even surprised, %p.*" },
    you = { "*leans into %p's hand. Yours, always.*", "*gazes up at %p, adoring.*", "*settles against %p, home.*" },
}
-- and so does its mood today
local MOOD_REACT = {
    sleepy = { "*yawns hugely, then snuggles in anyway.*", "*half asleep, but leans into it.*" },
    grumpy = { "*grumbles, but doesn't move away.*", "*allows it. Today. Barely.*" },
    silly = { "*rolls over and wiggles its feet in the air.*", "*does a little flip of joy.*" },
    clingy = { "*won't let %p stop.*", "*follows %p's hand for more.*" },
    restless = { "*squirms, wanting to get moving.*", "*takes the pet, then bounces off to explore.*" },
    bright = { "*beams at %p.*", "*couldn't be happier.*" },
    cozy = { "*settles in, perfectly content.*", "*melts into a cozy little heap.*" },
}

-- the world, for any companion (its personality and quirks add their own)
local WORLD = {
    newzone = { "*looks around %x with wide eyes.*", "*sniffs the air of %x.*", "*sticks close to %p in %x.*",
                "*seems to like %x already.*" },
    dawn = { "*stretches and greets the morning.*", "*blinks at the sunrise.*", "*is up with the sun.*" },
    night = { "*watches the stars come out.*", "*curls up close to %p as night falls.*", "*yawns at the dark.*" },
    town = { "*looks at all the people in %x.*", "*stays close to %p's boots in the crowd.*", "*is very interested in the smells of %x.*" },
    critter = { "*watches the %x very closely.*", "*wants to be friends with the %x.*", "*pretends not to see the %x. Badly.*" },
    otherpet = { "*sniffs %x politely.*", "*sizes up %x.*", "*wants to play with %x.*" },
    eat = { "*sits by %p, hoping for crumbs.*", "*watches every bite %p takes.*", "*gets a little crumb, and is delighted.*" },
    fall = { "*peeks over the edge after %p.*", "*rushes to check on %p.*", "*looks at %p like {pthey}'re mad.*" },
    swim = { "*paddles along beside %p.*", "*rides along on %p's back.*", "*splashes about happily.*" },
    mount = { "*hops up to ride along.*", "*settles in for the ride.*", "*holds on tight.*" },
}
local WORLD_KIND = {
    cat = { swim = { "*is not thrilled about the water.*", "*climbs onto %p's head to stay dry.*" }, critter = { "*crouches and wiggles its rear at the %x.*" } },
    croc = { swim = { "*glides through the water like it was born here. It was.*" }, critter = { "*eyes the %x. Snack?*" } },
    bird = { mount = { "*perches on %p's shoulder for the ride.*" }, dawn = { "*sings to the sunrise.*" } },
    dog = { critter = { "*barks at the %x!*" }, swim = { "*doggy paddles after %p.*" } },
    whelp = { night = { "*glows a little in the dark.*" }, fall = { "*glides down after %p, wings out.*" } },
    mech = { swim = { "*sparks a little in the water. That can't be good.*" }, dawn = { "*boots up for the day.*" } },
    turtle = { swim = { "*finally moves fast, in the water.*" } },
    frog = { swim = { "*is having the best day.*" } },
}

---------------------------------------------------------------------------
-- Its personality, quirks and mood (the same tables as hunter pets)
---------------------------------------------------------------------------
local WEIGHTS = {
    cat = { diva = 4, rascal = 3, snooze = 3, shy = 1, foodie = 1 },
    dog = { sweet = 4, goof = 4, brave = 2, explorer = 1 },
    bird = { explorer = 3, diva = 3, goof = 2, shy = 1 },
    chicken = { goof = 4, foodie = 3, grump = 1 },
    rodent = { foodie = 4, shy = 3, rascal = 2, explorer = 1 },
    rabbit = { shy = 4, sweet = 3, goof = 2, snooze = 1 },
    snake = { snooze = 3, shy = 3, diva = 2, grump = 1 },
    croc = { snooze = 4, foodie = 4, grump = 2, sweet = 2 },
    raptor = { rascal = 4, brave = 3, goof = 2 },
    frog = { snooze = 3, goof = 3, foodie = 2 },
    bug = { explorer = 3, shy = 3, goof = 2 },
    mech = { brave = 3, goof = 3, explorer = 2, grump = 1 },
    whelp = { brave = 4, goof = 3, diva = 2, rascal = 2 },
    spider = { shy = 3, explorer = 3, rascal = 2 },
    ooze = { goof = 4, sweet = 2, foodie = 2 },
    bear = { foodie = 4, snooze = 3, sweet = 3 },
    demon = { rascal = 4, diva = 3, grump = 2, brave = 1 },
    pig = { foodie = 5, goof = 2, snooze = 2 },
    turtle = { snooze = 4, sweet = 3, shy = 2 },
    murloc = { goof = 4, rascal = 3, brave = 1 },
    crab = { grump = 3, shy = 3, goof = 2 },
    default = { sweet = 2, goof = 2, foodie = 2, explorer = 2, shy = 1, snooze = 1, brave = 1, grump = 1, diva = 1, rascal = 1 },
}
local REVEAL_MINUTES, QUIRK_MINUTES = 90, { 240, 600 }

local function Roll(w)
    local total = 0
    for _, n in pairs(w) do total = total + n end
    local r = math.random() * total
    for _, key in ipairs(PERS.order) do
        if w[key] then r = r - w[key]; if r <= 0 then return key end end
    end
    return PERS.order[1]
end
-- c: its record (NS.companions.Get)
function LIFE.Personality(c)
    if not c or not PERS then return nil end
    if not c.personality then c.personality = Roll(WEIGHTS[c.kind or "other"] or WEIGHTS.default) end
    if not c.gender then c.gender = math.random() < 0.5 and "male" or "female" end
    return PERS.traits[c.personality], c.personality
end
function LIFE.Quirks(c)
    if not c or not PERS or not PERS.quirks then return {} end
    LIFE.Personality(c)
    if not c.quirks then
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
        c.quirks, c.quirksShown = picked, 0
    end
    local out = {}
    for i, k in ipairs(c.quirks) do
        if PERS.quirks[k] then out[#out + 1] = { key = k, q = PERS.quirks[k], shown = i <= (c.quirksShown or 0) } end
    end
    return out
end
function LIFE.Mood(c)
    if not c or not PERS or not PERS.moods then return nil end
    local _, pk = LIFE.Personality(c)
    local today = date("%Y-%m-%d")
    if type(c.dayMood) ~= "table" or c.dayMood.day ~= today then
        local w = PERS.moodWeights[pk] or PERS.moodWeights.default
        local total = 0
        for _, n in pairs(w) do total = total + n end
        local r, pick = math.random() * total, nil
        for k, n in pairs(w) do r = r - n; if not pick and r <= 0 then pick = k end end
        c.dayMood = { day = today, key = pick or "bright" }
    end
    return PERS.moods[c.dayMood.key], c.dayMood.key
end
-- its personality's name, once you know it
function LIFE.PersonalityName(c)
    local t = LIFE.Personality(c)
    return t and c.revealed and t.name or nil
end

-- time together: its personality, then its quirks, come out
local function Reveal(c, name)
    local trait = LIFE.Personality(c)
    if not trait then return end
    if not c.revealed then
        local known = (c.summons or 0) >= 20 or (time() - (c.since or time())) > 86400
        if (c.together or 0) < REVEAL_MINUTES and not known then return end
        c.revealed = true
        A.Print(("After some time together, you can tell: %s is a %s. %s"):format(name, trait.name, trait.blurb))
        NS.companions.Moment(c, "m_sparkleheart", "Showed its true colours: " .. trait.name)
        return
    end
    LIFE.Quirks(c)
    local i = (c.quirksShown or 0) + 1
    local key = c.quirks and c.quirks[i]
    if not key or (c.together or 0) < QUIRK_MINUTES[i] then return end
    c.quirksShown = i
    local q = PERS.quirks[key]
    if not q then return end
    A.Print(("You've noticed something about %s: %s. %s"):format(name, q.name:lower(), q.blurb))
    NS.companions.Moment(c, "m_magnify", "Quirk: " .. q.name)
end

---------------------------------------------------------------------------
-- Its lines: its personality's voice, its body, pronouns and names
---------------------------------------------------------------------------
local PRONOUN = {
    male = { He = "He", he = "he", him = "him", his = "his", His = "His", himself = "himself" },
    female = { He = "She", he = "she", him = "her", his = "her", His = "Her", himself = "herself" },
}
local YOU = { male = { they = "he", them = "him", their = "his", theyre = "he's" },
              female = { they = "she", them = "her", their = "her", theyre = "she's" },
              they = { they = "they", them = "them", their = "their", theyre = "they're" } }
local function Voice(text, trait)
    local v = trait and trait.voice
    if not v or type(text) ~= "string" then return text end
    if v.skip and text:lower():find(v.skip, 1, true) then return text end
    if text:find("^%*.+%*$") then
        if v.tags and math.random() < 0.3 then
            local inner = text:sub(2, -2)
            local body, punct = inner:match("^(.-)([%.!?]*)$")
            if body and body ~= "" and not body:find(",[^,]*$") and not body:find("[%.!?] ") then
                return "*" .. body .. Pick(v.tags) .. (punct ~= "" and punct or "") .. "*"
            end
        end
    elseif math.random() < 0.25 then
        if v.pre then text = v.pre .. " " .. text end
        if v.post == "!" then text = text:gsub("%.$", "!") elseif v.post then text = text .. v.post end
    end
    return text
end
local function Esc(s) return (tostring(s or ""):gsub("%%", "%%%%")) end
function LIFE.Fill(text, c, name, actor, x)
    if type(text) ~= "string" then return text end
    text = Voice(text, (LIFE.Personality(c)))
    local L = NS.LINES
    local body = BODY[c and c.kind or "other"]
    if L and L.Adapt and body then
        local ok, adapted = pcall(L.Adapt, text, body[1], body[2] or (L.families and body[1] and L.families[body[1]] and L.families[body[1]].type))
        if ok and adapted then text = adapted end
    end
    local P = PRONOUN[c and c.gender or ""]
    if P then
        text = text:gsub("{He}", P.He):gsub("{he}", P.he):gsub("{him}", P.him):gsub("{hes}", P.he .. "'s")
            :gsub("%f[%a]itself%f[%A]", P.himself):gsub("%f[%a]its%f[%A]", P.his):gsub("%f[%a]Its%f[%A]", P.His)
    else
        text = text:gsub("{He}", "It"):gsub("{he}", "it"):gsub("{him}", "it"):gsub("{hes}", "it's")
    end
    local sex = UnitSex and UnitSex("player")
    local Y = (sex == 2 and YOU.male) or (sex == 3 and YOU.female) or YOU.they
    text = text:gsub("{pthey}", Y.they):gsub("{pthem}", Y.them):gsub("{ptheir}", Y.their):gsub("{ptheyre}", Y.theyre)
    if x then text = text:gsub("%%x", Esc(x)) end
    local shown = name and NS.companions and NS.companions.Display and NS.companions.Display(name) or name -- (its nickname, if it has one)
    return (text:gsub("%%n", Esc(shown)):gsub("%%p", Esc(actor or Str(UnitName("player")) or "you")))
end

-- out it goes: to chat (Reactions for people, Chatter for the world) and over the widget
local function Out(kindId, text, name, c)
    if hooks.echo then pcall(hooks.echo, kindId, text, NS.msg.Name(name)) end
    if c then NS.msg.Think(c, NS.msg.Speech(name, text), "m_dots") end
end

-- a fresh line from a pool (not one it said lately)
local recent = {}
local function Fresh(pool, key)
    if #pool == 0 then return nil end
    local mem = recent[key] or {}
    local pick
    for _ = 1, 8 do
        pick = Pick(pool)
        local seen = false
        for _, r in ipairs(mem) do if r == pick then seen = true end end
        if not seen or #pool <= #mem then break end
    end
    table.insert(mem, 1, pick)
    for i = #mem, math.min(5, math.max(1, #pool - 1)) + 1, -1 do mem[i] = nil end
    recent[key] = mem
    return pick
end
local function Add(pool, lines, times)
    if not lines then return end
    for _ = 1, times or 1 do for _, l in ipairs(lines) do pool[#pool + 1] = l end end
end

---------------------------------------------------------------------------
-- People: who's fussing over it, and how it feels about them
---------------------------------------------------------------------------
local FRIEND_AT, BEST_AT = 3, 7 -- days of kindness
local function GrudgeAt(c)
    local t = LIFE.Personality(c)
    return t and t.grudgeAt or 3
end
-- someone did something to it: remember it (once a day counts toward friendship)
local function Remember(c, who, mood)
    c.people = c.people or {}
    local p = c.people[who]
    local first = not p
    if not p then p = { met = time(), kind = 0, rude = 0 }; c.people[who] = p end
    local today = date("%Y-%m-%d")
    if mood == "rude" then
        if p.rudeDay ~= today then
            p.rudeDay, p.rude = today, p.rude + 1
            p.kind = math.max(0, p.kind - 1)
            if p.rude >= GrudgeAt(c) and not p.grudge then
                p.grudge = true
                NS.companions.Moment(c, "m_anger", "Holds a grudge against " .. who)
            end
        end
    else
        if p.kindDay ~= today then
            local before = p.kind
            p.kindDay, p.kind = today, p.kind + (mood == "nice" and 1 or 0.5)
            -- kindness wins over a grudge in time
            if p.grudge and p.kind >= before + 1 and p.kind >= FRIEND_AT then p.grudge, p.rude = nil, 0
                NS.companions.Moment(c, "m_twohearts", "Forgave " .. who) end
            if before < FRIEND_AT and p.kind >= FRIEND_AT and not p.grudge then
                NS.companions.Moment(c, "m_twohearts", "Made a friend: " .. who)
            elseif before < BEST_AT and p.kind >= BEST_AT and not p.grudge then
                NS.companions.Moment(c, "m_sparkleheart", "Best friends with " .. who)
            end
        end
    end
    p.last = time()
    return p, first
end
function LIFE.Relationship(c, who)
    local p = c and c.people and c.people[who]
    if not p then return "stranger" end
    if p.grudge then return "grudge" end
    if p.kind >= BEST_AT then return "best" end
    if p.kind >= FRIEND_AT then return "friend" end
    return "acquaintance"
end
-- its friends and grudges, for its page
function LIFE.People(c)
    local friends, grudges = {}, {}
    for who, p in pairs(c and c.people or {}) do
        if p.grudge then grudges[#grudges + 1] = who
        elseif p.kind >= FRIEND_AT then friends[#friends + 1] = { who, p.kind } end
    end
    table.sort(friends, function(a, b) return a[2] > b[2] end)
    for i, f in ipairs(friends) do friends[i] = f[1] end
    table.sort(grudges)
    return friends, grudges
end

-- you, or someone else, /pet, /hug, /poke... it (mood: nice / hi / party / rude)
function LIFE.React(who, verb, mood, name, c, you)
    if not c then return end
    local trait = LIFE.Personality(c)
    local _, dayKey = LIFE.Mood(c)
    local kind = c.kind or "other"
    local lines = REACT[kind] or REACT.other
    local pool, rel, p, first = {}, "you", nil, false
    if not you then
        p, first = Remember(c, who, mood)
        rel = first and "newface" or LIFE.Relationship(c, who)
    end
    -- by what it is, and its personality's own (the most of it)
    Add(pool, lines[mood] or lines.nice, 2)
    if mood == "rude" then Add(pool, trait and trait.rude, 2)
    elseif mood == "nice" then Add(pool, trait and trait.nice, 2) end
    -- who it is
    if rel == "grudge" then
        pool = {}
        Add(pool, mood == "rude" and REL.grudgeRude or REL.grudgeNice, 1)
        Add(pool, mood == "rude" and (lines.rude) or nil, 1)
    elseif mood ~= "rude" then
        if rel == "newface" then Add(pool, REL.newface, 3)
        elseif rel == "best" then Add(pool, REL.best, 3)
        elseif rel == "friend" then Add(pool, REL.friend, 2)
        elseif rel == "acquaintance" and (p and (p.kind or 0) >= 1) then Add(pool, REL.regular, 1)
        elseif rel == "you" then Add(pool, REL.you, 1) end
        -- and how it feels today
        if mood == "nice" then Add(pool, MOOD_REACT[dayKey], 1) end
    end
    local line = Fresh(pool, "react:" .. name)
    if not line then return end
    Out("chatter:social:companion", LIFE.Fill(line, c, name, who), name, c)
    if not you and first then NS.companions.Moment(c, "m_twohearts", "Met " .. who) end
end

---------------------------------------------------------------------------
-- The world: now and then, less often than a hunter pet
---------------------------------------------------------------------------
local PRESET = { quiet = 0.4, calm = 0.7, normal = 1, chatty = 1.5 }
local lastKey, lastAny = {}, 0
local function InInstance() local inst, typ = IsInInstance(); return inst and (typ == "party" or typ == "raid") end
function LIFE.World(key, x)
    local db = DB()
    local name = NS.companions.Current()
    if not db or not name then return false end
    if db.react and db.react.world == false then return false end
    if InInstance() and db.dungeonTalk ~= "normal" then return false end
    local c = NS.companions.Get(name)
    if not c then return false end
    local now = GetTime()
    if lastKey[key] and now - lastKey[key] < 240 then return false end
    if now - lastAny < 75 then return false end
    -- your hunter pet just spoke up: let it have the moment
    if hooks.lastPetLine and now - (hooks.lastPetLine() or 0) < 20 then return false end
    local trait = LIFE.Personality(c)
    local mood = LIFE.Mood(c)
    local chance = 0.3 * (PRESET[db.talk] or 1) * (mood and mood.talk or 1)
    local group = (key == "critter" or key == "otherpet") and "social" or "world"
    if trait and trait.chance and trait.chance[group] then chance = chance * trait.chance[group] end
    local pool = {}
    Add(pool, WORLD[key], 1)
    Add(pool, WORLD_KIND[c.kind or ""] and WORLD_KIND[c.kind][key], 2)
    Add(pool, trait and trait.events and trait.events[key], 2)
    for _, e in ipairs(LIFE.Quirks(c)) do
        local qe = e.q.events and e.q.events[key]
        if qe then Add(pool, qe, 3); chance = chance * ((e.q.chance and e.q.chance[key]) or 1.5) end
    end
    if #pool == 0 or math.random() > math.min(1, chance) then return false end
    lastKey[key], lastAny = now, now
    local line = Fresh(pool, "world:" .. key)
    Out("chatter:event:companion", LIFE.Fill(line, c, name, nil, x), name, c)
    return true
end

-- watching for those moments (its own small watcher: it works for every class)
local w = CreateFrame("Frame")
for _, e in ipairs({ "ZONE_CHANGED_NEW_AREA", "PLAYER_UPDATE_RESTING", "PLAYER_TARGET_CHANGED", "UNIT_AURA" }) do pcall(w.RegisterEvent, w, e) end
local lastZone, lastFood = nil, 0
w:SetScript("OnEvent", function(_, e, unit)
    if not NS.companions.Current() then return end
    if e == "ZONE_CHANGED_NEW_AREA" then
        local z = Str(GetRealZoneText and GetRealZoneText())
        if z and z ~= lastZone then
            local was = lastZone; lastZone = z
            if was then C_Timer.After(4, function() LIFE.World("newzone", z) end) end
        end
    elseif e == "PLAYER_UPDATE_RESTING" then
        if IsResting and IsResting() then
            local where = Str(GetSubZoneText and GetSubZoneText()) or Str(GetRealZoneText and GetRealZoneText()) or "town"
            if where == "" then where = Str(GetRealZoneText()) or "town" end
            LIFE.World("town", where)
        end
    elseif e == "PLAYER_TARGET_CHANGED" then
        if not UnitExists("target") then return end
        local ctype = Str(UnitCreatureType and UnitCreatureType("target"))
        local tname = Str(UnitName("target"))
        if not tname then return end
        if ctype == "Critter" then LIFE.World("critter", tname:lower())
        elseif (ctype == "Non-combat Pet" and tname ~= NS.companions.Current())
            or (UnitPlayerControlled and UnitPlayerControlled("target") and not UnitIsPlayer("target") and not UnitIsUnit("target", "pet")) then
            LIFE.World("otherpet", tname)
        end
    elseif e == "UNIT_AURA" and unit == "player" then
        if GetTime() - lastFood < 300 or not (C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName) then return end
        for _, n in ipairs({ "Food", "Refreshment", "Food & Drink" }) do
            local ok, aura = pcall(C_UnitAuras.GetAuraDataBySpellName, "player", n, "HELPFUL")
            if ok and aura then lastFood = GetTime(); LIFE.World("eat"); return end
        end
    end
end)
-- the little things, and time together (once a minute)
local tick, minute = 0, 0
local wasSwim, wasMount, wasFall, fallStart, lastHour = false, false, false, 0, nil
w:SetScript("OnUpdate", function(_, elapsed)
    tick = tick + elapsed
    if tick < 0.25 then return end
    local dt = tick; tick = 0
    local name = NS.companions.Current()
    if not name then wasSwim, wasMount, wasFall = false, false, false return end
    local swim = IsSwimming and IsSwimming() or false
    if swim and not wasSwim then LIFE.World("swim") end
    wasSwim = swim
    local mount = IsMounted and IsMounted() or false
    if mount and not wasMount then LIFE.World("mount") end
    wasMount = mount
    local falling = IsFalling and IsFalling() or false
    if falling and not wasFall then fallStart = GetTime() end
    if wasFall and not falling and GetTime() - fallStart > 1.6 then LIFE.World("fall") end
    wasFall = falling
    minute = minute + dt
    if minute < 60 then return end
    minute = 0
    -- dawn and nightfall
    local h = GetGameTime and GetGameTime()
    if type(h) == "number" then
        if lastHour and lastHour ~= h then
            if h == 6 then LIFE.World("dawn") elseif h == 20 then LIFE.World("night") end
        end
        lastHour = h
    end
    -- a minute more together
    local c = NS.companions.Get(name)
    if c then
        c.together = (c.together or 0) + 1
        LIFE.Personality(c); LIFE.Mood(c)
        pcall(Reveal, c, name)
    end
end)
