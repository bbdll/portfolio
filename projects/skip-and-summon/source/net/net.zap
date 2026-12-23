opt server_output = "../common/shared/Net/Server.luau"
opt client_output = "../common/shared/Net/Client.luau"
opt types_output = "../common/shared/Net/Types.luau"

-- Wire ids are the numeric ids in Config. Plot index (u8) identifies a plot.
-- GoreEvent.userId is the acting player's UserId, stored as f64 so it is not truncated.

type GearKind = enum { Stone, Launcher }
type UpgradeKind = enum { Slot, Filter, NightLight }
type ItemId = enum { LuckyBait, LuckPotion, SuperLuck }
type ItemPool = enum { Earned, Paid }
type SettingKey = enum { Shake, Music, SFX, UI, ClipCam, AutoPlace, Numbers, Flashes, AutoSkip, SkipSpeed, AutoSell, ShowStones, Announcements, Spooky }
type AnnounceKind = enum { Rare, Global, Secret, Chain, ServerLuck, Divine }

type TokenPayload = struct {
	aimCycle: u16,
	id: u32,
	seed: u16,
	powerPeriodMs: u16,
	anglePeriodMs: u16,
	issuedAt: f64,
}

type BounceWire = struct {
	tMs: u16,
	distStuds: u16,
	perfect: u8(0..1),
}

type CatchInfo = struct {
	uid: u32,
	creatureId: u16,
	muts: u8[0..2],
	shiny: boolean,
	huge: boolean,
	oneInXLog: u16,
	autoPlaced: boolean,
	sold: boolean,
	turned: boolean,
}

type ThrowResultPayload = struct {
	tokenId: u32,
	landingStuds: u16,
	events: BounceWire[60],
	zone: u8(1..4),
	luck: f32,
	catch: CatchInfo,
	slowMo: boolean,
	flightStart: f64,
}

type ThrowEchoPayload = struct {
	plot: u8(1..4),
	bounces: u8,
	reachPct: u8(0..100),
	tier: u8(1..7),
}

type TokenRef = struct {
	tokenId: u32,
}

type PlaceCreaturePayload = struct {
	uid: u32,
	slot: u8(1..30),
}

type RemoveCreaturePayload = struct {
	slot: u8(1..30),
}

type SellCreaturesPayload = struct {
	uids: u32[1..50],
	includeMythic: boolean,
}

type LockCreaturePayload = struct {
	uid: u32,
	locked: boolean,
}

type GearPayload = struct {
	kind: GearKind,
	id: u8,
}

type BuyUpgradePayload = struct {
	kind: UpgradeKind,
}

type BuyDecorPayload = struct {
	decorId: u8,
	spot: u8(1..6),
}

type LakePayload = struct {
	lakeId: u8,
}

type UseItemPayload = struct {
	itemId: ItemId,
	pool: ItemPool,
}

type OfferPayload = struct {
	offerId: u8,
}

type LeaderboardRequest = struct {
	board: u8,
	scope: u8,
	page: u8(0..9),
}

-- f64, not the u32 in GDD §14.3: Aquarium Value can exceed 2^32 and must stay an exact integer below 2^53 (§14.8).
type LeaderboardRow = struct {
	name: string.utf8(1..20),
	value: f64,
}

type LeaderboardPagePayload = struct {
	board: u8,
	scope: u8,
	page: u8(0..9),
	rows: LeaderboardRow[0..10],
}

type QuestClaimPayload = struct {
	index: u8(1..5),
	weekly: boolean,
}

type PlotPayload = struct {
	plot: u8(1..4),
}

type GiftOfferPayload = struct {
	plot: u8(1..4),
	uid: u32,
}

type GiftRespondPayload = struct {
	transferId: string.utf8(16),
	accept: boolean,
}

type RedeemCodePayload = struct {
	code: string.utf8(1..20),
}

type SetSettingPayload = struct {
	key: SettingKey,
	value: u8(0..100),
}

type ItemCounts = struct {
	luckyBait: u8(0..99),
	luckPotionEarned: u8(0..99),
	luckPotionPaid: u8(0..99),
	superLuckEarned: u8(0..99),
	superLuckPaid: u8(0..99),
}

type QuestWire = struct {
	id: string.utf8(1..32),
	progress: u16,
	goal: u16?,
	claimed: boolean,
}

type QuestState = struct {
	daily: QuestWire[0..3],
	weekly: QuestWire[0..5],
}

type GearState = struct {
	stone: u8,
	launcher: u8,
}

type MoonWallet = struct {
    shards: f64,
    earned: f64,
    owned: u8[0..4],
}

type DataProjection = struct {
    moon: MoonWallet,
	slots: u8(6..30),
	filter: u8(0..50),
	nightLight: u8(0..4),
	stone: u8,
	launcher: u8,
	lake: u8(1..6),
	items: ItemCounts,
	quests: QuestState,
	streak: u8(0..7),
	onboardingStep: u8(0..13),
	throwsDone: u16,
	autoSkip: u8(0..1),
	skipSpeed: u8(0..2),
	autoSell: u8(0..2),
	showStones: u8(0..1),
	announcements: u8(0..1),
	pendingOffline: f64,
	ownedStones: u8[0..8],
	ownedLaunchers: u8[0..5],
}

type OwnerCreature = struct {
	lake: u8,
	reserved: boolean,
	uid: u32,
	creatureId: u16,
	muts: u8[0..2],
	shiny: boolean,
	huge: boolean,
	locked: boolean,
	slot: u8(0..30),
}

type IndexCount = struct {
	creatureId: u16,
	count: u32,
}

type TankCreature = struct {
	creatureId: u16,
	muts: u8[0..2],
	shiny: boolean,
	huge: boolean,
}

type TankSnapshot = struct {
	plot: u8(1..4),
	slots: TankCreature[0..30],
	decor: u8[0..6],
	shells: u32,
	incomePerSec: f64,
}

type PlotRelease = struct {
	plot: u8(1..4),
}

type WorldState = struct {
	weather: u8(0..4),
	weatherEndsAt: f64,
	surging: u16[3],
	surgingEndsAt: f64,
	tide: u16,
	tideEndsAt: f64?,
	event: u8,
	eventEndsAt: f64,
	resolvedTideMult: f32,
}

type BoostState = struct {
	earnedBaitSec: f32,
	earnedPotionSec: f32,
	earnedSuperSec: f32,
	paidPotionSec: f32,
	paidSuperSec: f32,
	friendMult: f32,
	groupMult: f32,
	tideMult: f32,
	serverLuckMult: f32,
	eventMult: f32,
	tidePoints: u16,
	serverLuckEndsAt: f64,
}

type SnapshotPayload = struct {
	coins: f64,
	earnedCoins: f64,
	incomePerSec: f64,
	data: DataProjection,
	inventory: OwnerCreature[0..180],
	index: IndexCount[0..41],
	unlockedLakes: u8[0..6],
	plots: TankSnapshot[0..4],
	world: WorldState,
	boosts: BoostState,
	clipCam: u8(0..2),
	flashes: u8(0..1),
	shake: u8(0..100),
	numbers: u8(0..1),
	music: u8(0..100),
	sfx: u8(0..100),
	ui: u8(0..100),
	autoPlace: u8(0..1),
	autoSkipPass: boolean,
	turboPass: boolean,
	extraSlotsPass: boolean,
	doubleOfflinePass: boolean,
	doubleCoinsPass: boolean,
	bigBucketPass: boolean,
	plotId: u8(0..4),
	bucketCap: u16,
	oneTimeStarter: boolean,
	oneTimeRestricted: boolean,
	spooky: u8(0..1),
}

type StateDeltaPayload = struct {
    moon: MoonWallet?,
    filter: u8(0..50)?,
    nightLight: u8(0..4)?,
    streak: u8(0..7)?,
	coins: f64?,
	earnedCoins: f64?,
	incomePerSec: f64?,
	items: ItemCounts?,
	slots: u8?,
	gear: GearState?,
	quests: QuestState?,
	welcomeOffline: f64?,
	lake: u8?,
	unlockedLakes: u8[0..6]?,
	throwsDone: u16?,
	inventory: OwnerCreature[0..180]?,
	index: IndexCount[0..41]?,
	shellPlot: u8?,
}

type InventoryAction = enum { Place, Remove, Sell }

type InventoryAckPayload = struct {
	action: InventoryAction,
	code: u16,
}

type QuoteRequestPayload = struct {
	productIndex: u8(1..32),
}

type ConfirmQuotePayload = struct {
	productIndex: u8(1..32),
	quoteId: u32,
}

type QuotePayload = struct {
	productIndex: u8(1..32),
	quoteId: u32,
	productId: u32,
	heading: string.utf8(1..240),
	detail: string.utf8(1..240),
	legendaryBefore: u32,
	legendaryAfter: u32,
	mythicBefore: u32,
	mythicAfter: u32,
	secretBefore: u32,
	secretAfter: u32,
	referencePages: u8,
	lastPages: u8,
}

type QuoteRowWire = struct {
	creatureId: u16,
	mut0: u8,
	mut1: u8,
	variant: u8(0..3),
	probability: f32,
}

type QuoteRowsPayload = struct {
	quoteId: u32,
	quality: u8(0..1),
	page: u8(1..255),
	pages: u8(1..255),
	rows: QuoteRowWire[0..32],
}

type PurchasePromptPayload = struct {
	productIndex: u8(1..32),
	quoteId: u32,
	productId: u32,
}

type FunnelName = enum { Shop, LakeUnlock, Gift, Visit, OfflineReturn, BloodMoon }

type FunnelStepPayload = struct {
	funnel: FunnelName,
	step: u8(1..4),
}

type PlatformName = enum { Touch, KBM, Gamepad }

type SessionHelloPayload = struct {
	platform: PlatformName,
}

type ClientMarkerPayload = struct {
	lake: u8(1..3),
}

type AnnouncePayload = struct {
	kind: AnnounceKind,
	name: string.utf8(1..20),
	creatureId: u16,
	muts: u8[0..2],
	oneInXLog: u16,
	value: u16,
}

type GiftIncomingPayload = struct {
	transferId: string.utf8(16),
	fromName: string.utf8(1..20),
	catch: CatchInfo,
}

type NoticePayload = struct {
	code: u16,
}

-- Client intents
event RequestToken = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
	data: u16,
}

event CancelAim = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
}

event LockPower = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
	data: TokenRef,
}

event LockAngle = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
	data: TokenRef,
}

event PlaceCreature = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
	data: PlaceCreaturePayload,
}

event RemoveCreature = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
	data: RemoveCreaturePayload,
}

event SellCreatures = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
	data: SellCreaturesPayload,
}

event LockCreature = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
	data: LockCreaturePayload,
}

event BuyGear = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
	data: GearPayload,
}

event Equip = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
	data: GearPayload,
}

event BuyUpgrade = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
	data: BuyUpgradePayload,
}

event BuyDecor = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
	data: BuyDecorPayload,
}

event UnlockLake = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
	data: LakePayload,
}

event TravelLake = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
	data: LakePayload,
}

event UseItem = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
	data: UseItemPayload,
}

event BuyEventOffer = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
	data: OfferPayload,
}

event RequestLeaderboard = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
	data: LeaderboardRequest,
}

event ClaimOffline = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
}

event ClaimLogin = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
}

event ClaimQuest = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
	data: QuestClaimPayload,
}

event Visit = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
	data: PlotPayload,
}

event GiveShell = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
	data: PlotPayload,
}

event GiftOffer = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
	data: GiftOfferPayload,
}

event GiftRespond = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
	data: GiftRespondPayload,
}

event RedeemCode = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
	data: RedeemCodePayload,
}

event SetSetting = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
	data: SetSettingPayload,
}

event RequestSnapshot = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
}

event RequestQuote = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
	data: QuoteRequestPayload,
}

event ConfirmQuote = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
	data: ConfirmQuotePayload,
}

event FunnelStep = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
	data: FunnelStepPayload,
}

event SessionHello = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
	data: SessionHelloPayload,
}

event ClientMarker = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
	data: ClientMarkerPayload,
}

-- Server → client
event Token = {
	from: Server,
	type: Reliable,
	call: ManyAsync,
	data: TokenPayload,
}

event ThrowResult = {
	from: Server,
	type: Reliable,
	call: ManyAsync,
	data: ThrowResultPayload,
}

event ThrowEcho = {
	from: Server,
	type: Unreliable,
	call: ManyAsync,
	data: ThrowEchoPayload,
}

event LeaderboardPage = {
	from: Server,
	type: Reliable,
	call: ManyAsync,
	data: LeaderboardPagePayload,
}

event Snapshot = {
	from: Server,
	type: Reliable,
	call: ManyAsync,
	data: SnapshotPayload,
}

event StateDelta = {
	from: Server,
	type: Reliable,
	call: ManyAsync,
	data: StateDeltaPayload,
}

event TankUpdate = {
	from: Server,
	type: Reliable,
	call: ManyAsync,
	data: TankSnapshot,
}

event PlotReleased = {
	from: Server,
	type: Reliable,
	call: ManyAsync,
	data: PlotRelease,
}

event World = {
	from: Server,
	type: Reliable,
	call: ManyAsync,
	data: WorldState,
}

event Announce = {
	from: Server,
	type: Reliable,
	call: ManyAsync,
	data: AnnouncePayload,
}

event GiftIncoming = {
	from: Server,
	type: Reliable,
	call: ManyAsync,
	data: GiftIncomingPayload,
}

event Notice = {
	from: Server,
	type: Reliable,
	call: ManyAsync,
	data: NoticePayload,
}

event InventoryAck = {
	from: Server,
	type: Reliable,
	call: ManyAsync,
	data: InventoryAckPayload,
}

event Quote = {
	from: Server,
	type: Reliable,
	call: ManyAsync,
	data: QuotePayload,
}

event QuoteRows = {
	from: Server,
	type: Reliable,
	call: ManyAsync,
	data: QuoteRowsPayload,
}

event PurchasePrompt = {
	from: Server,
	type: Reliable,
	call: ManyAsync,
	data: PurchasePromptPayload,
}

type GoreKind = enum { Turn, Prey, Telegraph, Grab, Respawn, Fended, Predation, Yawn }

-- userId is a Roblox UserId. f64 keeps every integer below 2^53, which covers UserId.
type GoreEventPayload = struct {
	kind: GoreKind,
	userId: f64,
	creatureId: u16,
	seed: u32,
	at: f64,
	plotId: u8(0..4),
}

type FendTapPayload = struct {
	nonce: u32,
}

event GoreEvent = {
	from: Server,
	type: Reliable,
	call: ManyAsync,
	data: GoreEventPayload,
}

event FendTap = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
	data: FendTapPayload,
}

event GoreHookDone = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
}

type PetActionKind = enum { Equip, Unequip, Release, EquipBest }

type HatchEggPayload = struct {
	egg: u8(1..8),
}

type PetActionPayload = struct {
	action: PetActionKind,
	uid: u32,
}

type PetWire = struct {
	uid: u32,
	petId: u16,
}

type PetStatePayload = struct {
	owned: PetWire[0..60],
	equipped: u32[0..3],
	seen: u16[0..32],
	luck: f32,
	coins: f32,
	power: f32,
	night: f32,
	hatchedUid: u32,
	hatchedPetId: u16,
	unlockedPetId: u16,
}

event HatchEgg = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
	data: HatchEggPayload,
}

event PetAction = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
	data: PetActionPayload,
}

event PetState = {
	from: Server,
	type: Reliable,
	call: ManyAsync,
	data: PetStatePayload,
}

-- Fun & Replayable Activities Pack v1 (lake targets, shore secrets, challenges, titles).
-- Indexes are 1-based positions in Config/FunPack lists; 0 means none.
type FunCode = enum { Hit, Streak, Break, BestBounce, BestDist, Secret, SecretRare, Wait, Challenge, Title }
type FunActionKind = enum { Wear, Clear }

type FunTargetWire = struct {
	id: u16,
	kind: u8,
	frac: f32,
	dir: u8(0..1),
	spawnAt: f64,
	endsAt: f64,
}

type FunRowWire = struct {
	idx: u8,
	p: u16,
	done: boolean,
}

type FunWaitWire = struct {
	spot: u8,
	readyAt: f64,
}

type FunStatePayload = struct {
	plot: u8,
	lake: u8,
	streak: u16,
	bestStreak: u16,
	burst: u8,
	targets: FunTargetWire[0..3],
	board: FunRowWire[0..6],
	boardEndsAt: f64,
	titles: u8[0..16],
	title: u8,
	kinds: u16[0..12],
	waits: FunWaitWire[0..40],
	targetHits: u32,
	secretsFound: u32,
	challengesDone: u32,
	nightCatches: u32,
	bestBounces: u16,
}

type FunPingPayload = struct {
	targetId: u16?,
	impact: f32?,
	code: FunCode,
	key: u8,
	n: f64,
	delay: f32,
}

type FunActionPayload = struct {
	action: FunActionKind,
	title: u8,
}

event FunState = {
	from: Server,
	type: Reliable,
	call: ManyAsync,
	data: FunStatePayload,
}

event FunPing = {
	from: Server,
	type: Reliable,
	call: ManyAsync,
	data: FunPingPayload,
}

event FunAction = {
	from: Client,
	type: Reliable,
	call: SingleAsync,
	data: FunActionPayload,
}
