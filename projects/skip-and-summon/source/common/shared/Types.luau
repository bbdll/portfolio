--!strict

export type Tier = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary" | "Mythic" | "Secret"

export type LakeId = "Pebble" | "Mistwood" | "Glacier"

export type ZoneId = "Near" | "Mid" | "Far" | "Shore"

export type CreatureRecord = {
	id: number,
	m: { number },
	s: boolean,
	h: boolean,
	t: number,
	lake: number,
	ob: boolean,
	g: boolean?,
	gAt: number?,
	by: string?,
	l: boolean?,
	reserve: string?,
}

export type ChainEvent = {
	tMs: number,
	distStuds: number,
	perfect: boolean,
}

export type ChainResult = {
	steps: number,
	perfectSteps: number,
	bestChain: number,
	reachFrac: number,
	landingStuds: number,
	zone: ZoneId,
	events: { ChainEvent },
	durationSec: number,
}

export type RollResult = {
	tier: Tier,
	creatureId: number,
	muts: { number },
	shiny: boolean,
	huge: boolean,
	luck: number,
}

export type ThrowState = {
	power: number,
	angle: number,
	pQ: number,
	aQ: number,
}

export type CatchInfo = {
	uid: number,
	creatureId: number,
	muts: { number },
	shiny: boolean,
	huge: boolean,
	oneInXLog: number,
	autoPlaced: boolean,
	sold: boolean,
	turned: boolean,
}

export type TankCreatureView = {
	creatureId: number,
	muts: { number },
	shiny: boolean,
	huge: boolean,
}

export type TankSnapshot = {
	plot: number,
	slots: { TankCreatureView },
	decor: { number },
	shells: number,
	incomePerSec: number,
}

export type WorldState = {
	weather: number,
	weatherEndsAt: number,
	surging: { number },
	surgingEndsAt: number,
	tide: number,
	tideEndsAt: number?,
	event: number,
	eventEndsAt: number,
	resolvedTideMult: number,
}

export type BoostState = {
	earnedBaitSec: number,
	earnedPotionSec: number,
	earnedSuperSec: number,
	paidPotionSec: number,
	paidSuperSec: number,
	friendMult: number,
	groupMult: number,
	tideMult: number,
	serverLuckMult: number,
	eventMult: number,
	tidePoints: number,
	serverLuckEndsAt: number,
}

export type QuestProgress = {
	id: string,
	p: number,
	c: boolean,
	-- Chain quests store the target from the lake of the throw that set `p`.
	goal: number?,
}

export type PlayerDataV1 = {
	Version: number,
	PaidCoins: number,
	NightClaims: { [string]: { [string]: boolean } },
	Coins: number,
	LifetimeCoins: number,
	Gear: {
		Stones: { [string]: boolean },
		Launchers: { [string]: boolean },
		Stone: number,
		Launcher: number,
	},
	Aquarium: {
		Slots: number,
		Filter: number,
		NightLight: number,
		Placed: { number },
		Decor: { number },
	},
	Creatures: { [string]: CreatureRecord },
	NextUid: number,
	Index: { [string]: number },
	Lakes: {
		Unlocked: { [string]: boolean },
		Current: number,
	},
	Items: {
		LuckyBait: number,
		LuckPotionEarned: number,
		LuckPotionPaid: number,
		SuperLuckEarned: number,
		SuperLuckPaid: number,
	},
	Boosts: {
		Earned: { [string]: number },
		Paid: { [string]: number },
	},
	Stats: {
		Throws: number,
		BestChain: number,
		BestBounces: number,
		RarestLog: number,
		WeekId: number,
		WeekBestChain: number,
		WeekBestBounces: number,
		WeekRarestLog: number,
		ShellsGiven: number,
		ShellsReceived: number,
		ShellsWeek: number,
		ShellsWeekId: number,
	},
	Login: {
		Streak: number,
		Best: number,
		LastDay: number,
		GraceUsedCycle: boolean,
	},
	Quests: {
		DayId: number,
		Daily: { QuestProgress },
		WeekId: number,
		Weekly: { QuestProgress },
	},
	Social: {
		ShellDay: number,
		ShellsToday: { [string]: boolean },
		CountedToday: number,
		GiftDay: number,
		GiftsSent: number,
		GiftsReceived: number,
		Outbox: { { id: string, uid: number, to: number, state: string, expiresAt: number? } },
		Inbox: { [string]: number },
		ReferralDone: boolean,
		Referrer: number,
		ReferralSent: boolean,
		ReferredPlayers: { [string]: boolean },
		ReferralsRewarded: number,
		VisitDay: number,
		Visited: { [string]: boolean },
	},
	Offline: {
		PaidThrough: number,
		Rate: number,
		NightLight: number,
		DoubleOffline: boolean,
		CoinsPass: boolean,
		Pending: number,
		BalanceAtPaidThrough: number,
	},
	Onboarding: {
		Step: number,
		ThrowsDone: number,
	},
	Cosmetics: {
		Owned: { [string]: boolean },
		Trail: string,
		Splash: string,
		Theme: string,
	},
	Event: {
		Id: string,
		Shards: number,
		Claimed: { [string]: boolean },
	},
	Codes: { [string]: boolean },
	Settings: { [string]: number },
	Purchases: {
		Ring: { string },
		Head: number,
		Set: { [string]: boolean },
	},
	ServerLuck: { [string]: { state: string, activatedAt: number, endsAt: number } },
	OneTime: { [string]: boolean },
	OneTimeComp: { [string]: boolean },
	PlaytimeSec: number,
	FirstJoin: number,
}

return nil
