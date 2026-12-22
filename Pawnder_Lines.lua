-- Pawnder chatter lines.
-- Each line is { icon, text }. %n = your pet's name, %p = your name.
-- Moods: happy, content (getting peckish), unhappy. "any" lines can show in
-- any mood except unhappy. Families can also have victory / eating / hungry
-- lines (plain text) that flavour those thoughts.
-- Edit freely: lines are picked family first, then type, then generic.
local _, ns = ...

local L = {}
ns.LINES = L

---------------------------------------------------------------------------
-- Generic: any pet
---------------------------------------------------------------------------
L.generic = {
    any = {
        { "m_dots", "..." },
        { "m_question", "Where are we going?" },
        { "m_leaf", "*watches a leaf blow by*" },
        { "m_pawprints", "Tracks! Fresh ones." },
        { "m_eye", "Keeping watch, %p." },
        { "m_butterfly", "Butterfly. Must... not... chase..." },
    },
    happy = {
        { "m_heart", "Best day ever." },
        { "m_sun", "Nice weather for a hunt." },
        { "m_pawheart", "*nuzzles %p*" },
        { "m_sparklepaw", "We make a good team." },
    },
    content = {
        { "m_whereham", "Is it snack time yet?" },
        { "m_ham", "I smell dinner somewhere..." },
        { "m_dots", "*stomach gurgles*" },
    },
    unhappy = {
        { "m_rain", "*sigh*" },
        { "m_broken", "Nobody feeds me." },
        { "m_huff", "Hmph." },
        { "m_tear", "*sad whimper*" },
    },
}

---------------------------------------------------------------------------
-- Types: broad personality shared by related families
---------------------------------------------------------------------------
L.types = {
    canine = {
        any = {
            { "howl", "Aroo?" },
            { "m_bone", "Bury it, dig it up, bury it again. Perfect plan." },
            { "m_pawprints", "*sniffs every single tree*" },
        },
        happy = {
            { "m_heart", "*tail wagging intensifies*" },
            { "m_bone", "Throw something. Anything." },
        },
        content = { { "m_ham", "*stares at your bags meaningfully*" } },
        unhappy = { { "m_tear", "*puppy eyes at maximum*" } },
    },
    feline = {
        any = {
            { "m_bird", "*chatters at a bird*" },
            { "m_zzz", "Sun spot. Mine now." },
            { "m_eye", "I saw that. I see everything." },
        },
        happy = {
            { "m_hearts_pink", "*purrs like a small engine*" },
            { "m_heart2", "*slow blink at %p*" },
        },
        content = { { "m_fish", "Fish would be acceptable." } },
        unhappy = {
            { "m_anger", "*knocks something off a ledge*" },
            { "m_huff", "I'm ignoring you now." },
        },
    },
    ursine = {
        any = {
            { "m_zzz", "Is it hibernation season? It feels like hibernation season." },
            { "m_leaf", "*scratches back on a tree*" },
        },
        happy = { { "m_heart", "*big bear hug*" } },
        content = { { "m_fish", "Did someone say salmon?" } },
        unhappy = { { "m_huff", "*grumbling rumble*" } },
    },
    beast = { -- boars, gorillas
        any = {
            { "m_grass", "*snuffles in the dirt*" },
            { "m_bang", "Charge first, think later." },
        },
        happy = { { "m_glowpaw", "Feeling mighty today." } },
        content = { { "m_whereham", "*snorts at your bags*" } },
        unhappy = { { "m_anger", "*paws the ground angrily*" } },
    },
    reptile = {
        any = {
            { "m_sun", "*basks*" },
            { "m_eye", "*unblinking stare*" },
            { "m_dots", "Cold-blooded. Not cold-hearted." },
        },
        happy = { { "m_sun", "Warm rocks. Good master. Life is complete." } },
        content = { { "m_ham", "*flicks tongue hungrily*" } },
        unhappy = { { "m_huff", "*hisses quietly*" } },
    },
    arthropod = { -- spiders, scorpids, crabs
        any = {
            { "m_dots", "*polite clicking*" },
            { "m_question2", "Too many legs? There is no such thing." },
        },
        happy = { { "m_heart", "*happy clicking*" } },
        content = { { "m_ham", "*clicks hungrily*" } },
        unhappy = { { "m_anger", "*angry clicking*" } },
    },
    avian = { -- owls, carrion birds, tallstriders, bats
        any = {
            { "m_bird", "Friend? Rival? Snack?" },
            { "m_leaf", "*preens*" },
        },
        happy = { { "m_sun", "*fluffs up happily*" } },
        content = { { "m_whereham", "*pecks at your bag*" } },
        unhappy = { { "m_rain", "*ruffled feathers*" } },
    },
}

---------------------------------------------------------------------------
-- Families: the pet's own voice. Keys are the family name in lower case
-- with spaces removed ("Carrion Bird" -> "carrionbird").
---------------------------------------------------------------------------
L.families = {
    wolf = { type = "canine",
        any = {
            { "howl", "The moon isn't out, but I'm practising." },
            { "m_pawprints", "You're my pack now, %p." },
            { "m_rabbit", "Rabbit. RABBIT." },
            { "m_eye", "I'll take the left flank." },
        },
        happy = {
            { "m_pawheart", "Pack leader is the best pack leader." },
            { "howl", "AROOOOO! *happy howl*" },
        },
        content = { { "m_bone", "A bone wouldn't hurt..." } },
        unhappy = { { "m_tear", "Lone wolf life isn't for me..." }, { "howl", "*mournful howl*" } },
        victory = { "The pack eats tonight!", "Hunt complete.", "Good teamwork, %p." },
        eating = { "*wolfs it down*", "Pack feast!", "*crunch crunch*" },
        hungry = { "My stomach is howling.", "Pack needs meat." },
    },
    cat = { type = "feline",
        any = {
            { "m_squirrel", "That squirrel thinks it's safe." },
            { "m_zzz", "Nap #14 of the day." },
            { "m_butterfly", "*pounce* ...missed. I meant to miss." },
            { "m_eye", "I'm not following you. We're going the same way." },
        },
        happy = {
            { "m_hearts_pink", "Fine. You may pet me. Once." },
            { "m_crown", "Do you realise you're walking a royal?" },
        },
        content = { { "m_fish", "My bowl is a tragedy." } },
        unhappy = {
            { "m_anger", "I'm writing a strongly worded hiss." },
            { "m_huff", "You call this service?" },
        },
        victory = { "Too easy.", "I barely tried.", "*licks paw casually*" },
        eating = { "*delicate nibbling*", "Acceptable.", "Finally, proper service." },
        hungry = { "My bowl is empty and so is my patience.", "Feed me or face the consequences." },
    },
    bear = { type = "ursine",
        any = {
            { "m_fish", "I could catch a fish with my face." },
            { "m_leaf", "Berries? I smell berries." },
            { "m_zzz", "*enormous yawn*" },
        },
        happy = { { "m_heart", "*happy bear wiggle*" }, { "m_sun", "Big strong bear. Happy bear." } },
        content = { { "diet_fruit", "Berries would be nice..." } },
        unhappy = { { "m_huff", "Grumpy bear is grumpy." } },
        victory = { "Bear wins.", "*stands up proudly*", "That was a good scuffle." },
        eating = { "*messy munching*", "Om nom nom.", "Bear fuel." },
        hungry = { "Bear is a hungry bear.", "I could eat a whole river of fish." },
    },
    boar = { type = "beast",
        any = {
            { "diet_fungus", "I smell truffles. Somewhere. Under everything." },
            { "m_grass", "*rolls in the mud*" },
            { "m_bang", "Point me at something. I'll run into it." },
        },
        happy = { { "m_glowpaw", "*happy snort*" }, { "m_heart", "*happy oinking*" } },
        content = { { "m_whereham", "Don't look at me like that, I'm not the ham." } },
        unhappy = { { "m_anger", "Stubborn mode: on." }, { "m_huff", "*angry snorting*" } },
        victory = { "Flattened!", "*triumphant snort*", "Again! Again!" },
        eating = { "*crunchy snorting*", "Mushroom!", "*happy grunts*" },
        hungry = { "Truffle time?", "My snout is empty." },
    },
    crocolisk = { type = "reptile",
        any = {
            { "m_eye", "*lurks*" },
            { "m_dots", "I've been around for a very long time." },
            { "m_fish", "Fish. Swimming. Unaware." },
            { "m_zzz", "*pretends to be a log*" },
        },
        happy = { { "m_sun", "*contented jaw creak*" }, { "m_heart", "That's my favourite master." } },
        content = { { "m_fish", "*eyes the river*" } },
        unhappy = { { "m_huff", "*long, ancient sigh*" } },
        victory = { "Snap.", "*death roll*", "Patience pays." },
        eating = { "*swallows whole*", "*crunch*", "Gulp." },
        hungry = { "I could wait all day. I'd rather not.", "Feed the log, %p." },
    },
    raptor = { type = "reptile",
        any = {
            { "m_bulb", "I've figured out how doors work." },
            { "m_eye", "*tilts head, studying you*" },
            { "dash", "Fast. Faster. Fastest." },
        },
        happy = { { "m_glowpaw", "*excited chirping*" } },
        content = { { "m_ham", "*sniffs the air hungrily*" } },
        unhappy = { { "m_anger", "*sharp warning screech*" } },
        victory = { "*victory screech*", "Clever hunter.", "Outsmarted." },
        eating = { "*tears into it*", "*excited chirps*", "Fresh!" },
        hungry = { "Hunt. Now.", "I'm planning my next meal. It might be you." },
    },
    turtle = { type = "reptile",
        any = {
            { "shell", "Home is where the shell is." },
            { "m_dots", "Slow down, %p. Smell the... everything." },
            { "m_leaf", "*chews a leaf very slowly*" },
        },
        happy = { { "m_sun", "Ahh. Tranquillity." } },
        content = { { "diet_fruit", "A slice of fruit would be lovely." } },
        unhappy = { { "shell", "*retreats into shell*" } },
        victory = { "Slow and steady.", "*nods wisely*", "Patience." },
        eating = { "*slow, contented chewing*", "Mmmm.", "Lovely." },
        hungry = { "Hunger is a slow journey.", "I'd like a snack. Eventually." },
    },
    windserpent = { type = "reptile",
        any = {
            { "m_tornado", "The wind whispers. Mostly about you." },
            { "dash", "*crackles with static*" },
            { "m_sun", "Sky's clear. Perfect for gliding." },
        },
        happy = { { "m_rainbow", "*joyful loop-de-loop*" } },
        content = { { "m_fish", "*hovers hopefully*" } },
        unhappy = { { "m_tornado", "*stormy mood*" } },
        victory = { "Struck down!", "*electric hiss*", "Lightning never misses." },
        eating = { "*crackling crunch*", "*zap* Delicious." },
        hungry = { "My sparks are fading. Snack?", "Feed the storm." },
    },
    spider = { type = "arthropod",
        any = {
            { "m_dots", "I made you a web. It's in your bag. Don't look." },
            { "m_eye", "All eight eyes on you, %p." },
            { "m_bird", "That bird would fit nicely in a web." },
        },
        happy = { { "m_hearts_pink", "Eight legs, one heart. All yours." } },
        content = { { "m_ham", "Is there anything... wriggly to eat?" } },
        unhappy = { { "m_anger", "*sharpens fangs ominously*" } },
        victory = { "Wrapped up.", "*skitters happily*", "Caught in my web." },
        eating = { "*slurp*", "Don't watch me eat.", "*clicks*" },
        hungry = { "My web is empty.", "I'd eat a fly. Or a whole adventurer." },
    },
    scorpid = { type = "arthropod",
        any = {
            { "m_sun", "Too much grass here. Where's the sand?" },
            { "claws", "*click click*" },
            { "m_bulb", "Stinger polished. Ready." },
        },
        happy = { { "m_heart", "*gentle tail wave*" } },
        content = { { "m_whereham", "*clicks pincers at your bag*" } },
        unhappy = { { "m_anger", "Don't make me sting you, %p." } },
        victory = { "Stung!", "*tail flourish*", "Poison works." },
        eating = { "*crunch crunch*", "*happy pincer clicks*" },
        hungry = { "Pincers. Empty.", "Something crunchy, please." },
    },
    crab = { type = "arthropod",
        any = {
            { "shell", "I walk sideways. You walk wrong." },
            { "claws", "*pinch pinch*" },
            { "m_fish", "Smells like the sea... no wait, that's me." },
        },
        happy = { { "m_heart", "*happy bubbles*" } },
        content = { { "m_fish", "A little fish, please?" } },
        unhappy = { { "claws", "*pinches you*" } },
        victory = { "Pinched!", "*sideways victory dance*", "Claws win." },
        eating = { "*snip snip crunch*", "*bubbles happily*" },
        hungry = { "Tide's out. So is dinner.", "*clicks claws at your bag*" },
    },
    owl = { type = "avian",
        any = {
            { "m_eye", "Who? ...Who? ...Never mind." },
            { "m_bulb", "I've been thinking about the nature of the hunt." },
            { "m_zzz", "Is it night yet?" },
        },
        happy = { { "m_star", "A wise choice, keeping me around." } },
        content = { { "m_rabbit", "*eyes a small rodent*" } },
        unhappy = { { "m_huff", "Disappointing. Most disappointing." } },
        victory = { "As predicted.", "*smug hoot*", "Wisdom prevails." },
        eating = { "*thoughtful munching*", "Hoo-ray." },
        hungry = { "A wise owl knows when to eat. Now.", "Mice. Any mice?" },
    },
    carrionbird = { type = "avian",
        any = {
            { "m_eye", "Is that one dead? Asking for a friend." },
            { "ghost", "Everything dies. Then I eat it." },
            { "m_dots", "*circles overhead*" },
        },
        happy = { { "m_heart", "You're my favourite living thing." } },
        content = { { "m_ham", "Leftovers? I love leftovers." } },
        unhappy = { { "m_rain", "*dramatic squawk*" } },
        victory = { "Dinner is served.", "*pleased cawing*", "Don't let it go to waste." },
        eating = { "*gobble gobble*", "*tears happily*", "Delicious decay." },
        hungry = { "I'm hungry enough to wait for you, %p.", "Anything dead nearby?" },
    },
    tallstrider = { type = "avian",
        any = {
            { "dash", "Legs! I have legs! Look at them go!" },
            { "m_grass", "*pecks at the ground*" },
            { "m_bird", "Am I a bird? I think I'm a bird." },
        },
        happy = { { "m_sun", "*happy hopping*" } },
        content = { { "diet_fruit", "Fruit? Fruit? Fruit?" } },
        unhappy = { { "m_huff", "*indignant honk*" } },
        victory = { "*victory strut*", "Kicked it!", "Honk!" },
        eating = { "*peck peck peck*", "*honks*" },
        hungry = { "*honks at your bag*", "Fruit now please." },
    },
    bat = { type = "avian",
        any = {
            { "m_dots", "*squeak* ...*squeak*... echo says it's a wall." },
            { "m_zzz", "Can we hang upside down for a bit?" },
            { "m_eye", "It's too bright. Why is it so bright?" },
        },
        happy = { { "m_heart", "*happy fluttering*" } },
        content = { { "diet_fruit", "Fruit. Juicy fruit." } },
        unhappy = { { "m_huff", "*grumpy screech*" } },
        victory = { "*victory screech*", "Echoes of defeat.", "*flaps proudly*" },
        eating = { "*messy nibbling*", "*happy squeaks*" },
        hungry = { "*hungry squeaking*", "Fruit? Bugs? Anything?" },
    },
    gorilla = { type = "beast",
        any = {
            { "m_bang", "*beats chest*" },
            { "diet_fruit", "Banana? Banana. BANANA." },
            { "m_bulb", "I'm the brains of this operation." },
        },
        happy = { { "m_glowpaw", "*happy chest drumming*" } },
        content = { { "diet_fruit", "Not one banana today, %p." } },
        unhappy = { { "m_anger", "*throws a tantrum*" } },
        victory = { "*victory chest beat*", "Smashed!", "Ook!" },
        eating = { "*happy grunting*", "Banana!", "*munch munch*" },
        hungry = { "Where are my bananas?", "Hungry. Very hungry." },
    },
    hyena = { type = "canine",
        any = {
            { "m_bangbang", "*cackles at nothing*" },
            { "m_bone", "Scraps are underrated." },
            { "m_eye", "Did you hear that? It was funny." },
        },
        happy = { { "m_sun", "*giggling uncontrollably*" } },
        content = { { "m_whereham", "Leftovers? I'm not picky." } },
        unhappy = { { "m_huff", "Not laughing now, %p." } },
        victory = { "*hysterical laughter*", "Ha! Haha!", "Scraps for me!" },
        eating = { "*crunching bones, giggling*", "*snorts with laughter*" },
        hungry = { "*hungry giggling*", "I'd laugh if I wasn't so hungry." },
    },
}

---------------------------------------------------------------------------
-- Gestures: your /emotes aimed at your pet (target it, or name it).
-- icons: one is picked. solo: chance (0-1) to react when the emote has no
-- target at all (e.g. /dance on your own). Unhappy pets get "unhappy" lines.
---------------------------------------------------------------------------
L.gestures = {
    PET      = { icons = { "m_pawheart", "m_heart", "m_hearts_pink" }, lines = { "*leans into the pets*", "More. More pets.", "*happy wiggle*", "Right behind the ears, %p." },
                 unhappy = { "Pets don't fill a stomach.", "*sulks* Food first." } },
    PAT      = { icons = { "m_pawheart", "m_heart" }, lines = { "*pat pat*", "Good %p.", "*preens*" } },
    HUG      = { icons = { "m_twohearts", "m_heart2" }, lines = { "*hugs back*", "*squeeze*", "Don't let go." },
                 unhappy = { "*stiff, hungry hug*" } },
    CUDDLE   = { icons = { "m_twohearts", "m_hearts_pink" }, lines = { "*snuggles in*", "Warm.", "*content sigh*" } },
    KISS     = { icons = { "m_hearts_pink", "m_heart2" }, lines = { "*licks your face*", "Ew. ...Do it again.", "*blushes under the fur*" } },
    LOVE     = { icons = { "m_purplehearts", "m_twohearts" }, lines = { "Love you too, %p.", "*melts*" } },
    SCRATCH  = { icons = { "m_pawheart" }, lines = { "*leg thumps uncontrollably*", "Left a bit... perfect." } },
    TICKLE   = { icons = { "m_bangbang", "m_heart" }, lines = { "Hehe! Stop! Don't stop!", "*squirms*" } },
    PRAISE   = { icons = { "m_glowpaw", "m_star" }, lines = { "Good pet? ME? Yes!", "*puffs up proudly*" } },
    THANK    = { icons = { "m_glowpaw", "m_heart" }, lines = { "Anytime, %p.", "*proud wiggle*" } },
    CONGRATULATE = { icons = { "m_star", "m_crown" }, lines = { "I know.", "*accepts the praise graciously*" } },
    CHEER    = { icons = { "m_star", "m_bangbang" }, lines = { "Yay!", "*cheers along*" }, solo = 0.3 },
    APPLAUD  = { icons = { "m_thumbsup", "m_star" }, lines = { "*bows*", "Thank you, thank you." }, solo = 0.2 },
    CLAP     = { icons = { "m_thumbsup" }, lines = { "*bows*" }, solo = 0.2 },
    DANCE    = { icons = { "m_sparklepaw", "m_glowpaw" }, lines = { "*dances along*", "*wiggles to the beat*", "Look at my moves!" }, solo = 0.35 },
    LAUGH    = { icons = { "m_bangbang" }, lines = { "*joins in*", "What's so funny?" }, solo = 0.2 },
    LOL      = { icons = { "m_bangbang" }, lines = { "*joins in*" }, solo = 0.15 },
    CRY      = { icons = { "m_tear", "m_heart" }, lines = { "*nuzzles you*", "Don't be sad, %p.", "*brings you a stick*" }, solo = 0.6 },
    SAD      = { icons = { "m_tear" }, lines = { "*sits close*", "I'm here." }, solo = 0.5 },
    SIGH     = { icons = { "m_dots" }, lines = { "*sighs too*" }, solo = 0.2 },
    SLEEP    = { icons = { "m_zzz" }, lines = { "*curls up next to you*", "Nap time? Nap time." }, solo = 0.4 },
    SIT      = { icons = { "sleep", "m_dots" }, lines = { "*sits too*", "Break time." }, solo = 0.25 },
    WAVE     = { icons = { "paw" }, lines = { "*waves a paw*", "Hi!" } },
    HELLO    = { icons = { "paw" }, lines = { "Hi, %p!", "*happy greeting noises*" } },
    BYE      = { icons = { "m_tear", "m_question" }, lines = { "Wait, where are you going?", "Don't go!" } },
    BOW      = { icons = { "m_crown" }, lines = { "*bows back*", "Your loyal servant." } },
    SALUTE   = { icons = { "defensive" }, lines = { "Reporting for duty!", "*stands at attention*" } },
    WHISTLE  = { icons = { "follow", "m_bangbang" }, lines = { "Coming!", "*ears perk up*" } },
    POKE     = { icons = { "m_question", "m_interrobang" }, lines = { "What? What is it?", "*blinks*" } },
    GLARE    = { icons = { "m_question2", "m_tear" }, lines = { "What did I do?", "It wasn't me." } },
    TEASE    = { icons = { "m_huff" }, lines = { "Not funny.", "*huffs*" } },
    SLAP     = { icons = { "m_anger" }, lines = { "OW! What was that for?", "*growls*" } },
    BITE     = { icons = { "m_anger", "claws" }, lines = { "Hey! That's MY move.", "*bites back*" } },
    ROAR     = { icons = { "howl" }, lines = { "*roars back*", "RAAAWR!" }, solo = 0.25 },
    GROWL    = { icons = { "howl", "m_anger" }, lines = { "*growls along*", "Who are we growling at?" } },
    BEG      = { icons = { "m_whereham", "m_question" }, lines = { "That's my trick.", "*begs too*" } },
    FLEX     = { icons = { "m_glowpaw" }, lines = { "*flexes too*", "We're both very strong." } },
    CHICKEN  = { icons = { "m_question", "m_ham" }, lines = { "Is that... food?", "*tilts head*" } },
    FART     = { icons = { "m_huff", "m_question" }, lines = { "Was that you?", "*backs away slowly*" }, solo = 0.3 },
}

-- Family twists on gestures (just lines; the icon comes from above)
L.gestureFamilies = {
    cat       = { PET = { "Fine. Continue.", "*purrs, then bites you*", "Acceptable petting." }, HUG = { "*tolerates it*" }, POKE = { "*stares, then knocks something over*" } },
    wolf      = { PET = { "*tail goes wild*", "Pack bonding!" }, WHISTLE = { "*runs to you, tongue out*" } },
    bear      = { HUG = { "*bear hug*", "*crushing, affectionate squeeze*" }, PET = { "*rumbles happily*" } },
    boar      = { PET = { "*proud snort*" }, SCRATCH = { "*flops over for belly scratches*" } },
    crocolisk = { PET = { "...You touched the log.", "*slow, approving blink*" }, HUG = { "Careful. Teeth." }, KISS = { "Bold." } },
    raptor    = { PET = { "*chirps and nuzzles*" }, DANCE = { "*stomps rhythmically*" } },
    turtle    = { PET = { "*slowly extends neck for more*" }, DANCE = { "*very slow dancing*" } },
    spider    = { PET = { "*all eight legs wiggle*" }, HUG = { "So many legs to hug you with." } },
    scorpid   = { HUG = { "Mind the stinger." }, PET = { "*gentle clicking*" } },
    crab      = { HUG = { "*pinch* ...sorry, reflex." }, DANCE = { "*dances sideways*" } },
    owl       = { PET = { "*head turns all the way round to look at you*" }, POKE = { "Who? Me?" } },
    carrionbird = { PET = { "You're not dead. Good." }, CRY = { "Is someone dying? ...No? Shame." } },
    tallstrider = { PET = { "*happy honk*" }, DANCE = { "*high-stepping dance*" } },
    bat       = { PET = { "*squeaky purr*" }, SLEEP = { "Upside down? Please?" } },
    gorilla   = { FLEX = { "*beats chest*" }, HUG = { "*big gorilla hug*" } },
    hyena     = { LAUGH = { "*cackles hysterically*" }, LOL = { "*cackles*" }, TICKLE = { "*giggling fit*" } },
    windserpent = { PET = { "*zap* Sorry. Static." }, DANCE = { "*loops through the air*" } },
}

---------------------------------------------------------------------------
-- Bond: how close your pet is to you, from its loyalty level. Wary
-- (loyalty 1-2), friendly (3-4, uses the normal lines above), devoted (5-6).
---------------------------------------------------------------------------
-- Idle chatter by bond (mixed into the mood lines)
L.bond = {
    wary = {
        { "m_eye", "*keeps its distance, watching %p*" },
        { "m_question", "Who are you, really?" },
        { "m_huff", "*flinches when %p moves too fast*" },
        { "m_dots", "Not sure about you yet." },
        { "m_eye", "*watches %p from a few steps away*" },
    },
    devoted = {
        { "m_twohearts", "My %p." },
        { "m_pawheart", "*leans against %p's leg*" },
        { "m_sparkleheart", "Wherever you go, I go." },
        { "m_heart", "*falls asleep against %p's boot*" },
        { "m_glowpaw", "Best team in Azeroth." },
        { "m_pawheart", "*checks on %p, then relaxes*" },
    },
}

-- Gesture reactions by bond (picked over the normal lines most of the time)
L.gestureBond = {
    PET     = { wary = { "*flinches, then allows it*", "*stiffens under %p's hand*", "...okay. Once." },
                devoted = { "*melts into the pets*", "*flops over for belly rubs*", "Never stop, %p." } },
    PAT     = { wary = { "*ducks its head*", "*eyes the hand warily*" },
                devoted = { "*pushes its head into %p's hand*", "*pat pat, tail going*" } },
    HUG     = { wary = { "*squirms out of the hug*", "Too close. Too close!" },
                devoted = { "*hugs back as best {he} can*", "*buries its face in %p*" } },
    CUDDLE  = { wary = { "*wriggles free*", "*tolerates it for one second*" },
                devoted = { "*curls up against %p*", "*sighs, perfectly content*" } },
    KISS    = { wary = { "*backs away, startled*", "Ew." },
                devoted = { "*licks %p's face*", "*kisses back, sloppily*" } },
    LOVE    = { wary = { "*tilts its head, unsure*", "Love? We'll see." },
                devoted = { "Love you more, %p.", "*bursts with happiness*" } },
    SCRATCH = { wary = { "*holds very still, suspicious*" },
                devoted = { "*leg kicks with joy*", "Right there. RIGHT THERE." } },
    TICKLE  = { wary = { "*snaps at the air*", "*not amused*" },
                devoted = { "*wriggles and play-bites*", "*rolls around, delighted*" } },
    PRAISE  = { wary = { "*twitches its ears. Was that nice?*" },
                devoted = { "*glows with pride*", "For you, %p? Anything." } },
    WAVE    = { wary = { "*stares at the hand*" }, devoted = { "*bounds over to %p*" } },
    HELLO   = { wary = { "*watches from a distance*" }, devoted = { "*races in circles around %p*" } },
    BYE     = { wary = { "*doesn't seem to care*" }, devoted = { "*whines. Don't go, %p.*", "*follows anyway*" } },
    POKE    = { wary = { "*growls a warning*", "Don't." }, devoted = { "*pokes back with its nose*" } },
    SLAP    = { wary = { "*snarls and backs away*", "I KNEW it." }, devoted = { "*looks at %p, hurt and confused*" } },
    CRY     = { wary = { "*watches %p cry, uncertain*" }, devoted = { "*presses close and licks away the tears*" } },
    SAD     = { wary = { "*keeps its distance*" }, devoted = { "*rests its head on %p's knee*" } },
    DANCE   = { wary = { "*watches the dancing nervously*" }, devoted = { "*dances right along with %p*" } },
    WHISTLE = { wary = { "*takes its time coming*" }, devoted = { "*comes running instantly*" } },
    BEG     = { wary = { "*doesn't seem to care*" }, devoted = { "*begs right back*" } },
    SLEEP   = { wary = { "*keeps one eye open*" }, devoted = { "*curls up and sleeps on %p's feet*" } },
}

-- When someone else gestures at your pet
L.gestureStranger = {
    wary = { "*backs away from %p*", "*hides behind its master*", "*growls quietly at %p*" },
    devoted = { "*looks to its master first*", "*allows it, but keeps an eye on its master*" },
}

---------------------------------------------------------------------------
-- Bodies: every line is adapted to what your pet actually is, so a
-- crocolisk hisses instead of howling, has scales instead of fur, swishes
-- its tail instead of wagging, and a crab scuttles instead of trotting.
-- Verbs are bare forms ("hiss"); the first word gets -s / -ing as needed.
-- Lines written for one family or type are left alone where they fit.
---------------------------------------------------------------------------
local BODY_DEFAULT = {
    howl = "howl", growl = "growl", whine = "whine", purr = "rumble", bark = "bark",
    coat = "fur", paw = "paw", paws = "paws", nose = "nose", tongue = "tongue out",
    lick = "lick", nuzzle = "nuzzle", sniff = "sniff", sniffAlone = "sniff", air = "sniffs the air",
    gait = nil, wag = nil, tail = "tail", ears = true, mark = "mark", hackles = "raises its hackles",
    teeth = "bares its teeth", drool = "drool", pawVerb = "paws", earScratch = "scratches behind its ear", cry = nil, lap = "laps at",
}
local BODY_TYPES = {
    canine = {},
    feline = { howl = "yowl", whine = "mew", purr = "purr", wag = "flick its tail", mark = "scratch", cry = "RAWR!" },
    ursine = { howl = "roar", whine = "groan", wag = "huff happily", gait = "lumber", mark = "scratch", cry = "ROAAAR!" },
    beast = {},
    reptile = { howl = "hiss", growl = "hiss", whine = "rumble", coat = "scales", paw = "claw", paws = "claws",
        lick = "nudge", nuzzle = "nudge", tongue = "jaws open", wag = "swish its tail", ears = false, mark = "scratch",
        hackles = "puffs itself up", pawVerb = "claws", lips = "snap its jaws", cry = "HSSSSS!", lap = "drinks from", drool = "drool" },
    arthropod = { howl = "click", growl = "hiss", whine = "click", purr = "click", bark = "click",
        coat = "shell", paw = "leg", paws = "legs", nose = "feelers", tongue = "mandibles clicking", lick = "tap",
        nuzzle = "tap", sniff = "taste", sniffAlone = "taste the air", air = "tastes the air", gait = "scuttle",
        wag = "clack its claws", tail = false, ears = false, mark = "tap", hackles = "rears up",
        teeth = "bares its mandibles", drool = "click hungrily", earScratch = "scratches at its shell", lips = "click its mandibles", pawVerb = "pokes",
        cry = "CLICK-CLICK!", lap = "sips from" },
    avian = { howl = "screech", growl = "hiss", whine = "chirp", purr = "coo", bark = "squawk", coat = "feathers",
        paw = "talon", paws = "talons", nose = "beak", tongue = "beak open", lick = "nibble", nuzzle = "preen",
        sniff = "peck at", sniffAlone = "look around", air = "feels the wind", gait = "hop",
        wag = "ruffle its feathers", tail = "tail feathers", ears = false, mark = "peck at",
        hackles = "puffs up its feathers", teeth = "snaps its beak", drool = "clack its beak hungrily",
        earScratch = "preens under its wing", pawVerb = "scratches", lips = "clack its beak", cry = "SKREEE!", lap = "sips from" },
}
local BODY_FAMILIES = {
    crocolisk = { gait = "lumber", cry = "HSSSSS!" },
    raptor = { howl = "screech", cry = "SKREEEE!" },
    turtle = { gait = "plod", wag = "bob its head", tail = false, howl = "hiss" },
    windserpent = { howl = "screech", gait = "glide", paw = "coil", paws = "coils", pawVerb = "noses", cry = "SKREEE!" },
    boar = { howl = "squeal", whine = "grunt", purr = "grunt", mark = "root at", lick = "snuffle", cry = "SQUEEE!" },
    gorilla = { howl = "hoot", whine = "grunt", purr = "grunt", paw = "hand", paws = "hands", lick = "groom",
        wag = "thump its chest", gait = "knuckle-walk", pawVerb = "pokes", mark = "slap", cry = "HOO HOO!" },
    crab = { wag = "clack its pincers", paw = "pincer", paws = "pincers", growl = "click" },
    spider = { wag = "twitch its legs", growl = "hiss" },
    scorpid = { wag = "flick its stinger", tail = "stinger" },
    owl = { howl = "hoot", whine = "hoot", ears = true, gait = "flutter", cry = "HOOO!" },
    bat = { coat = "fur", ears = true, gait = "flutter", lick = "lick", nose = "nose", wag = "flutter its wings",
        tail = false, sniff = "sniff", sniffAlone = "sniff", air = "sniffs the air", earScratch = "scratches behind its ear",
        cry = "SKREEE!", whine = "squeak" },
    tallstrider = { gait = "strut", paw = "foot", paws = "feet", mark = "kick", cry = "WARK!" },
    carrionbird = { gait = "hop" },
    hyena = { howl = "cackle", cry = "HA-HA-HAAA!" },
}

local DOUBLE = { hop = true, trot = true, pad = true, plod = true, strut = true, tap = true, snap = true, flap = true }
local function Inflect(base, form)
    local first, rest = base:match("^(%S+)(.*)$")
    if not first then return base end
    if form == "s" then
        if first:find("[sxz]$") or first:find("[cs]h$") then first = first .. "es"
        elseif first:find("[^aeiou]y$") then first = first:sub(1, -2) .. "ies"
        else first = first .. "s" end
    elseif form == "ing" then
        if DOUBLE[first] then first = first .. first:sub(-1) .. "ing"
        elseif first:find("[^e]e$") then first = first:sub(1, -2) .. "ing"
        else first = first .. "ing" end
    end
    return first .. rest
end

local function Body(family, typ)
    local b = {}
    for k, v in pairs(BODY_DEFAULT) do b[k] = v end
    for k, v in pairs(BODY_TYPES[typ] or {}) do b[k] = v end
    for k, v in pairs(BODY_FAMILIES[family] or {}) do b[k] = v end
    return b
end

-- replace a whole word (any case for the first letter)
local function Word(text, word, repl)
    local pat = "%f[%a][" .. word:sub(1, 1):upper() .. word:sub(1, 1):lower() .. "]" .. word:sub(2) .. "%f[%A]"
    return (text:gsub(pat, function(m)
        local r = type(repl) == "function" and repl(m) or repl
        if m:sub(1, 1):find("%u") then r = r:sub(1, 1):upper() .. r:sub(2) end
        return (r:gsub("%%", "%%%%"))
    end))
end
local function Verb(text, base, to)
    if not to or to == base then return text end
    text = Word(text, Inflect(base, "ing"), Inflect(to, "ing"))
    text = Word(text, Inflect(base, "s"), Inflect(to, "s"))
    return Word(text, base, to)
end
local function Phrase(text, from, to)
    if not to or from == to then return text end
    return (text:gsub(from:gsub("%p", "%%%0"), (to:gsub("%%", "%%%%"))))
end

function L.Adapt(text, family, typ)
    if type(text) ~= "string" or (not family and not typ) then return text end
    local b = Body(family, typ)
    local d = BODY_DEFAULT
    -- sounds
    if b.cry then text = text:gsub("AROO+!*", b.cry):gsub("Rawr!", b.cry) end
    if b.howl ~= "howl" then text = text:gsub("stomach is howling", "stomach is rumbling") end
    text = Phrase(text, "howls along", b.howl ~= "howl" and (Inflect(b.howl, "s") .. " along") or nil)
    text = Verb(text, "howl", b.howl); text = Verb(text, "growl", b.growl)
    text = Verb(text, "whine", b.whine); text = Verb(text, "whimper", b.whine ~= d.whine and b.whine or nil)
    text = Verb(text, "purr", b.purr ~= "rumble" and b.purr or ((typ == "canine" or not typ) and "rumble" or b.purr))
    text = Verb(text, "bark", b.bark)
    -- tails, ears, hackles, teeth
    if b.wag then text = Verb(text, "wag", b.wag) end
    if b.tail == false then
        text = text:gsub(", tail [%a%s]-([%.%*!])", "%1"):gsub(" tail high", ""):gsub("%*tail goes wild%*", "*happy wiggle*")
            :gsub(", tail going", "")
    elseif b.tail ~= d.tail then
        text = Word(text, "tail", b.tail)
    end
    if not b.ears then
        text = text:gsub("perks up its ears", "lifts its head"):gsub("flattens its ears", "shrinks back")
            :gsub("twitches its ears", "tilts its head"):gsub(", ears %a+", ""):gsub(" ears up", "")
    end
    text = Phrase(text, "raises its hackles", b.hackles)
    text = Phrase(text, "bares its teeth", b.teeth)
    text = Phrase(text, "scratches behind its ear", b.earScratch)
    -- body ("paws at" is a verb, "its paws" a noun)
    if b.pawVerb ~= d.pawVerb then
        text = text:gsub("%f[%a]paws at", b.pawVerb .. " at"):gsub("%f[%a]paws the", b.pawVerb .. " the")
    end
    text = Word(text, "fur", b.coat ~= d.coat and b.coat or "fur")
    text = Word(text, "paws", b.paws); text = Word(text, "paw", b.paw)
    text = Word(text, "nose", b.nose)
    text = Phrase(text, "tongue out", b.tongue)
    if b.lips then -- "licks its lips" before plain licking
        text = text:gsub("licks its lips", Inflect(b.lips, "s")):gsub("licking its lips", Inflect(b.lips, "ing"))
            :gsub("lick its lips", b.lips)
    end
    text = Verb(text, "lick", b.lick); text = Verb(text, "nuzzle", b.nuzzle)
    text = Phrase(text, "laps at", b.lap)
    text = Verb(text, "drool", b.drool)
    text = Phrase(text, "sniffs the air", b.air); text = Phrase(text, "sniffs the wind", b.air)
    if b.sniff ~= d.sniff then
        -- "sniffs again" / "*sniff sniff*" have no object
        text = text:gsub("%f[%a]sniffs again", Inflect(b.sniffAlone, "s") .. " again")
            :gsub("%*sniff sniff%*", "*" .. b.sniffAlone .. "*")
        text = text:gsub("%f[%a]([Ss]niff%a*) at ", "%1 ")
        text = Verb(text, "sniff", b.sniff)
    end
    text = Verb(text, "mark", b.mark)
    -- how it moves
    if b.gait then
        for _, v in ipairs({ "trot", "bound", "pad" }) do text = Verb(text, v, b.gait) end
    end
    return text
end

-- Other players your pet knows (see "Friends" on the Your Pet page).
-- %p is the other player here.
L.gestureFriend = {
    friend = { "*recognises %p and wags.*", "*leans into %p's hand. {He} knows this one.*", "*greets %p like an old friend.*",
               "*sniffs %p. Oh, it's you!*", "*wags at %p, pleased.*" },
    best = { "*bounds over to %p, overjoyed.*", "*rolls over for %p. Favourite person, after its master.*",
             "*knocks %p over with affection. Almost.*", "*whines happily and won't leave %p alone.*", "*melts for %p.*" },
    hurt = { "*looks hurt. Not you too, %p.*", "*stares at %p, betrayed.*", "*turns its back on %p, sulking.*" },
    disliked = { "*growls at %p. {He} remembers.*", "*backs away from %p, ears flat.*", "*hides behind its master. Not %p again.*",
                 "*bares its teeth at %p.*" },
}
