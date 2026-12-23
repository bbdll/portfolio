# Skip and Summon: Story and Quests

All player-facing text is short, kid-readable English. Goo is always violet moonjuice. No quest needs Robux.

## (a) Cold-open intro

Rules: the first frame is gameplay. Beats are speech bubbles that never pause input. Each bubble auto-hides after 2.5 s or when tapped. A small "Skip story" button in the corner turns off the remaining beats. Every line is 8 words or fewer. Beats attach to existing first-60-seconds moments, so they add no time.

| # | Attaches to | Time | Speaker | Line | Notes |
|---|---|---|---|---|---|
| 1 | Spawn on dock | 0-2 s | none | (no text) | A smiling toy on the dock rail slowly turns its head to watch the player. The wall hums softly. |
| 2 | Bubble Toad TURN, snaps Spinefry | 9-12 s | Tullow | "Oh! She likes you." | Tullow waves from the end of the dock. |
| 3 | Placed in aquarium, +150 coins | ~12 s | Ninnet | "Into the glass. Safe and sound!" | The toast shows coins. Ninnet's bubble shows beside the aquarium icon. |
| 4 | Dewfin Axolotl slow-mo forced turn | 25-34 s | Tullow | "Don't stare at the teeth. Rude." | Plays during the slow-mo. |
| 5 | After the scripted Ripplejaw respawn | 42-44 s | Coglin | "It wanted your hat. Probably." | Plays after the existing hint "Murky water hides Ripplejaws. Tap to fend!" Coglin ticks on the wall above. |
| 6 | Throw 4 + "Next goal" pill | 50-60 s | Tullow | "Keep skipping. The lake is listening." | The pill shows quest mq_01. |

If a beat's moment is skipped, for example on a returning player, that beat never plays.

## (b) NPCs

### Tullow Pimm, Dockmaster
Cheerful old man in a yellow raincoat. Blows bubbles from a pipe. Never blinks. Calls the lake "she". Gives skipping and zone quests. Stands at the end of the dock.

1. "Nice throw! She felt that one."
2. "Skip soft. She's a light sleeper."
3. "I've worked this dock forever. Maybe longer."
4. "Don't count the toys on the dock. They hate it."
5. "More bounces, more luck. That's the deal."
6. "Fog's coming. Keep your feet dry. Keep them."
7. "Shore skip! Ha! Even the wall heard that."
8. "My old crew went for a swim. Long swim."
9. "We don't fish here. She gives. We say thanks."

### Ninnet Marrowby, Aquarium Keeper
A bouncy girl in a candy-striped apron. She names every creature and "translates" for them. She keeps one tank under a cloth. Gives aquarium, Index and Shells quests. Stands in the aquarium hall.

1. "Ooh, a new friend! Let's pick a name!"
2. "They only snap at Spinefry. Mostly."
3. "Tap the glass gently. They tap back harder."
4. "Shells are hugs you can hold."
5. "Every friend gets a tank. Every tank gets a lid."
6. "The Index is a family tree. A hungry family."
7. "That covered tank? It's empty. Shh. Don't wake it."
8. "They yawned at you! That means they like you. I think."
9. "I feed them at night. They feed themselves at night too."

### Coglin, the Wind-Up Hare
A tin bunny who lives on the wall walk. The key in his back turns by itself. He talks in short ticks. He worries a lot. Gives night, lore page and Ripplejaw quests. Sits on the wall above the hub.

1. "Tick. Tick. Hello! Don't mind my key."
2. "Night soon. Count the lanterns. Then count again."
3. "Ripplejaws love hats. Hold yours tight."
4. "I found a page. It found me first."
5. "The wall hums. Hum along. It helps."
6. "Who winds my key? Good question. Next question."
7. "The eyes on the wall are friendly. Don't wave back."
8. "Something big is dreaming. Shh. Tick."
9. "I climbed a tower once. I came down faster."

## (c) Main quest chain

Early game: mq_01 to mq_08. Mid game: mq_09 to mq_15. Quests unlock one at a time in order. "Rare+" means that rarity or better. "Far" counts Far or Shore.

| # | id | Title | Giver | Objective | Target | Reward | Lore drip |
|---|---|---|---|---|---|---|---|
| 1 | mq_01 | First Ripples | Tullow | Skip stones | 4 | 100 coins | "Every stone is a knock on her door." |
| 2 | mq_02 | Hello, Dockmaster | Tullow | Talk to NPC: Tullow | 1 | 1 Lucky Bait | "Tullow worked this dock before the wall. He has not blinked since." |
| 3 | mq_03 | Hop, Hop, Hop | Tullow | Reach bounce chain | 6 | 200 coins | "More bounces knock deeper. Deeper dreams are luckier." |
| 4 | mq_04 | A Home of Glass | Ninnet | Aquarium: place creatures | 3 | 250 coins | "Ninnet says the glass keeps them safe. She did not say from what." |
| 5 | mq_05 | Past the Middle | Tullow | Reach zone: Far | 1 | 300 coins + 1 Lucky Bait | "The far water is colder. Something down there is breathing slowly." |
| 6 | mq_06 | Hold the Dock | Coglin | Ripplejaw fended | 1 | Lore page lp_02 + "Bubble-Pop Beanie" cosmetic | "Ripplejaws are bad dreams. Even a sleeping lake has those." |
| 7 | mq_07 | Something Rare | Ninnet | Summon rarity: Rare+ | 1 | 2 Lucky Bait | "Rare friends are older dreams. Older dreams have more teeth." |
| 8 | mq_08 | The Sunday Face | Coglin | True-form reveal witnessed | 3 | Lore page lp_07 | "The smile is their Sunday face. The teeth are their work face." |
| 9 | mq_09 | SHORE SKIP! | Tullow | Reach zone: Shore | 1 | 600 coins + "Shore Skipper" title cosmetic | "Your stone touched the wall's shadow. The hum went quiet for a second." |
| 10 | mq_10 | Pages in the Wind | Coglin | Lore page collect (pickups) | 3 | 3 Lucky Bait | "The pages were written by people who are not here now." |
| 11 | mq_11 | A Very Hungry Family | Ninnet | Index progress (unique creatures) | 12 | 800 coins | "Twelve dreams in one book. She dreams them all at once, you know." |
| 12 | mq_12 | When the Lanterns Wake | Coglin | Night happening: participate (any) | 1 | Lore page lp_06 | "Nobody lights the lanterns. They light anyway." |
| 13 | mq_13 | Next-Door Glass | Ninnet | Aquarium: visit other players | 3 | 500 coins + "Candy-Stripe Apron" cosmetic | "Every aquarium on the server hums the same song as the wall." |
| 14 | mq_14 | Deep Water Names | Tullow | Summon creature: 201 Fogfin Perch | 1 | 1000 coins + 2 Lucky Bait | "Fogfin used to live in a misty wood. The wood is Outside now." |
| 15 | mq_15 | She Turns Over | Coglin | Night happening: participate in Night Howl | 1 | Lore page lp_12 + "Wind-Up Key" back cosmetic | "That was her. She turned over in her sleep. Coglin says that is a good sign. Coglin is not sure." |

Fogfin Perch lives in the deep band and at night. Players unlock the deep band with coins only.

## (d) Repeatable daily and night quests

Daily quests reset at the daily reset. Night quests appear when night starts and expire at morning. These join the existing daily and weekly pool; the existing quests stay unchanged.

| id | Window | Title | Giver | Objective | Target | Reward | Lore drip |
|---|---|---|---|---|---|---|---|
| dq_01 | Daily | Stone Stack | Tullow | Skip stones | 40 | 300 coins | "Forty knocks. She is wide awake in her dreams now." |
| dq_02 | Daily | Hop Champion | Tullow | Reach bounce chain | 8 | 1 Lucky Bait | "Eight hops. The water ripples back eight times." |
| dq_03 | Daily | Far Flinger | Tullow | Reach zone: Far | 5 | 350 coins | "The far water keeps your stones. It collects them." |
| dq_04 | Daily | Kiss the Shore | Tullow | Reach zone: Shore | 1 | 400 coins | "The shore by the wall is warm. Walls are not warm." |
| dq_05 | Daily | Rare Friend | Ninnet | Summon rarity: Rare+ | 1 | 1 Lucky Bait | "Another old dream woke up for you." |
| dq_06 | Daily | Shell Hugs | Ninnet | Aquarium: give Shells | 3 | 250 coins | "Shells sound like the sea. There is no sea any more." |
| dq_07 | Daily | Window Shopping | Ninnet | Aquarium: visit other players | 3 | 250 coins | "Look into other tanks. Sometimes they look back." |
| dq_08 | Daily | New Tank-Mates | Ninnet | Aquarium: place creatures | 2 | 200 coins | "Fresh friends settle in fast. Too fast." |
| dq_09 | Daily | Hat Keeper | Coglin | Ripplejaw fended | 2 | 1 Lucky Bait | "Two Ripplejaws went home hungry. Good." |
| dq_10 | Daily | Smile Spotter | Coglin | True-form reveal witnessed | 2 | 300 coins | "You saw the work face twice. It saw you too." |
| nq_01 | Night | Crack Watcher | Coglin | Night happening: Purple Eclipse | 1 | 1 Lucky Bait | "The sky-crack opened. Night dreams slipped through." |
| nq_02 | Night | Ash Walker | Coglin | Night happening: Ash Storm | 1 | 400 coins | "The ash tastes like nothing. Don't taste it." |
| nq_03 | Night | Lantern Follower | Coglin | Night happening: Lantern Procession | 1 | 1 Lucky Bait | "You followed the lanterns. Someone was walking just ahead." |
| nq_04 | Night | Peek-a-Wall | Coglin | Night happening: Eyes in the Treeline | 1 | 400 coins | "The eyes left a chest. They were smiling, Coglin thinks." |
| nq_05 | Night | Round and Round | Tullow | Night happening: Lake Rift | 1 | 1 Lucky Bait | "She breathed in. The whole lake leaned toward her." |
| nq_06 | Night | Moonlit Skipper | Tullow | Skip stones (at night) | 15 | 300 coins | "Night stones sink slower. Something catches them." |
| nq_07 | Night | Night Shift | Coglin | True-form reveal witnessed (at night) | 1 | 300 coins | "At night the work face lasts a little longer." |

## (e) Early-game variety hooks

| id | Hook | What happens | How it varies play |
|---|---|---|---|
| h_firsts | Sticker Card of Firsts | A card in the quest panel with 8 stickers: first Uncommon, first Rare, first Far, first Shore, first fend, first true form, first lore page, first night happening. Each pops with 50 coins. A full card gives the "Sticker Hat" cosmetic. | Almost every early throw can pop a new sticker, so the first session never feels flat. |
| h_grinlings | The Grinling Hunt | 8 smiling toys with too many teeth are hidden around the walled map. When found, each turns its head and says one line. All 8 give the "Grinling Plush" back cosmetic. | Gives a walking and exploring break from the dock. |
| h_pages | Pages in the Wind | 8 lore pages are pickups around the wall, towers and hub. Some appear only at night or in certain weather. | Gives a reason to come back at different times and to look around, not only throw. |
| h_weather | Weather Dares | Each 20-minute weather window shows one dare in the tracker. Clear: skip 20 stones. Rain: bounce chain 8. Wind: reach Far 3 times. Fog: witness 1 true form. Sunshower: summon Uncommon+ 2 times. Reward: 150 coins. | The small goal changes every 20 minutes, matching the weather. |
| h_secondgrab | The Second Grab | The first unscripted Ripplejaw gets a 1-second warning: Coglin's key ticks loudly first. The first successful fend makes the Ripplejaw spit out a hat-bubble holding 100 coins. | Turns the scripted scare into a skill the player can beat. |
| h_extralantern | The Extra Lantern | During Lantern Procession, one lantern too many lights up. Following it to its end spawns lore page lp_09. | Rewards players who watch the night closely. |
| h_signs | Scratched Signs | Sweet signs around Taffy Landing get new scratched words each day. The words hint at one of today's daily quests, e.g. "SHE WANTS 8 HOPS". | Makes reading the world useful and refreshes the hub every day. |

### Grinlings (toy hunt)

| id | Toy | Where | Line when found |
|---|---|---|---|
| tg_01 | Mr. Buttontooth (teddy bear) | Half-sunk by the dock posts | "You found me! Now I found you." |
| tg_02 | Plimsy (rag doll) | On a bench in Taffy Landing | "I was waiting. I am good at waiting." |
| tg_03 | Wobbo (jack-in-the-box) | Under Pinwheel Tower | "Pop! Did I scare you? Again?" |
| tg_04 | Quackle (rubber duck) | In the shore reeds by the wall | "Squeak. The lake tickles. Something tickles back." |
| tg_05 | Tinpenny (tin soldier) | On the wall walk | "I guard the wall. From which side? Hmm." |
| tg_06 | Sugarhoof (candy horse) | By Lolly Tower | "Want a ride? Not that way. That way is Outside." |
| tg_07 | Mumbles (sock puppet) | Inside the old candy stall | "I know a secret. Lean closer. Closer." |
| tg_08 | Nubbin (wind-up mouse) | Near Coglin's spot | "Coglin is my big brother. Don't tell him I'm loose." |

### Lore pages

| id | Title | Text | Source |
|---|---|---|---|
| lp_01 | Town Notice | "Welcome to Taffy Landing! Swim. Skip. Smile. Please do not feed the lake after dark." | Pickup: hub notice board |
| lp_02 | Tullow's Logbook | "Day one of the wall. Sky went soft and purple. Ash tastes like nothing. The lake is warm. She is sleeping. Good." | Quest mq_06 |
| lp_03 | A Kid's Drawing | "A crayon lake with a big smile. Two eyes are drawn under the water. Someone wrote: MY FRIEND." | Pickup: in Mr. Buttontooth's paws |
| lp_04 | Wall Builders' Song | "Stone on stone, hum and hum. Keep her dreaming. Keep it out. Keep it all." | Pickup: base of Gumdrop Tower |
| lp_05 | Ninnet's Feeding Chart | "Toad: bugs. Axolotl: bugs. Everyone: Spinefry. Covered tank: DO NOT." | Pickup: aquarium hall counter |
| lp_06 | Why We Skip | "Every bounce knocks. More knocks, deeper dreams. When she dreams, someone new swims up." | Quest mq_12 |
| lp_07 | The Sunday Face | "Our friends wear their Sunday face for us. Their other face is for work. Their work is Spinefry." | Quest mq_08 |
| lp_08 | Spinefry Warning | "Spinefry come from the cracks. Little bits of Outside in fish shapes. Pop them. Never keep them." | Pickup: cracked wall by Pinwheel Tower |
| lp_09 | Lantern Rules | "Light one. Then the next. If a lantern lights itself, do not follow it home." | Pickup: end of the Extra Lantern (night only) |
| lp_10 | Postcard From Outside | "Wish you were here. Actually, don't. It is quiet. The ground is soft and purple. Stay by the water." | Pickup: Ribbon Tower ruins, Fog weather only |
| lp_11 | Wind-Up Helper Manual | "Turn key three times. Not four. Never let it wind itself." | Pickup: Lolly Tower stairs |
| lp_12 | The Plinkmother | "She sleeps under Plinkmere. The wall hums so she stays asleep. One day the song will end. Be kind when she wakes." | Quest mq_15 |

## (f) Creature lore blurbs

| id | Creature | Rarity | Cute | Unsettling |
|---|---|---|---|---|
| 101 | Mossback Minnow | Common | Wears a tiny moss coat and wiggles hello. | The moss on its back grows in the shape of a face. Not its face. |
| 102 | Puddle Newt | Common | Small enough to nap in a raindrop. | It only moves when you look away. |
| 103 | Bubble Toad | Uncommon | Blows bubbles that pop like giggles. | Its smile goes all the way around. All the way. |
| 104 | Reedsnap Pike | Uncommon | Hides in the reeds to play peekaboo. | When it says boo, it has more teeth than before. |
| 105 | Dewfin Axolotl | Rare | Pink frills, sleepy eyes, best friend ever. | Its frills count your fingers. Just to check. |
| 106 | Lilyshell Turtle | Rare | Carries a little flower garden on its shell. | The flowers close when Ripplejaws are near. They close a lot. |
| 107 | Pondlight Koi | Epic | Glows like a cosy night-light. | The glow gets brightest right before its mouth opens. |
| 108 | Thunderbelly Toad | Legendary | Its tummy rumbles like a happy storm. | That rumble is not hunger. It is counting. |
| 109 | Willowisp Serpent | Mythic | A ribbon of light that loves to dance. | It wants you to follow. It never says where. |
| 110 | Mudcrown | Secret | A tiny king with a crown of soft mud. | Every creature in the tank bows when it swims by. They look nervous. |
| 201 | Fogfin Perch | Common | Puffs little fog clouds when it is happy. | Inside each cloud, something whispers your name. |
| 202 | Lantern Tadpole | Common | Carries its very own tiny lantern. | The lantern is not for seeing. It is for being seen by something below. |
| 203 | Mistray | Uncommon | Glides like a soft grey kite. | Its shadow is always a little bigger than it is. |
| 204 | Hollow Eel | Uncommon | Hums a sweet song through its hollow body. | It is the same song the wall hums at night. |
| 205 | Barkclaw Crab | Rare | Lives in a bark shell like a cosy cabin. | Something knocks from inside the shell. The crab never answers. |
| 206 | Glimmer Gar | Rare | Sparkles like glitter in a jar. | Count its sparkles. There is one more every night. |
| 207 | Hush Jelly | Epic | Wobbles softly and never makes a sound. | When it floats by, every other sound stops too. |
| 208 | Stagfin Sturgeon | Legendary | Wears proud antlers made of driftwood. | It is very old. It remembers the lake before the wall. |
| 209 | Moonveil Manta | Mythic | Its wings shimmer like a moonlit curtain. | Look closely. Someone is peeking from behind the curtain. |
| 210 | The Fogwarden | Secret | A gentle giant wrapped in soft fog. | Nobody knows what is under the fog. Nobody asks twice. |
| 301 | Icicle Smelt | Common | Looks crunchy, but loves cuddles. | It stays cold in a warm tank. It stays cold when you hold it. |
| 302 | Snowball Puffer | Common | Puffs up as round as a snowball. | When it puffs, something rolls around inside. |
| 303 | Rime Seal | Uncommon | Claps its flippers for every skip. | It claps for Ripplejaws too. |
| 304 | Glint Char | Uncommon | Its scales flash like tiny mirrors. | In the mirrors, you are standing somewhere else. |
| 305 | Aurora Squid | Rare | Paints rainbow ribbons in the water. | The ribbons spell one word. The word is SOON. |
| 306 | Shardshell Turtle | Rare | Its shell is sparkly crystal. | Tap the crystal and something taps back. |
| 307 | Prism Narwhal | Epic | Its horn throws rainbows on the wall. | The rainbows always point at the cracks. |
| 308 | Bergback Orca | Legendary | Big, bouncy and loves belly flops. | Most of it stays under the water. More than fits in the lake. |
| 309 | Borealis Wyrm | Mythic | A dragon made of northern lights. | It came from far away. It says far away is gone now. |
| 310 | Hoarfrost Titan | Secret | A huge snowy friend with a frosty beard. | It sleeps with one eye open. The open eye watches the wall. |
| 901 | Crimson Koi | Epic | Cherry-candy scales and a sweet little pout. | It only rises under the Blood Moon. It always looks up first. |
| 902 | Bloodfin Shark | Legendary | Fins like candy-apple sails. | It circles the dock three times before it says hello. |
| 903 | Eclipse Serpent | Mythic | Half sun, half moon, all sparkle. | When it blinks, the sky goes dark. Check the moon is still there. |
