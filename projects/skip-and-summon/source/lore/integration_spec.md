# Integration Spec: Lore.luau and Quests.luau

Both files are `--!strict` ModuleScripts. Each returns a deep-frozen table with no requires and no game logic. Put them in `ReplicatedStorage/Shared/Data/`. The server owns all progress. The client reads the tables only for display.

## 1. Data schema

```luau
type Reward = { coins: number, luckyBait: number, cosmetic: string, lorePage: string } -- 0 / "" = none
type Objective = { type: string, count: number, target: string, nightOnly: boolean }
type Quest = {
	id: string, window: "Main" | "Daily" | "Night", stage: "Early" | "Mid" | "",
	title: string, giver: "Tullow" | "Ninnet" | "Coglin",
	objective: Objective, reward: Reward, loreDrip: string,
}
```

**Lore.luau**
- `world`: proper names (lake, hub, wall, towers, outside, sleeper, ichor, depth bands, gate sign).
- `premise`: short lore strings.
- `nightHappenings[]`: `{ id, name, lore }`. The ids are the happening ids used in quest targets.
- `hazards[]`, `mysteries[]`.
- `npcs[]`: `{ id, name, role, location, personality, questFocus, lines[] }`.
- `lorePages[]`: `{ id, title, text, source: "Pickup"|"Quest", location, condition, questId }`. `condition` is `""`, a weather name or a night happening id. Spawn the pickup only while the condition is active.
- `creatures[]`: `{ id: number, name, rarity, cute, creepy }`. There are 33 entries. The ids and names match the existing creature table.

**Quests.luau**
- `objectiveTypes[]`: the 14 allowed types.
- `intro[]`: `{ beat, attachTo, speaker, line, staging }`.
- `mainQuests[]`: 15 quests. The array order is the unlock order.
- `repeatableQuests[]`: 10 Daily and 7 Night quests.
- `hooks[]`: `{ id, name, summary, variesPlay }`.
- `firstsStickers[]` and `firstsRewards`, `weatherDares[]` and `weatherDareReward`, `grinlings[]` and `grinlingsReward`.

**Target encoding:** `""` means no target. `"Far"` counts Far and Shore. `"Shore"` counts Shore only. A rarity name means that rarity or better. A creature id is a string, so use `tonumber`. A night happening id or `"Any"`. `"Pickup"` counts world-pickup pages only. An NPC id is used by `TalkToNpc`. If `nightOnly` is true, count progress only during the night phase.

## 2. Objective types mapped to existing mechanics

| Type | Existing hook | Increment rule |
|---|---|---|
| SkipStones | Throw resolved | +1 per throw |
| BounceChain | Throw resolved (bounce count) | Set progress to count when bounces >= count (single throw) |
| ReachZone | Throw resolved (landing zone) | +1 if zone >= target (Near < Mid < Far < Shore) |
| SummonRarity | Creature summoned | +1 if rarity >= target |
| SummonCreature | Creature summoned | +1 if id == tonumber(target) |
| TrueFormWitness | True-form TURN fired for this player's summon | +1 |
| RipplejawFend | Fend success | +1 (a grab does not count and does not reset) |
| AquariumPlace | Creature placed in aquarium | +1 |
| AquariumVisit | Visit to another player's aquarium | +1 per unique owner per day |
| ShellsGive | Shells given | +1 per Shell |
| IndexProgress | Index unique count | Progress = current unique count (absolute, not delta) |
| NightHappening | Player participates in a happening (see triggers) | +1 if id == target or target == "Any" |
| LorePageCollect | Lore page pickup | +1 per new page (`"Pickup"` = source Pickup only) |
| TalkToNpc | NPC ProximityPrompt | +1 if npc id == target |

The existing daily quests (perfect throws, mutated catch, etc.) and weekly quests stay as they are. `repeatableQuests` adds to that pool. Draw 3 Daily per day and 2 Night per night, or match the current pool size.

## 3. Triggers

| Trigger | Fires from | Used by |
|---|---|---|
| `Join` | PlayerAdded after data load | Intro beat 1 (only if `introSeen == false`), daily/night quest roll, sign hints |
| `ThrowResult {bounces, zone}` | Server throw resolve | SkipStones, BounceChain, ReachZone, weather dares, stickers |
| `Summoned {id, rarity}` | Server roll | SummonRarity, SummonCreature, stickers |
| `TrueFormReveal {id, onboardingThrow?}` | Server true-form roll result | TrueFormWitness; intro beats 2 and 4 |
| `RipplejawResult {fended}` | Ripplejaw resolve | RipplejawFend; intro beat 5 (scripted grab respawn); hook h_secondgrab |
| `NightHappeningStart {id}` | Day/night scheduler | Spawn night-only pickups (lp_09), offer Night quests, enable Extra Lantern |
| `NightHappeningParticipate {id}` | Per happening: Eclipse/Ash/Rift = threw at least once during it; Lantern = reached the bonus throw; Eyes = opened the chest; Night Howl = online and in the map at its rise | NightHappening |
| `LorePagePickup {pageId}` | Pickup ProximityPrompt | LorePageCollect; grinlings use the same pickup with `tg_` ids |
| `NpcTalk {npcId}` | NPC ProximityPrompt | TalkToNpc; show a random line from `npcs[].lines` |
| `QuestComplete {questId}` | Quest service | Grant reward, show loreDrip, unlock the next main quest, grant `reward.lorePage` |

Rewards use the existing currency and cosmetic grant paths. No quest checks gamepasses or purchases.

## 4. UI touchpoints

- **"Next goal" pill** (existing): shows the active main quest title and progress. It first appears at intro beat 6 with mq_01.
- **Speech bubble**: a non-blocking billboard over the NPC, or near the HUD edge if the NPC is off-screen. It auto-hides after 2.5 s or on tap. Intro, NPC talk and quest-complete lore drips all use it.
- **Skip story button**: a small corner button shown during the intro. It sets `introSkipped = true` and suppresses beats 2-6.
- **Quest panel**: tabs for Main, Daily and Night, plus the Sticker Card. Night quests show a moon icon and expire at morning.
- **Lore Journal**: a new tab in the Index. It shows the 12 lore pages (locked silhouettes until found), the Grinlings row and the creature `cute`/`creepy` blurbs. Show the creepy line only after that creature's true form has been seen, or always for Commons.
- **Toasts**: quest complete, sticker pop, page found and Grinling found. Hint text stays at 8 words or fewer.
- **Weather dare**: one line under the pill while the weather window is active.

## 5. Save fields (add to the player profile)

```luau
story = {
	introSeen: boolean,
	introSkipped: boolean,
	mainQuestIndex: number,                -- 1..15, 16 = done
	mainProgress: number,
	repeatables: { [string]: { progress: number, claimed: boolean } }, -- active dq_/nq_ ids only
	dailyRollDay: number,                  -- UTC day of the last daily roll
	nightRollId: number,                   -- id of the last night cycle rolled
	lorePages: { [string]: boolean },
	grinlings: { [string]: boolean },
	stickers: { [string]: boolean },
	npcTalked: { [string]: boolean },
	weatherDareClaimed: number,            -- weather window id last claimed
	secondGrabDone: boolean,
}
```

Keep the existing once-per-account scripted Ripplejaw flag. Do not duplicate it.

## 6. Intro beats attached to the first 60 seconds

| Beat | Existing moment | Time |
|---|---|---|
| 1 | Spawn on dock (staging only, no text) | 0-2 s |
| 2 | Throw 1 Bubble Toad TURN snaps Spinefry | 9-12 s |
| 3 | Place in aquarium, +150 welcome coins | ~12 s |
| 4 | Throw 3 Dewfin Axolotl slow-mo forced turn | 25-34 s |
| 5 | Scripted Ripplejaw respawn, after the existing hint | 42-44 s |
| 6 | Throw 4 + "Next goal" pill (mq_01) | 50-60 s |

The beats add no waits and never block input. If a moment does not fire, its beat is dropped. mq_01 (skip 4 stones) starts counting after throw 4, so the pill opens at 0/4 and gives a fresh goal.
