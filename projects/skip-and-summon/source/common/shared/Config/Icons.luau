--!strict

-- Uploaded image ids. 0 keeps the in-game pixel grid until the PNG is published.
-- tools/assets/wire_ids.luau rewrites the two tables from assets/uploaded_assets.json.

-- wire:iconIds:start
local ids: { [string]: number } = {
	badge_glacier = 129528115394386,
	badge_mistwood = 107060531189306,
	badge_pebble_pond = 136989696949534,
	currency_coins = 81573253073123,
	currency_shards = 106885406514466,
	currency_shells = 114505366963389,
	item_arrow = 112586288722100,
	item_friend_luck = 137378540341665,
	item_golden_tide = 130521905688187,
	item_group = 134377015544032,
	item_luck_potion = 73130819396157,
	item_lucky_bait = 139005382439055,
	item_pass_auto = 70432571686280,
	item_pass_bucket = 101424948400009,
	item_pass_coins = 95360709124084,
	item_pass_offline = 99455581283192,
	item_pass_slots = 93264139386902,
	item_pass_turbo = 73355989591839,
	item_pointer = 82118905516657,
	item_private = 121160828676969,
	item_server_luck = 72713616274477,
	item_splash_ink = 86545446979537,
	item_splash_petal = 87236828648291,
	item_splash_starburst = 127332162637114,
	item_super_luck = 132025546164129,
	item_theme_cabin = 84422774330437,
	item_theme_midnight = 71395803141776,
	item_theme_sunset = 115894700723216,
	item_trail_bubble = 121764254673573,
	item_trail_comet = 112524258817433,
	item_trail_ember = 86563186420923,
	item_trail_ripple = 137864313542443,
	launcher_cannon = 91160052659576,
	launcher_catapult = 114508689031520,
	launcher_hand = 83728644250780,
	launcher_reed = 114745991352262,
	launcher_trebuchet = 137608441143718,
	launcher_willow = 129470267584368,
	plaque_bronze = 84940528055025,
	plaque_gold = 122509397060789,
	plaque_pearl = 91633294153394,
	plaque_silver = 113953203909772,
	stone_aurora_shard = 139136233962479,
	stone_comet_core = 83391730707183,
	stone_flat_slate = 83059512383028,
	stone_fogglass = 84765957415632,
	stone_frost_prism = 123020419436338,
	stone_mist_agate = 126259976827159,
	stone_moonskipper = 75476309778088,
	stone_pebble = 87302974789886,
	stone_river_disc = 129285147100414,
	tag_golden = 99163959502405,
	tag_huge = 95218470047217,
}
-- wire:iconIds:end

-- wire:largeIds:start
local largeIds: { [string]: number } = {
	badge_glacier = 86468300190352,
	badge_mistwood = 125514661764417,
	badge_pebble_pond = 95085988487986,
	plaque_bronze = 90735012476205,
	plaque_gold = 102249291473650,
	plaque_pearl = 72340576533410,
	plaque_silver = 82495875169578,
}
-- wire:largeIds:end

table.freeze(ids)
table.freeze(largeIds)

local Icons = {
	ids = ids,
	largeIds = largeIds,
}

-- Numeric id for `key`. 0 keeps the pixel-grid fallback.
function Icons.id(key: string): number
	local value = ids[key]
	if value == nil or value < 0 then
		return 0
	end
	return value
end

-- rbxassetid for a 32 px icon, or "" when the id is still 0.
function Icons.image(key: string): string
	local value = Icons.id(key)
	if value < 1 then
		return ""
	end
	return `rbxassetid://{value}`
end

return Icons
