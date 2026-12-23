--!strict

-- Placeholder English for UI chrome. Creature and mutation names stay in Config.
-- Claude replaces this copy; keys stay. Sentences are the GDD §11.3 lines.

local skip = {
	button = "SKIP",
	hintPower = "Tap in the green!",
	hintAngle = "Tap to throw!",
	powerPerfect = "PERFECT!",
	powerGood = "GOOD!",
	powerWeak = "WEAK",
	powerOvercharge = "TOO MUCH!",
	anglePerfect = "PERFECT!",
	angleGood = "GOOD",
	angleSteep = "STEEP",
	anglePlunk = "PLUNK!",
	skips = "%d SKIPS!",
	chain = "CHAIN %d",
	luck = "LUCK ×%s",
	zoneMid = "MID",
	zoneFar = "FAR!",
	zoneShore = "SHORE ×%s LUCK",
	autoOn = "Auto: Good only\nTap SKIP for Perfect!",
	faster = "New setting: Skip Speed",
	auto = "AUTO",
}

local reveal = {
	common = "COMMON",
	uncommon = "UNCOMMON",
	rare = "RARE",
	epic = "EPIC",
	legendary = "LEGENDARY",
	mythic = "MYTHIC",
	secret = "SECRET",
	shiny = "Shiny",
	huge = "Huge",
	night = "Night species",
	odds = "1 in %s",
	income = "+%s/s",
	place = "Place in Aquarium",
	keep = "Keep",
	sell = "Sell for %s",
	placeAsk = "Place here?",
	confirm = "Confirm",
	cancel = "Cancel",
	tankFull = "Tank full! Swap with your weakest (+%s/s)?",
	swap = "Swap",
	keepBucket = "Keep in bucket",
	sellAsk = "Sell %s for %s?",
	sellWord = "Sell",
	newIndex = "NEW! Added to your Index (%d/%d)",
	newNightIndex = "NEW night species! (%d/%d)",
	replay = "REPLAY",
	autoPlaced = "Auto-placed: %s (+%s/s)",
	mark = "Skip and Summon",
	close = "✕",
	trueForm = "TRUE FORM",
}

local shop = {
	use = "Use",
	paid = "Paid",
	shards = "%d Moon Shards",
	moonTrack = "%d shards earned · Marks at 200, 600 and 1,500",
	event = "Blood Moon",
	ownedItem = "%s ×%d",
	bait = "Lucky Bait",
	potion = "Luck Potion",
	super = "Super Luck",
	open = "Shop",
	details = "Details",
	buy = "Buy",
	close = "✕",
	reference = "Good/Good",
	lastThrow = "Last throw",
	tabs = "Stones · Launchers · Tank · Boosts · Robux",
	stones = "Stones",
	launchers = "Launchers",
	tank = "Tank",
	boosts = "Boosts",
	robux = "Robux",
	stoneCard = "More skips · Luck ×%s · Grip +%d%%",
	equipped = "Equipped ✓",
	equip = "Equip",
	locked = "🔒 Unlock %s to buy",
	need = "✕ Need %s more",
	boostCard = "%s · ×%s luck for %d min · %d R$",
	pending = "Confirming purchase…",
	soon = "Coming soon",
	confirmLate = "Still confirming. Try again.",
	thanks = "Thanks! %s added (×%d).",
	restrictedFooter = "Earn free potions from quests and login rewards!",
	robuxPrice = "%d R$",
	passPrice = "%s: %d R$",
	priceRange = "%s: %d–%d R$",
	nextGoal = "Next goal",
	owned = "Owned",
	already = "Already bought",
	stale = "Details changed. Review again.",
	review = "Review",
	equippedLine = "Equipped: %s",
	starter = "3 paid Luck Potions, Starter Ripple trail, 20 min income (min 5K)",
	restrictedStarter = "Starter Ripple trail only; no potions or coins",
	luckEffect = "×%s luck for %d min",
	serverLuck = "×2 luck for the whole server, 10 min",
	splashS = "20 min of current income (min 2K)",
	splashM = "2 h of current income (min 15K)",
	splashL = "8 h of current income (min 60K)",
	trailLine = "Permanent stone trail",
	splashLine = "Permanent splash effect",
	themeLine = "Permanent tank skin",
	privateLine = "Roblox private server, monthly",
	perRobuxS = "0.41 min per R$",
	perRobuxM = "0.60 min per R$",
	perRobuxL = "0.80 min per R$",
	trailOdds = "This trail does not change odds.",
	passAuto = "Automatic Good/Good throws; never Perfect",
	passTurbo = "2.5× flight and reveal speed. Free baseline: 1.5× after throw 10",
	passSlots = "Tank slot cap 24 → 30. 24 slots by coins",
	passOffline = "2× offline cap (3 → 6 h base, 12 h max)",
	passCoins = "2× aquarium income",
	passBucket = "Bucket capacity 50 → 150",
}

local hud = {
	inviteFailed = "Invites are unavailable right now.",
	auto = "Auto",
	autoOn = "Auto On",
	coins = "%s",
	pets = "Pets",
	jobs = "Jobs",
	earnEgg = "Earn more coins to hatch. Purchased coins cannot buy eggs.",
	income = "+%s/s",
	goalGear = "%s · %s",
	goalLake = "%s · %s\n%d %s species",
	tide = "Tide %d/%d",
	tideLive = "Tide ×%s Luck · %s",
	rain = "Rain %s",
	tailwind = "Tailwind",
	fog = "Fog",
	sunshower = "Sunshower",
	surging = "Surge · %s · %s",
	nightIn = "Night in %s",
	nightLeft = "Night · %s",
	luck = "Luck ×%s · %s",
	bait = "Bait ×%s · %s",
	server = "Server ×%s · %s",
	serverOn = "Server ×%s",
	friends = "Friends ×%s",
	aquarium = "Tank",
	shop = "Shop",
	lakes = "Lakes",
	quests = "Quests",
	visit = "Visit",
	invite = "Invite",
	bannerRare = "%s caught %s %s! · %s",
	bannerMythic = "%s! %s caught %s · %s",
	bannerSecret = "SECRET! %s caught %s · %s",
	bannerChain = "%s · Chain %d!",
	bannerServer = "%s · Server Luck ×%s · %s",
}

local aquarium = {
	header = "My Aquarium · %d/%d slots · +%s/s",
	addSlot = "Add Slot — %s",
	filter = "Filter Lv %d → %d (+%d%% income) — %s",
	night = "Night Light %d → %d (+%d min offline) — %s",
	slotsMax = "Slots maxed (%d). +6 Slots pass: %d R$",
	filterMax = "Filter MAX",
	place = "Place",
	remove = "Remove",
	lock = "Lock 🔒",
	unlock = "Unlock",
	gift = "Gift 🎁",
	pendingGift = "Gift pending",
	sell = "Sell",
	sellAsk = "Sell %s for %s?",
	bulk = "Review bucket sale",
	batch = "First %d of %d eligible · %s coins",
	confirmBatch = "Confirm sale",
	inBatch = "In this sale · %s coins",
	includeMythic = "Include Mythic+",
	decor = "Decor (%d/%d) · Style %d",
	placeDecor = "Place decor",
	autoPlaced = "Auto-placed: %s (+%s/s)",
	houseName = "%s's Aquarium",
	prev = "Previous",
	next = "Next",
	displayHuge = "Display Huge · %s",
	displayHugeOn = "Slot %d · Showing ✓",
	displayHugeOff = "Slot %d",
}

local lakes = {
	header = "Lakes",
	card = "%s · %d m · Creatures ×%s income · Luck cap %s",
	gate = "Unlock: %s 🪙 + %d/%d %s creatures (%d/%d)",
	unlock = "Unlock",
	travel = "Travel",
	here = "You are here",
	later = "Coming soon: %s",
}

local quests = {
	story = "Story",
	codes = "Codes",
	codeHint = "Enter a code",
	redeem = "Redeem",
	invalid = "Use 1–20 letters or numbers.",
	refused = "That code expired or you already used it.",
	claimed = "Claimed",
	daily = "Daily",
	weekly = "Weekly",
	tomorrow = "Reward claimed. Check back after midnight UTC.",
	names = {
		["400 throws"] = "Skip stones",
		["50 Perfect throws"] = "Perfect throws",
		["catch 3 Legendary+"] = "Catch Legendary or better",
		["give 15 Shells"] = "Give Shells",
		["catch 1 Shiny or Huge"] = "Catch a Shiny or Huge creature",
		["Reach a chain"] = "Best chain",
		["Catch a mutated creature"] = "Catch mutated creatures",
	},
	chapters = {
		{
			title = "Pebble Pond · A loose plank",
			line = "I dropped a stone through the dock. It knocked twice from below. A Bubble Toad handed it back.",
			hint = "Make your first catch.",
		},
		{
			title = "Plinkwillow · Lost property",
			line = "The ferryman keeps a box of lost dreams. I found mine under a wet mitten. It still smelled of toast.",
			hint = "Open Plinkwillow Lake.",
		},
		{
			title = "Blinkfrost · Under the ice",
			line = "Violet moonjuice runs through the ice. Follow one vein and you’ll find the next stone you throw.",
			hint = "Open Blinkfrost Lake.",
		},
		{
			title = "The Lullwall · Last ride",
			line = "I counted thirty names on the carousel. The Plinkmother crossed out the last one and wrote mine. The ride starts at dusk.",
			hint = "Find all 30 regular species in Plinkmere.",
		},
	},
	header = "Quests",
	login = "Login",
	row = "%s · %d/%d",
	claim = "Claim",
	day = "Day %d reward: %s",
	minutes = "%d min of income",
	bait = "Lucky Bait ×%d",
	potion = "Luck Potion ×%d",
	super = "Super Luck ×%d",
	settings = "Settings",
	index = "Index",
}

local index = {
	header = "Index",
	count = "%d/%d",
	caught = "%s · %d",
	hint = "%s · %s",
	hintZone = "%s · %s · Try %s zone",
	epicZone = "Far",
	milestoneBait = "%d/%d → Lucky Bait ×%d",
	milestoneLuck = "%d/%d → +%d%% permanent luck",
	milestoneDone = "Lake badge",
	nightHeader = "Night species %d/%d",
	nightSub = "Catch them by day, too. Night lasts 8 min.",
	nightCaught = "%s · %d",
	nightTier = "%s · Night",
	nightHint = "%s · %s · %.1f× base odds at night",
}

local settings = {
	header = "Settings",
	sound = "Sound",
	comfort = "Comfort",
	play = "Play",
	other = "Other",
	passOnly = "Pass owners only",
	music = "Music",
	sfx = "Sound Effects",
	ui = "UI Sounds",
	shake = "Screen Shake",
	flashes = "Reduced Flashes",
	numbers = "Floating Numbers",
	clip = "Clip Camera",
	speed = "Skip Speed",
	autoPlace = "Auto-place better catches",
	autoSell = "Auto-sell when bucket is full",
	autoSkip = "Auto Skip",
	stones = "Show other players' stones",
	announcements = "Global announcements",
	spooky = "Spooky effects",
	spookyFull = "Full",
	spookyMild = "Mild",
	spookyNote = "Comfort only. The age rating stays the same.",
	on = "On",
	off = "Off",
	clipOff = "Off",
	clipBig = "Big moments",
	clipAlways = "Always",
	speed1 = "1×",
	speed15 = "%s×",
	speedTurbo = "%s× (Turbo)",
	sellOff = "Off",
	sellCommon = "Commons",
	sellUncommon = "Commons + Uncommons",
	saved = "✓",
}

local visit = {
	empty = "No neighbours yet. Invite a friend from the dock.",
	header = "Visit an aquarium",
	row = "%s · +%s/s · Style %d · 🐚 %s",
	rowNoRate = "%s · Style %d · 🐚 %s",
	go = "Go",
	owner = "%s's Aquarium",
	shell = "Give a Shell 🐚",
	given = "Shell given! (%d/%d today)",
	already = "You already gave %s a Shell today.",
	daily = "Daily Shells used (%d/%d). Back tomorrow!",
}

local gift = {
	header = "Gift 🎁",
	hold = "Hold to gift %s to %s. Gifts are one-way. You will not get anything back.",
	incoming = "%s wants to gift you a %s. Accept?",
	accept = "Accept",
	decline = "Decline",
	locked = "Gifting unlocks after 2 hours of play.",
	full = "%s can't receive more gifts today.",
}

local welcome = {
	title = "Welcome back!",
	offline = "Your tank earned %s while you were away.",
	claim = "Claim",
	login = "Day %d reward: %s",
	upsell = "Upgrade the Night Light to earn for longer offline.",
}

local odds = {
	header = "Odds panel",
	creatures = "Creatures",
	mutations = "Mutations",
	variants = "Variants",
	none = "none",
	variantNone = "None",
	both = "Shiny · Huge",
	surging = "Surging",
	footer = "If your next throw matches your last one: LUCK ×%s (Stone ×%s · %s ×%s · %s ×%s · %d skips · %d Perfect · Chain %d)",
	compare = "Legendary: 1 in %s → 1 in %s · Mythic: 1 in %s → 1 in %s · Secret: 1 in %s → 1 in %s",
	heading = "If your next throw matches this quality",
	noChange = "No change: luck is already at the cap",
	quality = "Good/Good",
}

local onboard = {
	flatSlate = "Buy Flat Slate for 200 coins",
	equipped = "Equipped: Flat Slate",
	fend = "Murky water hides Ripplejaws. Tap to fend!",
}

-- Night happenings banner (Config/Night has the per-happening lines).
local night = {
	nightFalls = "Nightfall! Stay in the light.",
	soon = "%s in %ds",
	left = "%s · %ds",
	leftHud = "%s · %s · %ds",
	dawn = "Daybreak!",
}

local gore = {
	fend = "Fend",
}

local leaderboards = {
	header = "Leaderboards",
	global = "Global",
	weekly = "Weekly",
	server = "This server",
	loading = "Loading scores",
	empty = "No scores yet",
	error = "✕ Could not load scores",
	retry = "Retry",
}

local toast = {

	bucket = "Bucket full — place or sell a catch to make room.",
	rejected = "Can’t do that yet.",
	placed = "Placed!",
	removed = "Removed",
	sold = "Sold!",
	code = "Code redeemed!",
	invite = "+10% luck per friend!",
	already = "Already bought",
	soon = "Coming soon",
}

table.freeze(skip)
table.freeze(reveal)
table.freeze(shop)
table.freeze(hud)
table.freeze(aquarium)
table.freeze(lakes)
table.freeze(quests)
table.freeze(index)
table.freeze(settings)
table.freeze(visit)
table.freeze(gift)
table.freeze(welcome)
table.freeze(odds)
table.freeze(onboard)
table.freeze(gore)
table.freeze(leaderboards)
table.freeze(toast)

-- Fun Pack panel labels. Toasts, names and descriptions come from Config/FunPack (Codex design file).
local fun = {
	titles = "Titles",
	wearing = "Wearing",
	clearTitle = "Take off title",
	done = "Done",
	night = "(night)",
	notFound = "Not found yet",
	streak = "Streak",
	minutes = "+%g min coins",
	bait = "+%d Lucky Bait",
	potion = "+%d Luck Potion",
	newSet = "New set in %s",
}

local Strings = {
	skip = skip,
	reveal = reveal,
	shop = shop,
	hud = hud,
	aquarium = aquarium,
	lakes = lakes,
	quests = quests,
	index = index,
	settings = settings,
	visit = visit,
	gift = gift,
	welcome = welcome,
	odds = odds,
	onboard = onboard,
	gore = gore,
	night = night,
	leaderboards = leaderboards,
	toast = toast,
	Fun = fun,
}

table.freeze(Strings)
return Strings
