<p align="center"><img src="docs/pawnder_icon.png" width="180" alt="Pawnder"></p>

# Pawnder

A pet addon for **World of Warcraft: Forever** where your pets think out loud.

Hunters get a new pet frame whose portrait pops thought bubbles when your pet is hungry, hurt, levelling, growing more loyal, fighting or just bored. Every class gets companions with personalities, moods and memories, plus **Pawboy**: a tiny handheld for looking after the companion that's out with you, with its own shop, coins, outfits and chiptune sounds.

## Features

<a id="hunter"></a>
<p align="center"><img src="docs/banner_hunter.png" alt="Your hunter pet" width="100%"></p>

- **A pet frame that thinks.** It shows portrait, level, family, health, focus, XP, happiness, loyalty, training points and diet, and thought bubbles pop out of the portrait. Hover it for details; left-click targets your pet, right-click opens its menu.
- **Three styles** (Full, Mini, Portrait) and **three looks** (Pawnder, Modern, Blizzard). Move it, resize it, choose its layer and pick its tooltip lines in the game's Edit Mode: it snaps to other frames, and each layout remembers its own place.
- **Your hawks.** With Summon Hawk, each hawk gets a small picture beside the pet frame with its time running out, and a faint one in a fight means you can send another.
- **It notices things:** eating, fishing, flights, falls, new places, dungeons, bosses, rares, critters, dawn and nightfall, holidays, other players yawning or dancing, other hunters' pets.
- **Lines that fit the pet.** A crocolisk hisses and swishes its tail, a crab clicks and scuttles, a bird preens. Bond follows loyalty: wary pets keep their distance, devoted ones hug back.
- **A favourite food.** It grows one from what you feed it, asks for it when hungry, and the PawnderFeed macro uses it when you have some.
- **Tools** (all optional): a warning when your pet is on Aggressive or Assist in a dungeon, plus the **PawnderFeed**, **PawnderStance** and **PawnderPet** macros. Drag them onto your bars from Options > AddOns > Pawnder > Tools.

<a id="personality"></a>
<p align="center"><img src="docs/banner_personality.png" alt="Personalities: for hunter pets and companions" width="100%"></p>

- **Personality.** Each pet gets one when Pawnder meets it, weighted by its family: Sweetheart, Goofball, Sleepyhead, Foodie, Explorer, Brave Heart, Shy Bean, Grump, Diva or Rascal. It's named after about 90 minutes together.
- **Quirks.** Two little oddities per pet (scared of murlocs, sneezes at flowers, night owl, squirrel nemesis...), a mood for the day, and an anniversary of the day you met.
- **Memories and friends.** Grudges, milestones and missing you after a break. Players who /pet or /hug your pet become its friends; rude ones get growled at. Pets of other Pawnder users in your group introduce themselves and become buddies over time.
- **You choose where it talks:** bubbles only, your own chat, or public emotes. You also choose how often, and how much in dungeons.
- **Companions too.** Your companions get all of this as well: a personality, quirks, a daily mood, friends and grudges among the players who fuss over them, and the odd comment on the world around you (a little less often than a hunter pet).
- **Not a hunter?** Pawnder runs in a companions-only mode, with no pet frame and no hunter settings.
- **Only hunter pets and companions.** Warlock demons, death knight ghouls and mage water elementals are left alone.

<a id="pawboy"></a>
<p align="center"><img src="docs/banner_pawboy.png" alt="Companions and Pawboy" width="100%"></p>

- **Companion care** (optional). The companion that's out gets hungry, bored, sleepy and lonely. Look after it from its page or the way you play anyway (eat with it out, /pet, /hug, /dance, rest in an inn). Nothing bad happens: it just gets sad until you fuss over it.
- **Pawboy**, a handheld with your companion on its screen. You see its 3D self in front of a painting of where you are, its status meters, and buttons for Snack, Play, Cuddle and Tuck in. Click your companion (or press up then A) to pet it. Drive it with the mouse or your controller. The first time you switch it on, Breanni shows you round.
- **CareCoins and the shop.** Looking after your companion earns coins. Spend them at Breanni's shop (with Chicken the cat asleep on the counter) on:
  - 16 Pawboy designs to buy (plus the Default)
  - 28 straps that sway from Pawboy's ear
  - 88 charms to hang on them
  - four grades of treats, and toys

  Your companion learns a favourite treat and toy (a heart marks them in the shop).
- **My Style.** Five saved looks you can wear, customize, rename and save. You can try designs and straps on before you buy.
- **Little touches:**
  - a boot-up screen and chime
  - chiptune sounds for every action
  - a synthesized shopkeeper voice
  - shop music
  - music with its own volume, separate from the game's
  - reminders and your own alarms
  - screen wipes (a sweep between screens, a ring tunnel into Breanni's shop, a diagonal wipe from My Style)
- **Companion Frame** (on by default, easy to turn off). A small frame for the companion that's out: its portrait in a ring of its needs, one of 12 mood faces and what it's after. It matches your Pawboy's design, or click it in Edit Mode to pick a theme you own, its size and which layer it sits on. Hold Shift and drag to move it any time. Click it for Pawboy, or right-click for care.

<a id="install"></a>
<p align="center"><img src="docs/banner_install.png" alt="Install" width="100%"></p>


1. Fully exit WoW.
2. Delete any old `Pawnder` folder.
3. Unzip the release into `World of Warcraft/_forever_/Interface/AddOns/`.

You should end up with `AddOns/Pawnder/Pawnder.toc`.

<a id="commands"></a>
<p align="center"><img src="docs/banner_commands.png" alt="Commands" width="100%"></p>


| Command | What it does |
| --- | --- |
| `/pawnder` | Open or close the Pawnder window (`/pawnder help` lists commands) |
| `/pawboy` | Open or put away Pawboy (`reset`, `scale <0.5-2>`, `sound on\|off`; `/pawnder pawboy` works too) |
| `/pawnder tour` | Breanni shows you round Pawboy again |
| `/pawnder widget` | The Companion Frame (`on`, `off`, `reset`, `scale <0.5-2>`, `thoughts on\|off`) |
| `/pawnder rename` | Give your companion a nickname (`/pawnder rename Sir Snaps`, or `reset` for its own name) |
| `/pawnder care on\|off` | Companion care (needs, moods, the Companion Frame and Pawboy) |
| `/pawnder autosummon on\|off` | Bring your companion back after loading screens, flights and dying |
| `/pawnder coins` | Your CareCoins |
| `/pawnder alarm <hh:mm> <text> [daily]` | Set an alarm (`list`, `clear`) |
| `/pawnder scene <name>\|next\|auto` | Show a backdrop (forest, snow, woods, desert, gloom, plains, jungle, home) |
| `/pawnder chat chatter\|reactions frame\|personal\|public` | Where your pet's chatter and reactions go |
| `/pawnder talk quiet\|calm\|normal\|chatty` | How often your pet speaks up |
| `/pawnder pad auto\|xbox\|playstation\|nintendo` | Controller button symbols |
| `/pawnder welcome` | Show the welcome page again |
| `/pawnder reset` | Restore this character's settings (CareCoins, purchases and pets' memories stay) |

Hunters also have:

| Command | What it does |
| --- | --- |
| `/pawnder on\|off` | Thoughts on or off |
| `/pawnder style full\|mini\|portrait` | Frame style |
| `/pawnder theme pawnder\|modern\|blizzard` | Frame look |
| `/pawnder scale <0.5-2>` / `framescale <0.5-2>` | Bubble size / pet frame size |
| `/pawnder text on\|off` | Captions beside the bubble |
| `/pawnder chatter on\|off\|<seconds>` | Idle chatter and how often |
| `/pawnder test [diet\|moods]` | Show every bubble in a set once |
| `/pawnder think <name>` | Show one thought (e.g. `hungry`, `levelup`, `loyalty`) |
| `/pawnder stats` | Your pet's history |

Settings are saved per character, so each one gets its own setup and its own welcome. CareCoins, what they bought and your pets' memories are shared across your account.

Pawnder's settings are also in Options > AddOns > Pawnder, the AddOns menu at the minimap, and the Pawnder window's gear button. Pawnder and Pawboy have key bindings under Key Bindings > AddOns > Pawnder.

<a id="goodtoknow"></a>
<p align="center"><img src="docs/banner_goodtoknow.png" alt="Good to know" width="100%"></p>

- **Controllers are fully supported.** In the window, LB/RB switch tabs, A selects and B goes back. On Pawboy the d-pad picks, A does it and B goes back.
- **Macros are on purpose.** The Pawnder, Pawboy and hunter macros give you a safe way to put any action anywhere, including adaptive and assistive controllers.
- **Pawboy steps aside in combat**, going back in your bag so your buttons are yours again. The Pawnder window turns see-through and leaves your controls alone (B or the Pawnder macro closes it). The Companion Frame stays up, but can't be clicked until the fight's over.
- **Public lines wait for you.** The game only lets addons post emotes from a key press, so public lines wait for your next key or button press. They're dropped if they get stale and never go out in combat.
- **Companions can have nicknames.** WoW Forever can't rename companions, so Pawnder keeps the name: on the Companion Frame, Pawboy, its messages, its tooltip, and when it says hello to other Pawnder users (their tooltips show it too). The name over its head is the game's own and can't change.
- **Care is gentle.** Needs only change while your companion is out, come back while it naps, and are never low after a long break. They also pause while you're AFK, in a dungeon or in a raid, and Pawboy shows PAWSED! (Contextual pause in settings, on by default).
- **It's easy to add your own lines.** They live in `Pawnder_Lines.lua`, `Pawnder_Events.lua` and `Pawnder_Personality.lua`.

<a id="bug"></a>
<p align="center"><img src="docs/banner_bug.png" alt="Reporting a bug" width="100%"></p>

Open an issue at [github.com/KellyKP/Pawnder/issues](https://github.com/KellyKP/Pawnder/issues). Say what you were doing, which class you were on, and paste any error text (turn on Lua errors with `/console scriptErrors 1`).

<a id="credits"></a>
<p align="center"><img src="docs/banner_credits.png" alt="Credits" width="100%"></p>

- Made by **Stellar Kaiju**.
- Fonts:
  - [Fredoka](https://fonts.google.com/specimen/Fredoka), used on Pawboy's screen
  - [Press Start 2P](https://fonts.google.com/specimen/Press+Start+2P), used in the shop

  Both are under the SIL Open Font License; see `Media/Fredoka-OFL.txt` and `Media/PressStart2P-OFL.txt`.
- **Edit Mode:** [LibEditMode](https://github.com/p3lim-wow/LibEditMode) by p3lim; its license is in `Libs/LibEditMode/LICENSE.txt`.
- World of Warcraft and Breanni belong to Blizzard Entertainment. Pawnder is a fan-made addon and isn't affiliated with or endorsed by Blizzard.

<a id="license"></a>
<p align="center"><img src="docs/banner_license.png" alt="License" width="100%"></p>

MIT. See [LICENSE](LICENSE). The bundled fonts keep their own SIL Open Font License.
