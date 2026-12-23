--!strict
-- Oyun servisi: Selam'ın saf kurallarını (GameActions, IncomeTick, HudModel) oyuna bağlar.
--  * İstemci yalnızca niyet gönderir ("Eylem"): oran sınırı → Validate.action → GameActions.apply.
--    Para, fiyat, sonuç hep sunucuda; istemci yalnızca gösterir.
--  * Pasif gelir her saniye sunucuda (IncomeTick.step); oynama süresi de orada sayılır.
--  * AUTO (Starter Paws autoBox): açık ve pass'i olan oyuncuya sunucu kutu açar.
--  * HUD verisi (HudModel.build + kutu bekleme bilgisi) saniyede bir "Hud" ile gider; eylem
--    sonuçları ve olaylar "Sonuc" ile (kutu açılışı, bildirimler).
-- Oyuncu başına tek eylem aynı anda (busy): Unique talebi gibi bekleyen işlemde veri ikiye yazılmaz.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Boxes = require(Shared:WaitForChild("Boxes"))
local CafeCustomers = require(Shared:WaitForChild("CafeCustomers"))
local CafeSave = require(Shared:WaitForChild("CafeSave"))
local CatBehavior = require(Shared:WaitForChild("CatBehavior"))
local CatCatalog = require(Shared:WaitForChild("CatCatalog"))
local Decor = require(Shared:WaitForChild("Decor"))
local GameActions = require(Shared:WaitForChild("GameActions"))
local HudModel = require(Shared:WaitForChild("HudModel"))
local Hooks = require(Shared:WaitForChild("Hooks"))
local IncomeTick = require(Shared:WaitForChild("IncomeTick"))
local Progression = require(Shared:WaitForChild("Progression"))
local PlaytimeRewards = require(Shared:WaitForChild("PlaytimeRewards"))
local Events = require(Shared:WaitForChild("Events"))
local CafeTier = require(Shared:WaitForChild("CafeTier"))
local Passes = require(Shared:WaitForChild("Passes"))
local Roster = require(Shared:WaitForChild("Roster"))
local Validate = require(Shared:WaitForChild("Validate"))

local Server = script.Parent
local CafeCats = require(Server:WaitForChild("CafeCats"))
local CafeData = require(Server:WaitForChild("CafeData"))
local CafeDecor = require(Server:WaitForChild("CafeDecor"))
local CafeWorld = require(Server:WaitForChild("CafeWorld"))
local CatTreeMap = require(Server:WaitForChild("CatTreeMap"))
local Net = require(Server:WaitForChild("Net"))
local Store = require(Server:WaitForChild("Store"))

local GameService = {}

GameService.TICK = 1 -- sn: gelir adımı ve HUD
GameService.AUTO_TICK = 0.25 -- sn: AUTO kutu denemesi

type State = {
	player: Player,
	data: CafeSave.Data,
	session: GameActions.Session,
	rng: Random,
	busy: boolean,
	auto: boolean,
	autoBox: string,
	lastTick: number,
	friends: number,
	decorPending: boolean,
	seatKey: string,
	tipTimes: { [string]: number },
}

local states: { [Player]: State } = {}

-- Eylemden sonra kafe kedileri, dekor ya da dış görünüm yeniden yayınlanır.
local CAT_EVENTS = {
	box_opened = true,
	cat_moved = true,
	cat_sold = true,
	cats_sold = true,
	cats_equipped = true,
	fused = true,
	spa_changed = true,
	rebirth = true,
	cat_cared = true,
	accessory_equipped = true, -- S5.3 kafedeki kedi yeniden giyinir
	accessory_unequipped = true,
	showcase_set = true, -- S5.5 vitrin yıldızı
}
local DECOR_EVENTS = { decor_placed = true, decor_removed = true } -- yalnızca yerleşimi değiştirenler

local hudRemote = Net.clientEvent("Hud")
local resultRemote = Net.clientEvent("Sonuc")
local announceRemote = Net.clientEvent("Duyuru") -- S5.5 sunucu duyurusu (Mythic+ kedi, Legendary+ pet)

-- Takılı pet (S5.4) ya da Starter Paws peti: istemciler takip eden peti çizer ("EvcilKedi").
local function updatePet(state: any)
	local data = state.data
	local equipped = data.pets and data.pets.equipped
	local pass = Store.effects(state.player).pet
	state.player:SetAttribute("EvcilKedi", equipped or pass)
end

local IS_STUDIO = RunService:IsStudio()
local uniqueStore: DataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(if IS_STUDIO then "KediKafesi_Unique_Studio" else "KediKafesi_Unique")
	end)
	uniqueStore = if ok then result else nil
end

local function now(): number
	return Workspace:GetServerTimeNow()
end

-- Unique "Pawsocks": oyunda tek. Küresel talep (UpdateAsync); başarısızsa kutu yeniden zar atar.
local function claimUnique(userId: number): boolean
	local store = uniqueStore
	if not store then
		return false
	end
	local granted = false
	local ok = pcall(function()
		store:UpdateAsync("pawsocks", function(old)
			granted = false
			if old ~= nil then
				return nil
			end
			granted = true
			return { userId = userId, at = os.time() }
		end)
	end)
	return ok and granted
end

-- S5.5 sunucu hedefi: bu saat sunucuda açılan toplam kutu (saat başı sıfırlanır)
local serverHour, serverBoxes = 0, 0
local function serverBoxesNow(t: number): number
	local hour = math.floor(t / 3600)
	if hour ~= serverHour then
		serverHour, serverBoxes = hour, 0
	end
	return serverBoxes
end

local function context(state: State): GameActions.Context
	local player = state.player
	local t = now()
	return {
		now = t,
		random = function()
			return state.rng:NextNumber()
		end,
		session = state.session,
		userId = player.UserId,
		passes = Store.effects(player) :: any,
		event = Events.contextAt(t) :: any, -- Catnip Rain / Cat Party: luck
		friends = state.friends,
		star = state.data.cafe.tier,
		serverBoxes = serverBoxesNow(t),
		claimUnique = function()
			return claimUnique(player.UserId)
		end,
	}
end

-- İstemciye gidecek olay listesi: Roblox uzak olayları karışık tablo taşıyamaz, sadeleştirilir.
local function clientEvents(events: { any }): { any }
	local out = {}
	for _, e in events do
		if e.kind == "box_opened" then
			table.insert(out, {
				kind = "box_opened",
				box = e.box,
				result = { tier = e.result.tier, mutation = e.result.mutation }, -- Toasts okur
				tier = e.result.tier,
				mutation = e.result.mutation,
				luck = e.result.luck,
				catId = e.cat and e.cat.catId,
				size = e.cat and e.cat.size,
				value = if e.cat then Roster.value(e.cat) else 0, -- saniyelik kazanç (açılış ekranı)
				uid = e.cat and e.cat.uid,
				placed = e.placed,
				autoSold = e.autoSold,
				soldFor = e.soldFor,
				newSpecies = e.newSpecies,
				fusedCount = if type(e.fused) == "table" then #e.fused else 0,
				hype = e.hype, -- S5.4 kutlama düzeyi 0–3
				guarantee = e.guarantee, -- "lucky_2h" … → LUCKY PAW!
				combo = e.combo,
				lucky = e.lucky,
			})
		else
			local copy = {}
			for k, v in e do
				if type(v) ~= "function" then
					copy[k] = v
				end
			end
			table.insert(out, copy)
		end
	end
	return out
end

-- Müşteriler ------------------------------------------------------------------------------------------
-- Çizelge deterministik (CafeCustomers): tohum + oturum başlangıcı + koltuklar + geçmiş. Sunucu kurar
-- ve kafe modeline "Musteri" (JSON) olarak yazar; istemci aynı çizelgeyi CatScene ile canlandırır.
-- Servis ve bahşiş durumu "Servis" özniteliğiyle (ziyaret kimliği → servis zamanı, bahşişi alınanlar).

local function cafeBreeds(data: CafeSave.Data): { string }
	local seen: { [string]: boolean } = {}
	local list = {}
	for _, cat in CafeSave.cafeCats(data) do
		local entry = CatCatalog.get(cat.catId)
		local breed = entry and entry.visual and entry.visual.breed
		if breed and not seen[breed] then
			seen[breed] = true
			table.insert(list, breed)
		end
	end
	return list
end

local function buildCustomers(state: State, at: number)
	local data = state.data
	local out = Decor.toCafe(data.cafe.layout :: any, data.cafe.counterLevel)
	local tier = data.cafe.tier
	local star = CafeCustomers.star({
		satisfactionAvg = data.cafe.satisfactionAvg,
		decorScore = out.decorScore,
		collectionCount = #data.index,
	})
	local ids = {}
	for _, seat in out.seats do
		table.insert(ids, seat.id)
	end
	state.seatKey = table.concat(ids, ",")
	state.session.cafe = {
		seed = CatBehavior.seedFromUserId(state.player.UserId),
		sessionStart = at,
		seats = out.seats,
		history = {
			{ t = at, star = star, seatCount = math.min(#out.seats, CafeCustomers.tierSeats(tier)), tier = tier },
		},
		catBreeds = cafeBreeds(data),
	}
	state.session.served = {}
	state.session.tipped = {}
	table.clear(state.tipTimes)
end

-- Koltuklar gerçekten değiştiyse yeni çizelge (dekor alımı ya da aynı koltuklu değişiklik müşterileri silmez).
local function seatsChanged(state: State): boolean
	local out = Decor.toCafe(state.data.cafe.layout :: any, state.data.cafe.counterLevel)
	local ids = {}
	for _, seat in out.seats do
		table.insert(ids, seat.id)
	end
	return table.concat(ids, ",") ~= state.seatKey
end

local function publishCustomers(state: State)
	local index = CafeWorld.cafeOf(state.player)
	local cafe = index and CafeWorld.cafeModel(index)
	local plan = state.session.cafe
	if not cafe or not plan then
		return
	end
	cafe:SetAttribute("Musteri", HttpService:JSONEncode(plan))
end

local function publishService(state: State)
	local index = CafeWorld.cafeOf(state.player)
	local cafe = index and CafeWorld.cafeModel(index)
	if not cafe then
		return
	end
	-- biten ziyaretleri buda (ziyaret en fazla MAX_VISIT sn; servis/bahşiş kaydı sonrasında gereksiz)
	local limit = now() - CafeCustomers.MAX_VISIT * 2
	for id, t in state.session.served do
		if t < limit then
			state.session.served[id] = nil
		end
	end
	for id in state.session.tipped do
		local at = state.tipTimes[id]
		if not at then
			state.tipTimes[id] = now()
		elseif at < limit then
			state.session.tipped[id] = nil
			state.tipTimes[id] = nil
		end
	end
	local tipped = {}
	for id in state.session.tipped do
		table.insert(tipped, id)
	end
	cafe:SetAttribute("Servis", HttpService:JSONEncode({ served = state.session.served, tipped = tipped }))
end

local SERVICE_EVENTS = { customer_served = true, tip = true }
local scheduleDecor: (State) -> ()

-- Dekor değişikliği: en fazla 0.5 sn'de bir çizim; koltuklar değiştiyse yeni müşteri çizelgesi.
scheduleDecor = function(state: State)
	if state.decorPending then
		return
	end
	state.decorPending = true
	task.delay(0.5, function()
		state.decorPending = false
		if states[state.player] ~= state then
			return
		end
		local index = CafeWorld.cafeOf(state.player)
		local cafe = index and CafeWorld.cafeModel(index)
		if not index or not cafe then
			return
		end
		CafeCats.publish(cafe, state.player.UserId, state.data)
		local interior = cafe:FindFirstChild("Ic")
		if interior then
			CafeDecor.render(interior, CatTreeMap.interiorFrame(index), state.data.cafe.layout)
		end
		if seatsChanged(state) then
			buildCustomers(state, now())
			publishCustomers(state)
			publishService(state)
		end
	end)
end

local crown: (Player) -> () -- kalıcı süsler (aşağıda)

-- Kulübenin ve iç mekânın görünen teması: Café Themes pass'i varsa seçilen tema, yoksa basamağın kendi teması.
local function displayTier(state: State): number
	local theme = state.data.settings.cafeTheme or 0
	if theme > 0 and Store.effects(state.player).themes then
		return theme
	end
	return state.data.cafe.tier
end

local function republish(state: State, events: { any })
	local cats, decor = false, false
	for _, e in events do
		cats = cats or CAT_EVENTS[e.kind] == true
		decor = decor or DECOR_EVENTS[e.kind] == true
		if e.kind == "daily_claimed" and e.cosmetic then
			task.defer(crown, state.player)
		end
	end
	local service, tier = false, false
	for _, e in events do
		service = service or SERVICE_EVENTS[e.kind] == true
		tier = tier or e.kind == "tier_up"
	end
	local themeChanged = false
	for _, e in events do
		themeChanged = themeChanged or e.kind == "cafe_theme_changed"
		if e.kind == "device_changed" then
			state.player:SetAttribute("Cihaz", e.device) -- istemci grafik profili (Graphics)
		end
	end
	if tier then
		publishCustomers(state)
	end
	if tier or themeChanged then
		local index = CafeWorld.cafeOf(state.player)
		if index then
			CafeWorld.setTier(index, displayTier(state)) -- yeni kulübe (ya da seçilen tema)
		end
	end
	if service then
		publishService(state)
	end
	if decor then
		scheduleDecor(state) -- art arda yerleştirmeler tek çizimde toplanır
	end
	if not cats then
		return
	end
	local index = CafeWorld.cafeOf(state.player)
	local cafe = index and CafeWorld.cafeModel(index)
	if not index or not cafe then
		return
	end
	CafeCats.publish(cafe, state.player.UserId, state.data)
end

-- AUTO: Starter Paws, oyunda 30 dakika (S5.6 PlaytimeRewards, kalıcı) ya da Rebirth 2 kilidi.
local function autoAllowed(state: State): boolean
	return Store.effects(state.player).autoBox == true
		or table.find(state.data.claims, PlaytimeRewards.AUTO_CLAIM) ~= nil
		or Progression.unlocks(state.data.progression.rebirths).auto_box == true
end

-- HUD verisi: HudModel + kutu bekleme bilgisi + AUTO durumu.
local function pushHud(state: State, ctx: GameActions.Context?)
	local c = ctx or context(state)
	local player = state.player
	local owned = Store.owned(player)
	local hud = HudModel.build(state.data, {
		now = c.now,
		session = state.session,
		passes = c.passes,
		event = c.event,
		owned = owned,
		friends = state.friends,
	})
	local lure, spots = GameActions.lure(state.data, c)
	local opens = {}
	for _, t in state.session.opens do
		if t > c.now - lure then
			table.insert(opens, t)
		end
	end
	hud.lure = { time = lure, spots = spots, opens = opens }
	hud.serverNow = c.now
	hud.auto = state.auto
	hud.autoBox = state.autoBox
	hud.autoOwned = autoAllowed(state)
	hud.offline = state.session.offlinePending
	-- S5.5 kombo satırı yalnızca seri sürerken (lure + COMBO_GRACE); hedef çubukları ve yarın önizlemesi
	local combo = state.session.combo
	if not combo or c.now - combo.lastAt > lure + Hooks.COMBO_GRACE then
		hud.comboText = nil
	end
	hud.goals = HudModel.goals(state.data, c :: any)
	hud.dailyPreview = HudModel.dailyPreview(state.data, c.now)
	hud.playtime = HudModel.playtime(state.data, c :: any) -- S5.6 oynama süresi hediyeleri
	hud.serverBoxes = serverBoxesNow(c.now)
	hud.cats = #state.data.cats
	hud.boxesOpened = state.data.stats.boxesOpened
	hudRemote:FireClient(player, hud)
end

local function send(state: State, kind: string, ok: boolean, reason: string?, events: { any })
	resultRemote:FireClient(state.player, { action = kind, ok = ok, reason = reason, events = clientEvents(events) })
end

-- Tek giriş noktası: eylem uygular, sonuçları yayar. quiet: başarısızlığı istemciye bildirme (AUTO).
local function run(state: State, action: any, quiet: boolean?): (boolean, string?)
	if state.busy then
		return false, "busy"
	end
	state.busy = true
	local ctx = context(state)
	local okCall, ok, reason, events = pcall(GameActions.apply, state.data, action, ctx)
	state.busy = false
	if not okCall then
		warn(("[KK:Oyun] %s eylem hatası (%s): %s"):format(state.player.Name, tostring(action.kind), tostring(ok)))
		send(state, action.kind, false, "error", {})
		return false, "error"
	end
	if ok or not quiet then
		send(state, action.kind, ok, reason, events)
	end
	if ok then
		for _, e in events do
			if e.kind == "box_opened" then
				serverBoxesNow(ctx.now)
				serverBoxes += 1
			elseif e.kind == "announce" then
				announceRemote:FireAllClients({ name = state.player.DisplayName, what = e.what, id = e.id, tier = e.tier })
			elseif e.kind == "pet_equipped" or e.kind == "pet_found" then
				updatePet(state)
			end
		end
		republish(state, events)
		pushHud(state, ctx)
		for _, e in events do
			if e.kind == "box_opened" and e.result and e.result.tier == "Unique" then
				task.spawn(CafeData.save, state.player) -- oyunda tek kedi: küresel talepten hemen sonra kaydet
			end
		end
	end
	return ok, reason
end

-- Ürün teslimi (Store makbuzu): sunucu eylemi, istemci gönderemez. Yield etmez. Tekrar çağrılabilir: makbuz
-- kimliği oyuncunun kaydında (data.receipts) varsa yeniden verilmez; verilince aynı kayda yazılır, böylece
-- teslim ve iz aynı UpdateAsync ile saklanır (başka sunucudaki yeniden denemede çift teslim yok).
local function deliverProduct(player: Player, id: string, receipt: string): boolean
	local state = states[player]
	if not state or state.busy then
		return false
	end
	local receipts = state.data.receipts
	if table.find(receipts, receipt) then
		return true
	end
	local action = Validate.action({ kind = "useProduct", id = id }, true)
	if not action then
		return false
	end
	local ctx = context(state)
	local ok, _, events = GameActions.apply(state.data, action, ctx)
	if ok then
		table.insert(receipts, receipt)
		while #receipts > CafeSave.MAX_RECEIPTS do
			table.remove(receipts, 1)
		end
		send(state, "useProduct", true, nil, events)
		task.defer(pushHud, state)
	end
	return ok
end

local friendCache: { [string]: boolean } = {} -- "küçükId:büyükId" → arkadaş mı (web çağrısı bir kez)

local function friendsInServer(player: Player): number
	local count = 0
	for _, other in Players:GetPlayers() do
		if other ~= player then
			local a, b = math.min(player.UserId, other.UserId), math.max(player.UserId, other.UserId)
			local key = a .. ":" .. b
			local known = friendCache[key]
			if known == nil then
				local ok, isFriend = pcall(player.IsFriendsWith, player, other.UserId)
				if ok then
					known = isFriend == true
					friendCache[key] = known
				end
			end
			if known then
				count += 1
			end
		end
	end
	return count
end

local function refreshFriends()
	for player, state in states do
		task.spawn(function()
			state.friends = friendsInServer(player)
		end)
	end
end

-- Kayıt yüklenince: oturum kurulur, giriş eylemi (günlük görevler, çevrimdışı kazanç) uygulanır.
function GameService.onLoaded(player: Player, data: CafeSave.Data)
	local state: State = {
		player = player,
		data = data,
		session = GameActions.newSession(),
		rng = Random.new(),
		busy = false,
		auto = false,
		autoBox = "basic",
		lastTick = os.clock(),
		friends = 0,
		decorPending = false,
		seatKey = "",
		tipTimes = {},
	}
	states[player] = state
	state.session.joinedAt = now() -- S5.6 oynama süresi hediyeleri bu andan sayılır
	-- ilk giriş tanıtım cutscene'i (hiç kutu açmamış oyuncu; istemci Cutscene.intro)
	player:SetAttribute("Tanitim", data.onboarding.boxes == 0)
	-- cihaz profili: "" ise istemci oyun başında Telefon / Bilgisayar seçtirir (Graphics.client)
	player:SetAttribute("Cihaz", data.settings.device or "")
	local login = Validate.action({ kind = "login" }, true)
	run(state, login)
	if #data.cafe.layout == 0 and #data.cafe.stored == 0 then
		-- hiç parçası olmayan kafe (eski kayıt): başlangıç düzeni bedava. Oyuncu her şeyi depoya
		-- kaldırdıysa boş kalır (yerleştirme modu).
		data.cafe.layout = CafeSave.copy(Decor.DEFAULT_LAYOUT)
	end
	buildCustomers(state, now()) -- giriş eylemi ilk kafenin dekorunu kurmuş olabilir
	publishCustomers(state)
	local index = CafeWorld.cafeOf(player)
	if index then
		CafeWorld.setTier(index, displayTier(state)) -- kulübe sahibinin basamağında (Café Themes: seçilen tema)
	end
	publishService(state)
	pushHud(state)
	task.spawn(refreshFriends)
	task.defer(crown, player)
	updatePet(state)
end

-- S5.5 kafe ziyareti: başkasının kafesine girince, sahibi arkadaşsa hediye (günde 5; GameActions.visitCafe).
local function onVisit(visitor: Player, index: number)
	local state = states[visitor]
	local owner = CafeWorld.ownerOf(index)
	if not state or not owner or owner == visitor then
		return
	end
	local ok, friends = pcall(visitor.IsFriendsWith, visitor, owner.UserId)
	if not ok or not friends then
		return
	end
	local action = Validate.action({ kind = "visitCafe", userId = owner.UserId }, true)
	if not action or state.busy then
		return
	end
	local ctx = context(state)
	ctx.visitedUserId = owner.UserId
	local okApply, reason, events = GameActions.apply(state.data, action, ctx)
	if okApply then
		send(state, "visitCafe", true, nil, events)
		pushHud(state, ctx)
	elseif reason ~= "already_claimed" and reason ~= "max_visits" then
		warn("[KK:Oyun] ziyaret: " .. tostring(reason))
	end
end

function GameService.release(player: Player)
	states[player] = nil
end

function GameService.state(player: Player): State?
	return states[player]
end

-- Her oyuncunun adımı ayrı korumalı: birinin verisindeki hata herkesin gelirini, AUTO'sunu durdurmasın.
local function tickOne(state: State)
	local clock = os.clock()
	local dt = clock - state.lastTick
	state.lastTick = clock
	local ctx = context(state)
	local _, events = IncomeTick.step(state.data, dt, ctx)
	if #events > 0 then
		send(state, "income", true, nil, events)
	end
	pushHud(state, ctx)
end

local function tick()
	for _, state in states do
		if not state.busy then
			local ok, err = pcall(tickOne, state)
			if not ok then
				warn(("[KK:Oyun] gelir adımı hatası (%s): %s"):format(state.player.Name, tostring(err)))
			end
		end
	end
end

local function autoTick()
	for _, state in states do
		if state.auto and not state.busy then
			if not autoAllowed(state) then
				state.auto = false
			else
				local box = Boxes.box(state.autoBox)
				local price = Boxes.price(state.autoBox)
				if box and price and state.data.cash >= price then
					-- ayrı iş parçacığında: kutu açılışı (Unique küresel talebi) bekleyebilir, döngü beklemesin
					task.spawn(function()
						local okCall, ok, reason = pcall(run, state, { kind = "openBox", box = state.autoBox }, true)
						if not okCall then
							warn(("[KK:Oyun] AUTO hatası (%s): %s"):format(state.player.Name, tostring(ok)))
						elseif not ok and reason == "storage_full" then
							state.auto = false -- depo dolu: AUTO durur, oyuncu görsün
							send(state, "openBox", false, "storage_full", {})
							pushHud(state)
						end
					end)
				end
			end
		end
	end
end

-- Dünya etkileşimleri (müşteri, kedi) yalnızca oyuncu kendi kafesinin içindeyken: uzaktan betikle
-- çizelgeye göre servis/bahşiş toplanamaz.
local PRESENCE = { serveCustomer = true, claimTip = true, petCat = true, careCat = true }

local function inOwnCafe(player: Player): boolean
	local index = CafeWorld.cafeOf(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not index or not root or not root:IsA("BasePart") then
		return false
	end
	local p = CatTreeMap.interiorFrame(index):PointToObjectSpace(root.Position)
	return p.X > -8
		and p.X < Decor.BOUNDS.maxX + 8
		and p.Z > -8
		and p.Z < Decor.BOUNDS.maxZ + 8
		and p.Y > -10
		and p.Y < 40
end

-- VIP rozeti: VIP pass sahibinin başının üstünde (herkes görür). Karakter her doğuşta yeniden.
local function vipTag(player: Player)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not head or head:FindFirstChild("VipRozet") or not Store.owned(player).vip then
		return
	end
	local b = Instance.new("BillboardGui")
	b.Name = "VipRozet"
	b.Size = UDim2.fromOffset(90, 34)
	b.StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0)
	b.AlwaysOnTop = false
	b.MaxDistance = 80
	local l = Instance.new("TextLabel")
	l.BackgroundColor3 = Color3.fromRGB(255, 204, 90)
	l.Size = UDim2.fromScale(1, 1)
	l.Font = Enum.Font.FredokaOne
	l.Text = "VIP"
	l.TextScaled = true
	l.TextColor3 = Color3.fromRGB(255, 255, 255)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = l
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(150, 100, 40)
	stroke.Thickness = 2
	stroke.Parent = l
	l.Parent = b
	b.Parent = head
end

-- Kalıcı süsler (cosmetics): günlük ödülün 7. günü "daily_crown" → başta kedi kulaklı altın taç.
crown = function(player: Player)
	local state = states[player]
	local character = player.Character
	local head = character and character:FindFirstChild("Head") :: BasePart?
	if not state or not head or head:FindFirstChild("KediTaci") then
		return
	end
	if not table.find(state.data.cosmetics, "daily_crown") then
		return
	end
	local model = Instance.new("Model")
	model.Name = "KediTaci"
	local gold, pink = Color3.fromRGB(255, 206, 90), Color3.fromRGB(255, 170, 190)
	local top = head.CFrame * CFrame.new(0, head.Size.Y / 2 + 0.22, 0)
	local function piece(size: Vector3, cf: CFrame, color: Color3, shape: Enum.PartType?, material: Enum.Material?)
		local p = Instance.new("Part")
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.Reflectance = 0.15
		if shape then
			p.Shape = shape
		end
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.Anchored = false
		p.Parent = model
		local w = Instance.new("WeldConstraint")
		w.Part0 = head
		w.Part1 = p
		w.Parent = p
		return p
	end
	piece(Vector3.new(0.5, 1.25, 1.25), top * CFrame.Angles(0, 0, math.rad(90)), gold, Enum.PartType.Cylinder)
	for k = 0, 4 do
		local a = k / 5 * math.pi * 2
		local tip = top * CFrame.new(math.sin(a) * 0.55, 0.42, math.cos(a) * 0.55)
		piece(Vector3.new(0.26, 0.26, 0.26), tip, gold, Enum.PartType.Ball)
	end
	for _, x in { -0.42, 0.42 } do
		local ear = Instance.new("WedgePart")
		ear.Size = Vector3.new(0.12, 0.5, 0.42)
		ear.CFrame = top * CFrame.new(x, 0.45, 0) * CFrame.Angles(0, math.rad(90), 0)
		ear.Color = pink
		ear.CanCollide, ear.CanQuery, ear.CanTouch, ear.Massless = false, false, false, true
		ear.Parent = model
		local w = Instance.new("WeldConstraint")
		w.Part0 = head
		w.Part1 = ear
		w.Parent = ear
	end
	piece(Vector3.new(0.22, 0.22, 0.12), top * CFrame.new(0, 0.05, -0.64), pink, Enum.PartType.Ball, Enum.Material.Neon)
	model.Parent = character
end

-- Grup ödülü (yalnızca gruba katılınca; like/favori ödülü YOK): sunucu IsInGroup ile doğrular.
local function claimGroup(player: Player)
	local state = states[player]
	if not state then
		return
	end
	if Store.GROUP_ID <= 0 then
		resultRemote:FireClient(player, { action = "claimGroupGift", ok = false, reason = "soon", events = {} })
		return
	end
	local ok, inGroup = pcall(player.IsInGroup, player, Store.GROUP_ID)
	if not ok then
		return
	end
	local action = Validate.action({ kind = "claimGroupGift" }, true)
	if not action then
		return
	end
	if state.busy then
		return
	end
	local ctx = context(state)
	ctx.inGroup = inGroup == true
	local okApply, reason, events = GameActions.apply(state.data, action, ctx)
	send(state, "claimGroupGift", okApply, reason, events)
	if okApply then
		pushHud(state, ctx)
	end
end

-- Paneller -------------------------------------------------------------------------------------------
-- İstemci panel açınca veriyi ister ("PanelIste"); sunucu saf modüllerden hazırlayıp "PanelVeri" ile yollar.
-- Yalnızca okuma: eylemler yine "Eylem" üzerinden.

local panelRemote = Net.clientEvent("PanelVeri")

local function capacity(state: State): (number, number)
	local data = state.data
	local e = IncomeTick.effects(data)
	local ups = data.progression.upgrades
	local slots = Progression.catSlots(ups.cat_slots or 0, e)
	local extra = math.max(0, Store.effects(state.player).storage or 0)
	local cap = math.min(Progression.storageSlots(ups.storage or 0, e) + extra, CafeSave.STORAGE_HARD_CAP)
	return slots, cap
end

local PANELS: { [string]: (State, any) -> any } = {}

PANELS.cats = function(state, sort)
	local data = state.data
	local list = HudModel.storage(data, if type(sort) == "string" then sort else "value")
	for _, entry in list do
		local cat = nil
		for _, c in data.cats do
			if c.uid == entry.uid then
				cat = c
				break
			end
		end
		entry.sellPrice = if cat then math.max(1, math.floor(Roster.value(cat) * Roster.SELL_SECONDS)) else 0
		entry.showcase = table.find(data.social.showcase, entry.uid) ~= nil -- S5.5 vitrin
	end
	local slots, cap = capacity(state)
	return {
		list = list,
		slots = slots,
		capacity = cap,
		inCafe = #CafeSave.cafeCats(data),
		total = #data.cats,
		spa = #data.quarantine,
		autoSell = table.clone(data.settings.autoSell or {}),
		autoSellTiers = CafeSave.AUTO_SELL_TIERS,
	}
end

PANELS.index = function(state, page)
	return HudModel.index(state.data, if type(page) == "number" then page else 1)
end

PANELS.upgrades = function(state)
	local data = state.data
	local level = Progression.levelFor(data.progression.xp)
	local e = IncomeTick.effects(data)
	local list = {}
	for _, u in Progression.UPGRADES do
		local lv = data.progression.upgrades[u.id] or 0
		local minLevel = Progression.upgradeMinLevel(u.id)
		local info = {
			id = u.id,
			level = lv,
			max = u.max,
			cost = Progression.upgradeCost(u.id, lv),
			minLevel = minLevel,
			locked = level < minLevel,
		}
		if u.id == "lure_speed" then
			info.now = Boxes.lureTime(lv, e.lureNodes, e.zoomies)
			info.next = if lv < u.max then Boxes.lureTime(lv + 1, e.lureNodes, e.zoomies) else nil
		elseif u.id == "cat_slots" then
			info.now = Progression.catSlots(lv, e)
			info.next = if lv < u.max then Progression.catSlots(lv + 1, e) else nil
		elseif u.id == "storage" then
			info.now = Progression.storageSlots(lv, e)
			info.next = if lv < u.max then Progression.storageSlots(lv + 1, e) else nil
		elseif u.id == "box_spots" then
			info.now = Boxes.spots(Progression.boxSpotLevel(lv, e))
			info.next = if lv < u.max then Boxes.spots(Progression.boxSpotLevel(lv + 1, e)) else nil
		end
		table.insert(list, info)
	end
	return { cash = data.cash, level = level, list = list }
end

PANELS.skills = function(state) -- S5.2 Pati Ağacı (düğüm verisi istemcide: Shared.PawTree)
	local data = state.data
	local rate = IncomeTick.rate(data, context(state) :: any)
	return {
		level = Progression.levelFor(data.progression.xp),
		diamonds = data.diamonds,
		nodes = table.clone(data.progression.nodes),
		rate = rate,
		resetCost = Progression.respecCost(rate, data.progression.respecs or 0),
	}
end

PANELS.pets = function(state) -- S5.4 pet envanteri
	return { list = HudModel.pets(state.data), equipped = state.data.pets.equipped }
end

PANELS.accessories = function(state, uid) -- S5.3 aksesuar dükkânı ve giydirme (seçili kedi)
	local data = state.data
	local cats = {}
	for _, cat in data.cats do
		if cat.slot ~= nil then
			table.insert(cats, { uid = cat.uid, catId = cat.catId, mutation = cat.mutation })
		end
	end
	local owned = {}
	for id, n in data.accessories.owned do
		owned[id] = n
	end
	local worn = {}
	for catUid, slots in data.accessories.worn do
		worn[catUid] = table.clone(slots)
	end
	return {
		diamonds = data.diamonds,
		owned = owned,
		worn = worn,
		cats = cats,
		uid = if type(uid) == "string" then uid else nil,
	}
end

PANELS.shop = function(state)
	local owned = Store.owned(state.player)
	local list = {}
	for _, item in Passes.ITEMS do
		if (item.kind == "pass" or item.kind == "product") and not item.offsale then
			local ok, reason = Passes.canBuy(item.id, state.data, now(), owned)
			table.insert(list, {
				id = item.id,
				kind = item.kind,
				robux = item.robux,
				owned = owned[item.id] == true,
				canBuy = ok,
				reason = reason,
			})
		end
	end
	return {
		list = list,
		starterLeft = Passes.starterRemaining(state.data, now()),
		groupClaimed = table.find(state.data.claims, "group_gift") ~= nil,
		groupReady = Store.GROUP_ID > 0,
	}
end

PANELS.cafe = function(state)
	local data = state.data
	local p = data.progression
	local tier = data.cafe.tier
	local ok, reason = CafeTier.canUpgrade(data.cash, tier, p.rebirths, #data.index)
	local tiers = {}
	for i, t in CafeTier.TIERS do
		table.insert(
			tiers,
			{ tier = i, id = t.id, rarity = t.rarity, cost = t.cost, rebirths = t.rebirths, index = t.index }
		)
	end
	local unlocks = {}
	for _, u in Progression.REBIRTH_UNLOCKS do
		table.insert(unlocks, { id = u.id, rebirth = u.rebirth, done = p.rebirths >= u.rebirth })
	end
	return {
		cash = data.cash,
		tier = tier,
		tiers = tiers,
		canUpgrade = ok,
		reason = reason,
		indexCount = #data.index,
		rebirths = p.rebirths,
		rebirthCost = Progression.rebirthCost(p.rebirths),
		themesOwned = Store.effects(state.player).themes == true,
		theme = data.settings.cafeTheme or 0,
		canRebirth = Progression.canRebirth(data.cash, p.rebirths),
		bonusNow = Progression.rebirthBonuses(p.rebirths),
		bonusNext = Progression.rebirthBonuses(p.rebirths + 1),
		unlocks = unlocks,
	}
end

PANELS.decor = function(state)
	local data = state.data
	local cafe = data.cafe
	local score, bonus = Decor.bonus(cafe.layout :: any, cafe.counterLevel)
	local owned: { [string]: number } = {}
	for _, e in cafe.layout do
		owned[e.item] = (owned[e.item] or 0) + 1
	end
	for _, id in cafe.stored do
		owned[id] = (owned[id] or 0) + 1
	end
	local catalog = {}
	for _, item in Decor.ITEMS do
		if item.w > 0 then
			local locked = (item.tier ~= nil and cafe.tier < item.tier)
				or (item.rebirth ~= nil and data.progression.rebirths < item.rebirth)
			table.insert(catalog, {
				id = item.id,
				price = item.price,
				score = item.score,
				seats = item.seats,
				owned = owned[item.id] or 0,
				max = item.max,
				locked = locked,
				tier = item.tier,
				rebirth = item.rebirth,
			})
		end
	end
	local layout = {}
	for i, e in cafe.layout do
		table.insert(layout, { index = i, item = e.item, x = e.x, z = e.z, rot = e.rot })
	end
	return {
		cash = data.cash,
		score = score,
		bonus = bonus,
		stored = table.clone(cafe.stored),
		layout = layout,
		catalog = catalog,
	}
end

function GameService.start()
	CafeWorld.onRebuilt(function(index)
		local owner = CafeWorld.ownerOf(index)
		local state = owner and states[owner]
		local cafe = CafeWorld.cafeModel(index)
		local interior = cafe and cafe:FindFirstChild("Ic")
		if state and interior then
			CafeDecor.render(interior, CatTreeMap.interiorFrame(index), state.data.cafe.layout)
		end
	end)
	Store.setReceiptHandler(deliverProduct)
	Store.setSaveHook(CafeData.save)
	Store.onChanged(function(player)
		local state = states[player]
		if state then
			pushHud(state)
			local index = CafeWorld.cafeOf(player)
			if index then
				CafeWorld.setTier(index, displayTier(state)) -- Café Themes alınınca kayıtlı tema uygulanır
			end
		end
	end)

	-- Genel eylem kanalı: bütün istemci eylemleri (Validate şeması, SERVER_ONLY hariç)
	Net.handle("Eylem", {
		burst = 12,
		perSecond = 8,
		validate = function(raw: any)
			return type(raw) == "table"
		end,
	}, function(player: Player, raw: any)
		local state = states[player]
		if not state then
			return
		end
		local action, why = Validate.action(raw, false)
		if not action then
			resultRemote:FireClient(player, { action = "?", ok = false, reason = why, events = {} })
			return
		end
		if PRESENCE[action.kind] and not inOwnCafe(player) then
			resultRemote:FireClient(player, { action = action.kind, ok = false, reason = "not_here", events = {} })
			return
		end
		run(state, action)
	end)

	-- Panel verisi isteği (yalnızca okuma)
	Net.handle("PanelIste", {
		burst = 8,
		perSecond = 4,
		validate = function(kind: any, arg: any)
			return type(kind) == "string"
				and PANELS[kind] ~= nil
				and (arg == nil or type(arg) == "number" or Validate.isString(arg))
		end,
	}, function(player: Player, kind: string, arg: any)
		local state = states[player]
		if not state then
			return
		end
		local ok, payload = pcall(PANELS[kind], state, arg)
		if ok then
			panelRemote:FireClient(player, kind, payload)
		else
			warn("[KK:Oyun] panel hatası " .. kind .. ": " .. tostring(payload))
		end
	end)

	CafeWorld.onVisit(onVisit)

	-- Grup ödülü isteği
	Net.handle("GrupOdulu", { burst = 2, perSecond = 0.2, validate = Net.noArgs }, claimGroup)

	-- VIP rozeti ve evcil kedi (Starter Paws: Scarf Kitten): pass sahipliği değişince ve her doğuşta
	Store.onChanged(function(player)
		vipTag(player)
		local st = states[player]
		if st then
			updatePet(st)
		else
			player:SetAttribute("EvcilKedi", Store.effects(player).pet)
		end
	end)
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function()
			task.wait(1)
			vipTag(player)
			crown(player)
		end)
	end)
	for _, player in Players:GetPlayers() do
		player.CharacterAdded:Connect(function()
			task.wait(1)
			vipTag(player)
			crown(player)
		end)
	end

	-- AUTO aç/kapat ve AUTO kutusu seçimi
	Net.handle("Otomatik", {
		burst = 6,
		perSecond = 2,
		validate = function(on: any, box: any)
			return type(on) == "boolean" and (box == nil or (type(box) == "string" and Boxes.box(box) ~= nil))
		end,
	}, function(player: Player, on: boolean, box: string?)
		local state = states[player]
		if not state then
			return
		end
		local spec = box and Boxes.box(box)
		if spec and not spec.wish and not (spec.minRebirth and state.data.progression.rebirths < spec.minRebirth) then
			state.autoBox = box :: string
		end
		state.auto = on and autoAllowed(state)
		pushHud(state)
	end)

	-- Satın alma isteği (pass/ürün kimliği Passes'te olmalı)
	Net.handle("SatinAl", {
		burst = 4,
		perSecond = 1,
		validate = function(id: any)
			return Validate.isString(id)
		end,
	}, function(player: Player, id: string)
		local state = states[player]
		if not state then
			return
		end
		local ok, reason = Store.prompt(player, id, state.data, now())
		if not ok then
			resultRemote:FireClient(player, { action = "buy", ok = false, reason = reason, events = {} })
		end
	end)

	Players.PlayerAdded:Connect(refreshFriends)
	Players.PlayerRemoving:Connect(function(player)
		GameService.release(player)
		task.defer(refreshFriends)
	end)
	Store.start()

	task.spawn(function()
		local acc = 0
		while true do
			local dt = task.wait(GameService.AUTO_TICK)
			local okAuto, errAuto = pcall(autoTick)
			if not okAuto then
				warn("[KK:Oyun] AUTO döngüsü hatası: " .. tostring(errAuto))
			end
			acc += dt
			if acc >= GameService.TICK then
				acc = 0
				local okTick, errTick = pcall(tick)
				if not okTick then
					warn("[KK:Oyun] gelir döngüsü hatası: " .. tostring(errTick))
				end
			end
		end
	end)
end

return GameService
