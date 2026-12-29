-- Pawnder: personalities. Every pet gets one when Pawnder first meets it,
-- drawn from a pool weighted by its family (crocolisks are mostly sleepy
-- foodies, raptors mostly rascals...). You can change it on the Your Pet page.
--
-- voice: how it says everyone's lines. tags are added to the end of action
-- lines now and then (", grumbling"), pre/post to its spoken thoughts ("...",
-- " Hmph."); skip leaves lines alone that already have that word.
-- Each personality adds its own lines on top of everyone's: bubble chatter,
-- reactions to things it notices (events), to /pet and friends (nice), to
-- rude emotes (rude), and little stories. "chance" nudges how often it
-- speaks up per group (life, actions, world, social, memory).
-- Lines are fitted to the pet's body like all the others (paws -> claws...).
-- %n pet, %p you (or whoever is petting it), %x the thing it noticed.
local _, NS = ...

local P = {}
NS.PERSONALITY = P

P.order = { "sweet", "goof", "snooze", "foodie", "explorer", "brave", "shy", "grump", "diva", "rascal" }

-- family -> { personality = weight }; type is used when the family isn't listed
P.weights = {
    wolf = { brave = 4, goof = 3, sweet = 3, explorer = 2, rascal = 1 },
    hyena = { rascal = 4, goof = 3, foodie = 2, brave = 1 },
    cat = { diva = 4, rascal = 3, snooze = 3, shy = 1, foodie = 1 },
    bear = { foodie = 4, snooze = 3, sweet = 3, goof = 1 },
    boar = { grump = 4, brave = 3, foodie = 3, goof = 1 },
    crocolisk = { snooze = 4, foodie = 4, grump = 2, sweet = 2 },
    raptor = { rascal = 4, brave = 3, goof = 2, diva = 1 },
    turtle = { snooze = 3, sweet = 3, shy = 3, explorer = 1 },
    windserpent = { explorer = 4, diva = 2, goof = 2 },
    spider = { shy = 3, explorer = 3, rascal = 2, sweet = 1 },
    scorpid = { grump = 4, brave = 3, shy = 1 },
    crab = { grump = 3, shy = 3, goof = 2 },
    owl = { explorer = 3, diva = 2, snooze = 2, shy = 2 },
    carrionbird = { foodie = 4, grump = 3, rascal = 2 },
    tallstrider = { goof = 4, diva = 2, explorer = 2 },
    bat = { goof = 3, shy = 2, explorer = 2, diva = 1 },
    gorilla = { goof = 3, brave = 2, diva = 2, foodie = 2 },
    -- by type
    canine = { brave = 3, goof = 3, sweet = 3, explorer = 2 },
    feline = { diva = 3, rascal = 3, snooze = 2, shy = 1 },
    ursine = { foodie = 3, snooze = 3, sweet = 2 },
    reptile = { snooze = 3, foodie = 2, grump = 2, sweet = 1 },
    arthropod = { grump = 3, shy = 3, explorer = 1 },
    avian = { explorer = 3, diva = 2, goof = 2 },
    beast = { goof = 2, sweet = 2, foodie = 2, brave = 2 },
}

P.traits = {
    sweet = {
        voice = { tags = { ", then leans on %p", ", tail going", ", glancing up at %p" }, pre = nil, post = nil, skip = "lean" },
        name = "Sweetheart", blurb = "Loves everyone. Especially you. Mostly you.",
        chance = { social = 1.3 },
        chatter = {
            { "m_pawheart", "*leans its whole weight on %p's leg*" }, { "m_twohearts", "Best day. Every day is best day." },
            { "m_heart2", "*gazes up at %p with big soft eyes*" }, { "m_sparkleheart", "You're my favourite. Don't tell anyone." },
            { "m_purplehearts", "*rests its chin on %p's boot, sighing happily*" }, { "m_heartsparkle", "Is it hug o'clock?" },
        },
        nice = { "*melts into a happy little puddle.*", "*boops %p with its snoot, very gently.*", "*sighs the happiest sigh.*",
                 "*leans in for more, eyes closed.*" },
        rude = { "*looks so confused. Why would %p do that?*", "*forgives %p instantly. Too instantly.*" },
        events = {
            newzone = { "*finds a flower in %x and brings it to %p.*" },
            critter = { "*wants to be friends with the %x.*", "*wiggles politely at the %x.*" },
            eat = { "*shares its spot by the fire with %p.*" },
            dawn = { "*greets the morning with a big happy wiggle.*" },
            night = { "*curls up against %p to keep {pthem} warm.*" },
            town = { "*says hello to every single townsperson.*" },
            fall = { "*rushes over to give %p a get-well snuggle.*" },
            otherpet = { "*wants very badly to be friends with %x.*" },
        },
        stories = { camp = { { "*picks a soft spot right next to %p.*", "*scoots closer.*", "*scoots even closer. Perfect.*" } } },
    },
    goof = {
        voice = { tags = { ", then sneezes", ", tail spinning", ", then bounces in place" }, pre = nil, post = "!", skip = "sneez" },
        name = "Goofball", blurb = "Zoomies first, thinking later.",
        chance = { actions = 1.3, social = 1.2 },
        chatter = {
            { "m_sparklepaw", "*does a zoomie for no reason at all*" }, { "m_tornado", "*spins in a circle, then another*" },
            { "m_star", "Watch this. Watch. Are you watching?" }, { "m_butterfly", "*chases a butterfly and trips*" },
            { "m_rainbow", "*rolls in something, proudly*" }, { "m_interrobang", "*gets the hiccups*" },
        },
        nice = { "*flops over and wiggles all four paws in the air.*", "*bows playfully, then bounces around %p.*",
                 "*sneezes from sheer joy.*", "*does a happy little hop.*" },
        rude = { "*thinks it's a game and pounces on %p's boot.*", "*growls playfully back, tail going.*" },
        events = {
            fish = { "*tries to catch the bobber. Falls in.*", "*splashes at the water to help.*" },
            swim = { "*paddles in happy little circles.*" },
            fall = { "*jumps down after %p. On purpose. Wheee.*" },
            mount = { "*races the mount and pretends {he} won.*" },
            critter = { "*bows playfully at the %x. The %x is not impressed.*" },
            dance = { "*joins %x's dance with enthusiasm and zero rhythm.*" },
            newzone = { "*zooms around %x to see everything at once.*" },
            pose = { "*photobombs %p's picture.*" },
        },
        stories = { camp = { { "*spots its own tail.*", "*chases its own tail.*", "*catches it. Now what?*" } },
                    road = { { "*finds a stick.*", "*finds a bigger stick.*", "*carries both sticks, very proud.*" } } },
    },
    snooze = {
        voice = { tags = { ", yawning", ", eyes half closed", ", then yawns" }, pre = nil, post = " *yawn*", skip = "yawn" },
        name = "Sleepyhead", blurb = "Professional napper. Will wake up for snacks.",
        chance = { actions = 0.8, world = 0.9 },
        chatter = {
            { "m_zzz", "*yaaawns*" }, { "m_zzz", "Five more minutes..." }, { "m_zzz", "*naps standing up*" },
            { "m_sun", "*finds a sunbeam and claims it forever*" }, { "m_dots", "*blinks very slowly*" },
            { "m_zzz", "Is it nap time? It feels like nap time." },
        },
        nice = { "*falls asleep mid-pet.*", "*goes boneless and starts snoring.*", "*sighs a sleepy, happy sigh.*" },
        rude = { "*opens one eye at %p, then closes it again.*", "*grumbles and rolls over.*" },
        events = {
            fish = { "*naps beside %p. Fishing is very relaxing.*", "*snores softly next to the bobber.*" },
            dungeon = { "*yawns at the spooky shadows of %x.*" },
            mount = { "*sighs and jogs after the mount. So much running.*" },
            dawn = { "*refuses to acknowledge the morning.*" },
            night = { "*is already asleep.*" },
            eat = { "*eats lying down. Efficient.*" },
            town = { "*finds a warm doorstep and flops on it.*" },
            swim = { "*floats on its back, eyes half closed.*" },
        },
        stories = { camp = { { "*lies down.*", "*lies down more.*", "*is now technically a rug.*" },
                             { "*dozes off.*", "*twitches its paws, dreaming of snacks.*", "*wakes up with a little snort.*" } } },
    },
    foodie = {
        voice = { tags = { ", licking its lips", ", nose twitching", ", then sniffs for snacks" }, pre = nil, post = " ...Snack?", skip = "snack" },
        name = "Foodie", blurb = "Every moment is a snack opportunity.",
        chance = { actions = 1.2 },
        chatter = {
            { "m_ham", "Snack? Snack. Snack!" }, { "m_whereham", "*sniffs %p's pockets hopefully*" },
            { "m_bone", "*dreams of a bone the size of a house*" }, { "m_fish", "Is that... fish I smell?" },
            { "m_ham", "*licks its lips at nothing*" }, { "m_whereham", "Remember that one snack? I do." },
        },
        nice = { "*checks %p's hand for treats.*", "*accepts the pets. Also accepts treats.*", "*nuzzles %p's food pouch.*" },
        rude = { "*sulks. Only a snack can fix this.*", "*stares at %p and the treat bag, pointedly.*" },
        events = {
            fish = { "*waits beside %p with its napkin on. Metaphorically.*", "*knows exactly which fish {he} wants.*",
                     "*sits beside the bait bucket, waiting for the first fish.*", "*stares at the bobber, licking its lips.*",
                     "*inches closer every time the bobber dips.*", "*lies down with its chin on %p's boot, eyes on the water.*" },
            catch = { "*sits right in front of %p and stares at the %x.*", "*puts a paw on %p's knee. The %x. Please.*",
                      "*drools at the %x.*", "*follows the %x with its whole head.*",
                      "*whines softly until %p looks, then looks at the %x.*", "*licks its lips at the %x, then at %p.*",
                      "*sits, lies down, rolls over, sits again. Every trick {he} knows. For the %x.*",
                      "*brings %p a stick to trade for the %x.*", "*nudges the %x, then nudges %p, then the %x again.*",
                      "*does its very best begging face at the %x.*" },
            herb = { "*samples the herbs. Not snacks.*" },
            skin = { "*hovers. Close. Closer.*" },
            eat = { "*watches every bite with enormous eyes.*", "*does its best begging face.*" },
            merchant = { "*presses its nose to the merchant's food basket.*" },
            critter = { "*looks at the %x and thinks about lunch.*" },
            town = { "*follows its nose straight to the nearest kitchen.*" },
            newzone = { "*sniffs out every snack %x has to offer.*" },
            bossdown = { "*wonders if %x left any snacks behind.*" },
        },
        stories = { camp = { { "*sniffs the air.*", "*smells food somewhere.*", "*sits by %p's pack, waiting very patiently.*" } } },
    },
    explorer = {
        voice = { tags = { ", ears up", ", nose working", ", looking all around" }, pre = nil, post = nil, skip = "sniff" },
        name = "Explorer", blurb = "What's over there? And there? And THERE?",
        chance = { world = 1.4 },
        chatter = {
            { "m_magnify", "*investigates a very interesting rock*" }, { "m_pawprints", "What's over that hill?" },
            { "m_question", "*sniffs a mysterious hole*" }, { "m_eye", "*stares into the distance, planning*" },
            { "m_butterfly", "*follows a butterfly to see where it goes*" }, { "m_pawquestion", "Have we been here before?" },
        },
        nice = { "*accepts a quick pet, then trots off to look at something.*", "*leans in, eyes on the horizon.*" },
        rude = { "*decides to go explore somewhere %p isn't.*" },
        events = {
            newzone = { "*tries to sniff every part of %x at once.*", "*bounces ahead into %x.*", "*memorises every smell in %x.*" },
            dungeon = { "*peeks into every corner of %x.*" },
            critter = { "*follows the %x to see where it lives.*" },
            fish = { "*wanders off to explore the shoreline.*" },
            rare = { "*has never seen anything like %x.*" },
            swim = { "*dives to see what's on the bottom.*" },
            fall = { "*finds the edge of the world. Interesting.*" },
            town = { "*wants to see every street in town.*" },
        },
        stories = { road = { { "*veers off the road.*", "*sniffs a mysterious bush.*", "*comes back with a leaf stuck to its head.*" } } },
    },
    brave = {
        voice = { tags = { ", chest out", ", ears forward", ", standing tall" }, pre = nil, post = nil, skip = "tall" },
        name = "Brave Heart", blurb = "Small fears, big heart. Will defend you from squirrels.",
        chance = { world = 1.2 },
        chatter = {
            { "m_crown", "I'll protect you." }, { "m_eye", "*stands guard, chest puffed*" },
            { "m_star", "Nothing gets past me." }, { "m_glowpaw", "*patrols around %p in a careful circle*" },
            { "m_bang", "*hears a twig snap and gets ready*" }, { "m_thumbsup", "All clear!" },
        },
        nice = { "*sits up proudly for the pets.*", "*accepts the pets like a medal.*", "*thumps its tail, chest out.*" },
        rude = { "*stands its ground, ears up.*", "*gives %p a very stern look.*" },
        events = {
            dungeon = { "*marches into %x first.*", "*plants itself in front of %p in %x.*" },
            boss = { "*steps right in front of %p to face %x.*" },
            bossdown = { "*poses heroically over %x.*" },
            rare = { "*places itself between %p and %x.*" },
            fall = { "*checks the landing zone for dangers.*" },
            night = { "*takes first watch.*" },
            critter = { "*bravely protects %p from the %x.*" },
            afterdeath = { "*keeps %p in sight at all times now.*" },
        },
        stories = { camp = { { "*hears something.*", "*stands up, alert.*", "*pounces. It was a leaf. {He} defeats the leaf anyway.*" } } },
    },
    shy = {
        voice = { tags = { ", glancing back at %p", ", staying close to %p", ", ears low" }, pre = "...", post = nil, skip = "hide" },
        name = "Shy Bean", blurb = "Very sweet once it knows you. Takes a while.",
        chance = { social = 0.7 },
        chatter = {
            { "m_heart2", "*peeks out from behind %p*" }, { "m_dots", "..." }, { "m_tear", "*hides from a loud noise*" },
            { "m_pawheart", "*presses very close to %p*" }, { "m_question2", "Is it safe?" },
            { "m_heart", "*does a tiny, quiet happy wiggle*" },
        },
        nice = { "*freezes, then leans in very slowly.*", "*hides its face, but its tail is going.*",
                 "*makes the tiniest happy noise.*" },
        rude = { "*hides behind %p's legs.*", "*shrinks down very small.*" },
        events = {
            town = { "*walks so close to %p {hes} practically underfoot.*", "*hides from the crowds.*" },
            dungeon = { "*tucks itself against %p in %x.*" },
            newzone = { "*peeks into %x from behind %p.*" },
            otherpet = { "*hides. Why is %x saying its name?*" },
            critter = { "*is a little scared of the %x.*" },
            boss = { "*shakes, but stays by %p.*" },
            named = { "*hides. Why is %x saying its name?*" },
            merchant = { "*waits outside. People are a lot.*" },
        },
        stories = { camp = { { "*watches a moth.*", "*watches the moth come closer.*", "*hides behind %p from the moth.*" } } },
    },
    grump = {
        voice = { tags = { ", grumbling", ", with a huff", ", grumbling under its breath" }, pre = nil, post = " Hmph.", skip = "grumbl" },
        name = "Grump", blurb = "Hates everything. Except you. Won't admit it.",
        chance = { social = 0.8 },
        chatter = {
            { "m_huff", "*huffs*" }, { "m_anger", "Too sunny." }, { "m_huff", "Too rainy. Too everything." },
            { "m_dots", "*side-eyes a butterfly*" }, { "m_heart2", "*sits next to %p. Not because {he} likes {pthem}.*" },
            { "m_anger", "Hmph." },
        },
        nice = { "*grumbles, but doesn't move away.*", "*allows it. This once.*", "*pretends to hate it. Tail says otherwise.*" },
        rude = { "*grumbles at %p. Expected, honestly.*", "*turns around and sits with its back to %p.*" },
        events = {
            fish = { "*grumbles about how long fishing takes.*" },
            swim = { "*grumbles all the way across the water.*" },
            critter = { "*glares at the %x until it leaves.*" },
            town = { "*grumbles at the noise of the city.*" },
            dawn = { "*grumbles at the sun for being up so early.*" },
            dance = { "*refuses to look at %x's dancing.*" },
            newzone = { "*sniffs %x and decides {he} doesn't like it. Or anywhere.*" },
            bossdown = { "*sniffs at %x. Could've been tougher.*" },
        },
        stories = { camp = { { "*lies down facing away from %p.*", "*scoots backward, slowly.*", "*is now touching %p. By accident.*" } } },
    },
    diva = {
        voice = { tags = { ", chin held high", ", tail held high", ", with a flick of its tail" }, pre = nil, post = nil, skip = "pose" },
        name = "Diva", blurb = "Main character. Very fluffy about it.",
        chance = { actions = 1.1 },
        chatter = {
            { "m_crown", "Am I not magnificent?" }, { "m_star", "*poses in the best light*" },
            { "m_sparkleheart", "*admires its own reflection*" }, { "m_huff", "Ugh. Mud." },
            { "m_crown", "*waits for applause*" }, { "m_heartsparkle", "*grooms one perfect patch of fur*" },
        },
        nice = { "*accepts the adoration as {he} deserves.*", "*poses so %p can admire {him} properly.*",
                 "*purrs like {hes} on stage.*" },
        rude = { "*is SHOCKED. Shocked!*", "*turns its nose up at %p and stalks off.*" },
        events = {
            swim = { "*complains about the state of its fur.*" },
            fall = { "*lands gracefully and checks if anyone saw.*" },
            pose = { "*finds its best angle immediately.*", "*was born for this picture.*" },
            town = { "*struts through town like it's a parade.*" },
            critter = { "*ignores the %x. Beneath {him}.*" },
            epic = { "*is sure the shiny thing is for {him}.*" },
            dance = { "*shows %x how dancing is really done.*" },
            bossdown = { "*takes a bow over %x.*" },
        },
        stories = { town = { { "*struts past the townsfolk.*", "*waits to be admired.*", "*is admired. Satisfied.*" } } },
    },
    rascal = {
        voice = { tags = { ", tail swishing", ", eyeing %p's pack", ", then darts off" }, pre = nil, post = nil, skip = "steal" },
        name = "Rascal", blurb = "Mischief in a fur coat.",
        chance = { actions = 1.2, world = 1.1 },
        chatter = {
            { "m_question", "*tries to look innocent*" }, { "m_bone", "*hides something. You didn't see that.*" },
            { "m_interrobang", "*steals %p's glove and runs*" }, { "m_eye", "*plots something*" },
            { "m_rainbow", "*knocks something over on purpose*" }, { "m_pawquestion", "Wasn't me." },
        },
        nice = { "*steals a kiss, then steals %p's glove.*", "*wiggles happily, and also unties %p's boot.*",
                 "*nibbles %p's sleeve, very pleased.*" },
        rude = { "*plots revenge.*", "*steals %p's glove in retaliation.*" },
        events = {
            fish = { "*eyes %p's bait bucket. Just a nibble.*", "*steals a worm from %p's bait.*" },
            merchant = { "*sniffs the merchant's wares a little too closely.*" },
            critter = { "*sneaks up on the %x.*" },
            town = { "*makes off with a bread roll. Probably.*" },
            herb = { "*digs up the flowers %p didn't pick.*" },
            trap = { "*pokes the trap. Just to see.*" },
            newzone = { "*finds trouble in %x within seconds.*" },
            stable = { "*tries to steal the stable master's apple.*" },
        },
        stories = { camp = { { "*waits until %p looks away.*", "*sneaks over to %p's pack.*", "*is caught. Wags innocently.*" } },
                    road = { { "*picks up something shiny.*", "*hides it.*", "*refuses to say where.*" } } },
    },
}

---------------------------------------------------------------------------
-- How each personality changes its relationships:
-- friendRate: how fast other players become friends (1 = normal)
-- loyalFriends: once a friend, rudeness only stings half as much
-- grudgeAt: deaths to one gang or one enemy (by name) before it holds a grudge
-- favMin: meals of one food before it picks a favourite
-- traitChance on events (in Pawnder_Events.lua) covers jealousy and begging
---------------------------------------------------------------------------
local REL = {
    sweet = { friendRate = 1.5 }, goof = { friendRate = 1.2 }, snooze = { friendRate = 0.9 },
    foodie = { favMin = 3 }, explorer = { friendRate = 1.1 }, brave = { grudgeAt = 2 },
    shy = { friendRate = 0.6, loyalFriends = true }, grump = { friendRate = 0.4, loyalFriends = true, grudgeAt = 2 },
    diva = { friendRate = 0.8 }, rascal = { friendRate = 1.1 },
}
for k, r in pairs(REL) do for f, v in pairs(r) do P.traits[k][f] = v end end

-- Jealous lines and anniversary lines by personality
local EXTRA = {
    sweet = { jealous = { "*squeezes in between %p and the %x and leans on both.*" },
              anniversary = { "*leans its whole weight on %p for a very long time.*", "*brings %p a flower. One year.*" } },
    goof = { jealous = { "*flops over right in front of %p, blocking the %x.*" },
             anniversary = { "*does a full lap of zoomies around %p.*", "*rolls in the grass, paws in the air, for a full minute.*" } },
    snooze = { jealous = { "*sighs and lies down on %p's feet so the %x can't get close.*" },
               anniversary = { "*curls up against %p for an extra long nap.*" } },
    foodie = { jealous = { "*stares at the %x, then at %p's food pouch.*" },
               anniversary = { "*sniffs around %p's pack for the anniversary cake.*", "*sits by the fire, waiting for a celebration snack.*" } },
    explorer = { jealous = { "*trots off, then looks back to see if %p is following.*" },
                 anniversary = { "*brings %p something {he} found on its travels.*" } },
    brave = { jealous = { "*stands guard between %p and the %x.*" },
              anniversary = { "*sits at %p's side, chest out, keeping watch.*" } },
    shy = { jealous = { "*watches %p and the %x from behind a rock.*" },
            anniversary = { "*leans against %p, just a little longer than usual.*" } },
    grump = { jealous = { "*turns its back on %p and the %x. Very loudly.*" },
              anniversary = { "*sits next to %p. Stays there. Doesn't say anything about it.*" } },
    diva = { jealous = { "*stalks off and waits to be called back.*", "*sits between %p and the %x, chin held high.*" },
             anniversary = { "*waits for its anniversary present.*", "*sits up and waits for %p to notice what day it is.*" } },
    rascal = { jealous = { "*steals the %x's spot next to %p.*" },
               anniversary = { "*brings %p a present. It's %p's own glove.*" } },
}
for k, ev in pairs(EXTRA) do
    for key, lines in pairs(ev) do P.traits[k].events[key] = lines end
end

---------------------------------------------------------------------------
-- Quirks: two little oddities per pet, on top of its personality. They show
-- in how it acts from the start and get named later (after about 4 and 10
-- hours together). events/stories add lines like a personality does;
-- chance makes an event more (or less) likely; target / critter / afterFight
-- are their own little moments.
---------------------------------------------------------------------------
P.quirks = {
    murlocs = { name = "Scared of murlocs", blurb = "Mrglglgl? No thank you.",
        target = "murloc", lines = { "*hides behind %p at the sight of %x.*", "*backs away from %x, ears flat.*",
                                     "*whimpers at %x and presses against %p.*" } },
    collector = { name = "Collector", blurb = "Brings you little treasures after fights.",
        afterFight = { "*drops a pebble at %p's feet.*", "*brings %p a shiny button.*", "*presents %p with a feather.*",
                       "*drops a bone at %p's feet and waits.*", "*brings %p a very ordinary stick.*" } },
    sneezy = { name = "Sneezy", blurb = "Flowers. Achoo.",
        chance = { herb = 3, town = 1.2 },
        events = { herb = { "*sneezes. And sneezes. And sneezes.*", "*sneezes so hard {he} sits down.*" },
                   newzone = { "*sneezes at the air of %x.*" } } },
    waterlover = { name = "Water baby", blurb = "Every lake is an invitation.", avoid = "waterhater",
        chance = { swim = 3, fish = 1.5 },
        events = { swim = { "*dives in with a huge splash.*", "*swims circles around %p.*" },
                   fish = { "*jumps into the water. So much for the fish.*", "*wades out to sit next to the bobber.*" } } },
    waterhater = { name = "Hates water", blurb = "Water is for drinking. Only.", avoid = "waterlover",
        chance = { swim = 3 },
        events = { swim = { "*paddles with its head held as high as possible.*", "*shakes itself off the moment {hes} out, glaring.*" },
                   fish = { "*sits well back from the water's edge.*" } } },
    nightowl = { name = "Night owl", blurb = "Wide awake when the stars come out.", avoid = "earlybird",
        chance = { night = 3, dawn = 0.5 },
        events = { night = { "*sings to the moon.*", "*perks up and wanders around, wide awake.*" } } },
    earlybird = { name = "Early riser", blurb = "Greets every sunrise.", avoid = "nightowl",
        chance = { dawn = 3, night = 0.5 },
        events = { dawn = { "*greets the sunrise with a long, happy stretch.*", "*sits and watches the sun come up.*" } } },
    squirrels = { name = "Squirrel nemesis", blurb = "They know what they did.",
        critter = "squirrel", lines = { "*stares down the %x. It knows what it did.*", "*chases the %x up a tree, then sits at the bottom.*",
                                        "*growls at the %x. This isn't over.*" } },
    frogs = { name = "Frog friend", blurb = "Loves every frog it meets.",
        critter = { "frog", "toad" }, lines = { "*lies down nose to nose with the %x.*", "*follows the %x, hopping a little.*",
                                                "*nudges the %x gently.*" } },
    leader = { name = "Trailblazer", blurb = "Always walks a few steps ahead.", avoid = "dawdler",
        stories = { road = { { "*trots out in front.*", "*looks back to make sure %p is following.*", "*trots on ahead again.*" } } } },
    dawdler = { name = "Dawdler", blurb = "Stops to smell everything.", avoid = "leader",
        stories = { road = { { "*stops to sniff a flower.*", "*stops to sniff a rock.*", "*runs to catch up with %p.*" } } } },
    mountsulk = { name = "Mount sulker", blurb = "Takes it personally when you ride.",
        chance = { mount = 3 },
        events = { mount = { "*sighs at the mount and trots behind, sulking.*", "*gives the mount a long look.*" } } },
    bellyup = { name = "Belly sleeper", blurb = "Sleeps on its back, paws in the air.",
        stories = { camp = { { "*lies down.*", "*rolls onto its back.*", "*falls asleep, paws in the air.*" } } } },
    shadow = { name = "Your shadow", blurb = "Never more than a step away.",
        chance = { social = 1.2 },
        stories = { camp = { { "*sits exactly where %p sits.*", "*moves when %p moves.*" } },
                    town = { { "*follows %p into every shop.*", "*waits right at the door.*" } } } },
}
P.quirkOrder = { "murlocs", "collector", "sneezy", "waterlover", "waterhater", "nightowl", "earlybird", "squirrels",
                 "frogs", "leader", "dawdler", "mountsulk", "bellyup", "shadow" }

---------------------------------------------------------------------------
-- Daily moods: each day it wakes up a little different, nudged by its
-- personality. talk: how much it speaks up; chatter: extra bubble thoughts.
---------------------------------------------------------------------------
P.moods = {
    bright = { name = "Bright-eyed", talk = 1.1, chatter = { { "m_sun", "Good day. I can tell." }, { "m_sparklepaw", "*bounces on its toes*" } } },
    cozy = { name = "Cozy", talk = 0.9, chatter = { { "m_pawheart", "*snuggles into %p's side*" }, { "m_zzz", "Warm. Nice." } } },
    silly = { name = "Silly", talk = 1.3, chatter = { { "m_tornado", "*chases its own tail*" }, { "m_rainbow", "*rolls over for no reason*" } } },
    grumpy = { name = "Grumpy", talk = 0.8, chatter = { { "m_huff", "*huffs at nothing*" }, { "m_anger", "Not today." } } },
    restless = { name = "Restless", talk = 1.3, chatter = { { "m_pawprints", "Let's go. Let's GO." }, { "m_tornado", "*paces back and forth*" } } },
    clingy = { name = "Clingy", talk = 1.1, chatter = { { "m_twohearts", "*won't leave %p's side*" }, { "m_pawheart", "*leans on %p every time {he} stops*" } } },
    sleepy = { name = "Sleepy", talk = 0.7, chatter = { { "m_zzz", "*yaaawns*" }, { "m_zzz", "*naps whenever %p stops*" } } },
}
P.moodWeights = {
    default = { bright = 3, cozy = 3, silly = 2, grumpy = 1, restless = 2, clingy = 2, sleepy = 2 },
    sweet = { cozy = 4, clingy = 4, bright = 3, silly = 1, sleepy = 1 },
    goof = { silly = 5, restless = 3, bright = 3, cozy = 1 },
    snooze = { sleepy = 5, cozy = 4, bright = 1 },
    foodie = { bright = 2, cozy = 3, restless = 2, grumpy = 1, sleepy = 2 },
    explorer = { restless = 5, bright = 4, silly = 1 },
    brave = { bright = 4, restless = 3, clingy = 1, cozy = 1 },
    shy = { clingy = 5, cozy = 3, sleepy = 1, bright = 1 },
    grump = { grumpy = 5, sleepy = 2, cozy = 1, bright = 1 },
    diva = { bright = 3, grumpy = 2, silly = 2, clingy = 2 },
    rascal = { silly = 4, restless = 4, bright = 2 },
}
