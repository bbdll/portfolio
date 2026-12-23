--!strict
-- Oyun panelleri (istemci, yalnızca gösterir): Cats (kafe ve depo), Index, Upgrades, Skills, Shop, Café
-- (kafe basamağı ve rebirth). Sol menüden açılır; aynı anda tek panel (UiKit). Veri sunucudan
-- ("PanelIste" → "PanelVeri"); eylemler "Eylem" ile, başarılı eylemden sonra açık panel tazelenir.
-- Tasarım: kulaklı krem panel, eğik çıkartma kartlar, Blender ikonları; emoji yok.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Visual = ReplicatedStorage:WaitForChild("Visual")
local Economy = require(Shared:WaitForChild("Economy"))
local CatCatalog = require(Shared:WaitForChild("CatCatalog"))
local CatPuppet = require(Visual:WaitForChild("CatPuppet"))
local CatRig = require(Visual:WaitForChild("CatRig"))
local Strings = require(Shared:WaitForChild("Strings"))
local UiKit = require(Visual:WaitForChild("UiKit"))
local PetModels = require(Visual:WaitForChild("PetModels"))

local remotes = ReplicatedStorage:WaitForChild("Uzak")
local panelRequest = remotes:WaitForChild("PanelIste") :: RemoteEvent
local panelData = remotes:WaitForChild("PanelVeri") :: RemoteEvent
local actionRemote = remotes:WaitForChild("Eylem") :: RemoteEvent
local resultRemote = remotes:WaitForChild("Sonuc") :: RemoteEvent
local buyRemote = remotes:WaitForChild("SatinAl") :: RemoteEvent
local groupRemote = remotes:WaitForChild("GrupOdulu") :: RemoteEvent

local C = UiKit.C
local PANEL_SIZE = Vector2.new(880, 540)

local function money(n: number): string
	return Economy.format(math.max(0, n))
end

local function tilt(i: number, amount: number?): number
	local a = amount or 2
	return if i % 3 == 0 then a elseif i % 3 == 1 then -a else a * 0.4
end

-- Kenarlı kutular Blender yüzeyi (kart ya da plaka, renkle boyanır); kenarsızlar düz çerçeve (çubuk dolgusu).
local function frame(parent: Instance, color: Color3, size: UDim2, radius: number, strokeWidth: number?): GuiObject
	if strokeWidth then
		return UiKit.card(parent, color, size)
	end
	local f = Instance.new("Frame")
	f.BackgroundColor3 = color
	f.Size = size
	f.BorderSizePixel = 0
	UiKit.corner(f, radius)
	f.Parent = parent
	return f
end

local function label(
	parent: Instance,
	text: string,
	size: number,
	color: Color3?,
	align: Enum.TextXAlignment?
): TextLabel
	local t = UiKit.text(parent, text, size, color)
	t.TextXAlignment = align or Enum.TextXAlignment.Center
	return t
end

local function scroller(parent: Instance, size: UDim2, position: UDim2): ScrollingFrame
	local s = Instance.new("ScrollingFrame")
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.Size = size
	s.Position = position
	s.ScrollBarThickness = 8
	s.ScrollBarImageColor3 = C.pink
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.CanvasSize = UDim2.new()
	s.ScrollingDirection = Enum.ScrollingDirection.Y
	s.Parent = parent
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 6)
	pad.PaddingRight = UDim.new(0, 12)
	pad.Parent = s
	return s
end

local function clear(container: Instance)
	for _, c in container:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

-- Kedi önizlemesi: kedinin kendisi küçük 3B pencerede (Pet Simulator kartları gibi), sevimli bir duruşta
-- (oturma, baş eğme, dil çıkarma, somun; kimliğe göre sabit). Kurulamazsa kedi yüzü ikonu.
local THUMB_POSES = { "sit", "tilt", "blep", "loaf", "lookUp" }
local function catThumb(parent: Instance, catId: string, size: number, tint: Color3, mutation: string?): GuiObject
	local cat = CatCatalog.get(catId)
	if cat then
		local vp = Instance.new("ViewportFrame")
		vp.BackgroundTransparency = 1
		vp.Size = UDim2.fromOffset(size, size)
		vp.Ambient = Color3.fromRGB(215, 205, 220)
		vp.LightColor = Color3.fromRGB(255, 250, 245)
		vp.LightDirection = Vector3.new(-0.5, -1, 0.6)
		local cam = Instance.new("Camera")
		cam.FieldOfView = 30
		cam.Parent = vp
		vp.CurrentCamera = cam
		vp.Parent = parent
		local rig = CatPuppet.build(cat, 1, mutation, vp)
		if rig then
			local h = 0
			for i = 1, #catId do
				h = (h * 31 + string.byte(catId, i)) % 1000
			end
			CatRig.pose(rig, CFrame.new(), CatPuppet.idlePose(THUMB_POSES[h % #THUMB_POSES + 1], 0) :: any)
			CatPuppet.frame(rig.model, cam, 0.35, 0.72)
			return vp
		end
		vp:Destroy()
	end
	local ic = UiKit.icon(parent, "catface", size)
	ic.ImageColor3 = C.white:Lerp(tint, 0.35)
	return ic
end

-- Panel çerçevesi ---------------------------------------------------------------------------------

type Panel = { zone: Frame, content: Frame, kind: string, arg: any }
local panels: { [string]: Panel } = {}
local renderers: { [string]: (Panel, any) -> () } = {}

local function request(kind: string, arg: any?)
	panelRequest:FireServer(kind, arg)
end

local function makePanel(
	kind: string,
	title: string,
	icon: string,
	color: Color3,
	order: number,
	noMenu: boolean?
): Panel
	local zone, content = UiKit.panel("Panel_" .. kind, title, PANEL_SIZE, UDim2.fromScale(0.5, 0.54), icon, color)
	local p: Panel = { zone = zone, content = content, kind = kind, arg = nil }
	panels[kind] = p
	if not noMenu then
		local button = UiKit.menuButton(title, icon, color, order)
		button.Activated:Connect(function()
			if zone.Visible then
				UiKit.closePanel(zone)
			else
				UiKit.openPanel(zone)
				request(kind, p.arg)
			end
		end)
	end
	return p
end

-- Cats: kafe ve depo -----------------------------------------------------------------------------------

local SORTS = {
	{ id = "value", text = "Value" },
	{ id = "tier", text = "Rarity" },
	{ id = "newest", text = "New" },
	{ id = "name", text = "Name" },
}
local cats = makePanel("cats", "My Cats", "catface", C.peach, 30)
cats.arg = "value"
local catsHead = Instance.new("Frame")
catsHead.BackgroundTransparency = 1
catsHead.Size = UDim2.new(1, 0, 0, 36)
catsHead.Parent = cats.content
local catsCount = frame(catsHead, C.mint, UDim2.fromOffset(250, 32), 16, 3)
catsCount.Rotation = -1.5
local catsCountText = label(catsCount, "", 17)
-- Equip Best: en değerli kediler kafeye (sunucu Roster.fit)
local bestButton, bestHolder = UiKit.button(catsHead, "Equip Best", C.mint, UDim2.fromOffset(150, 34), 17)
bestHolder.Position = UDim2.fromOffset(264, 0)
bestHolder.Rotation = 1.5
bestButton.Activated:Connect(function()
	actionRemote:FireServer({ kind = "equipBest" })
end)
local sortRow = Instance.new("Frame")
sortRow.BackgroundTransparency = 1
sortRow.AnchorPoint = Vector2.new(1, 0)
sortRow.Position = UDim2.new(1, 0, 0, 0)
sortRow.Size = UDim2.fromOffset(380, 34)
sortRow.Parent = catsHead
local sortList = Instance.new("UIListLayout")
sortList.FillDirection = Enum.FillDirection.Horizontal
sortList.HorizontalAlignment = Enum.HorizontalAlignment.Right
sortList.Padding = UDim.new(0, 6)
sortList.Parent = sortRow
local sortButtons: { [string]: TextButton } = {}
for i, srt in SORTS do
	local b, h = UiKit.button(sortRow, srt.text, C.cream, UDim2.fromOffset(86, 32), 15)
	h.LayoutOrder = i
	h.Rotation = tilt(i, 2)
	sortButtons[srt.id] = b
	b.Activated:Connect(function()
		cats.arg = srt.id
		request("cats", srt.id)
	end)
end
local catsGrid = scroller(cats.content, UDim2.new(1, 0, 1, -104), UDim2.fromOffset(0, 40))
local catsLayout = Instance.new("UIGridLayout")
catsLayout.CellSize = UDim2.fromOffset(146, 178)
catsLayout.CellPadding = UDim2.fromOffset(11, 14)
catsLayout.SortOrder = Enum.SortOrder.LayoutOrder
catsLayout.Parent = catsGrid
-- alt eylem çubuğu: solda Select (çoklu seçim) ve Auto-Sell, sağda taşı / sat
local catBar = frame(cats.content, C.butter, UDim2.new(1, 0, 0, 56), 20, 3)
catBar.AnchorPoint = Vector2.new(0, 1)
catBar.Position = UDim2.new(0, 0, 1, 0)
catBar.Rotation = -0.6
local selectButton, selectHolder = UiKit.button(catBar, "Select", C.lavender, UDim2.fromOffset(104, 42), 17)
selectHolder.AnchorPoint = Vector2.new(0, 0.5)
selectHolder.Position = UDim2.new(0, 10, 0.5, 0)
local autoButton, autoHolder = UiKit.button(catBar, "Auto-Sell", C.baby, UDim2.fromOffset(116, 42), 17)
autoHolder.AnchorPoint = Vector2.new(0, 0.5)
autoHolder.Position = UDim2.new(0, 122, 0.5, 0)
local catBarText = label(catBar, "Tap a cat to move or sell it.", 16, C.plum, Enum.TextXAlignment.Left)
catBarText.Size = UDim2.new(1, -262, 1, -8)
catBarText.Position = UDim2.fromOffset(250, 4)
catBarText.TextWrapped = true
catBarText.TextScaled = true
do
	local fit = Instance.new("UITextSizeConstraint")
	fit.MaxTextSize = 17
	fit.MinTextSize = 11
	fit.Parent = catBarText
end
local moveButton, moveHolder = UiKit.button(catBar, "To Café", C.mint, UDim2.fromOffset(140, 42), 18)
moveHolder.AnchorPoint = Vector2.new(1, 0.5)
moveHolder.Position = UDim2.new(1, -170, 0.5, 0)
local sellButton, sellHolder = UiKit.button(catBar, "Sell", C.pink, UDim2.fromOffset(150, 42), 18)
sellHolder.AnchorPoint = Vector2.new(1, 0.5)
sellHolder.Position = UDim2.new(1, -10, 0.5, 0)
local dressButton, dressHolder = UiKit.button(catBar, "Dress Up", C.lavender, UDim2.fromOffset(124, 42), 17)
dressHolder.AnchorPoint = Vector2.new(1, 0.5)
dressHolder.Position = UDim2.new(1, -320, 0.5, 0)
dressHolder.Visible = false
-- S5.5 vitrin: en fazla 3 kafe kedisi ziyaretçilere yıldızla öne çıkar
local showButton, showHolder = UiKit.button(catBar, "", C.cream, UDim2.fromOffset(46, 42), 17)
showHolder.AnchorPoint = Vector2.new(1, 0.5)
showHolder.Position = UDim2.new(1, -452, 0.5, 0)
showHolder.Visible = false
local showStar = UiKit.icon(showButton, "star", 34)
showStar.AnchorPoint = Vector2.new(0.5, 0.5)
showStar.Position = UDim2.fromScale(0.5, 0.5)
moveHolder.Visible = false
sellHolder.Visible = false
local selectedCat: { [string]: any }? = nil
local sellArmed = false
local multi = false -- çoklu seçim modu
local picked: { [string]: { [string]: any } } = {} -- uid → kayıt
local lastList: { { [string]: any } } = {}
local HIGH_TIER = { Mythic = true, Secret = true, Divine = true, Celestial = true, Unique = true }
local storageFullHint = false -- kutu depo dolu diye açılamadı: seçim modunda yol gösterir

local function pickedCount(): (number, number)
	local n, total = 0, 0
	for _, e in picked do
		n += 1
		total += e.sellPrice or 0
	end
	return n, total
end

-- alt çubuk metni: soldaki düğmelerden (250) sağdaki görünür düğmelere kadar uzanır
local function fitBarText()
	local right = 12
	for _, h in { sellHolder, moveHolder, dressHolder, showHolder } do
		if h.Visible then
			right = math.max(right, -h.Position.X.Offset + h.Size.X.Offset + 12)
		end
	end
	catBarText.Size = UDim2.new(1, -(250 + right), 1, -8)
end

local function refreshBar()
	sellArmed = false
	task.defer(fitBarText)
	if multi then
		local n, total = pickedCount()
		moveHolder.Visible = false
		dressHolder.Visible = false
		showHolder.Visible = false
		sellHolder.Visible = n > 0
		catBarText.Text = if n > 0
			then ("%d selected  •  +%s"):format(n, money(total))
			elseif storageFullHint then "Storage is full! Tap cats to sell, or tap here to pick all stored cats."
			else "Tap cats to select them. Tap Storage to pick all stored cats."
		sellButton.Text = ("Sell %d"):format(n)
		return
	end
	local entry = selectedCat
	if not entry then
		catBarText.Text = "Tap a cat to move or sell it."
		dressHolder.Visible = false
		showHolder.Visible = false
		moveHolder.Visible = false
		sellHolder.Visible = false
		return
	end
	catBarText.Text = ("%s  •  %s"):format(entry.name, entry.valueText)
	dressHolder.Visible = entry.inCafe == true -- aksesuarlar kafedeki kedilere (S5.3)
	showHolder.Visible = entry.inCafe == true
	showStar.ImageTransparency = if entry.showcase then 0 else 0.6
	showButton.BackgroundColor3 = if entry.showcase then C.butter else C.cream
	moveHolder.Visible = true
	sellHolder.Visible = true
	moveButton.Text = if entry.inCafe then "To Storage" else "To Café"
	sellButton.Text = "Sell " .. money(entry.sellPrice or 0)
end

local function selectCat(entry: { [string]: any }?)
	selectedCat = entry
	refreshBar()
end

local function paintCards()
	for _, card in catsGrid:GetChildren() do
		if card:IsA("ImageLabel") then
			local uid = card:GetAttribute("Uid")
			local on = if multi then picked[uid] ~= nil else (selectedCat ~= nil and selectedCat.uid == uid)
			card.ImageColor3 = if on then (if multi then C.pink else C.butter) else C.white
			local check = card:FindFirstChild("Secili")
			if check then
				(check :: GuiObject).Visible = multi and on
			end
		end
	end
end

selectButton.Activated:Connect(function()
	multi = not multi
	storageFullHint = false
	picked = {}
	selectedCat = nil
	selectButton.Text = if multi then "Done" else "Select"
	selectButton.BackgroundColor3 = if multi then C.butter else C.lavender
	moveButton.Text = "To Café"
	paintCards()
	refreshBar()
end)
-- çoklu seçimde "Storage" kısayolu: depodaki (kafede olmayan) tüm kediler, Mythic ve üstü hariç
catBarText.Active = true
local storagePick = Instance.new("TextButton")
storagePick.BackgroundTransparency = 1
storagePick.Text = ""
storagePick.Size = UDim2.fromScale(1, 1)
storagePick.Parent = catBarText
storagePick.Activated:Connect(function()
	if not multi or next(picked) ~= nil then
		return
	end
	for _, e in lastList do
		if not e.inCafe and not HIGH_TIER[e.tier] then
			picked[e.uid] = e
		end
	end
	paintCards()
	refreshBar()
end)

-- depo dolu (kutu açılamadı): My Cats çoklu seçimle açılır, oyuncu hemen satacak kedileri seçer
UiKit.signal("DepoDolu").Event:Connect(function()
	if not cats.zone.Visible then
		UiKit.openPanel(cats.zone)
		request("cats", cats.arg)
	end
	if not multi then
		multi = true
		picked = {}
		selectedCat = nil
		selectButton.Text = "Done"
		selectButton.BackgroundColor3 = C.butter
		paintCards()
		refreshBar()
	end
	storageFullHint = true
	refreshBar()
end)

showButton.Activated:Connect(function()
	local e = selectedCat
	if not e or multi then
		return
	end
	local uids = {}
	for _, x in lastList do
		if x.showcase and x.uid ~= e.uid then
			table.insert(uids, x.uid)
		end
	end
	if not e.showcase then
		if #uids >= 3 then
			catBarText.Text = "Showcase is full (3 cats). Remove a star first."
			return
		end
		table.insert(uids, e.uid)
	end
	e.showcase = not e.showcase
	actionRemote:FireServer({ kind = "setShowcase", uids = uids })
	refreshBar()
end)

local openDress: (string) -> () = function() end
dressButton.Activated:Connect(function()
	local e = selectedCat
	if e and not multi then
		openDress(e.uid)
	end
end)

moveButton.Activated:Connect(function()
	local e = selectedCat
	if e and not multi then
		actionRemote:FireServer({ kind = "moveCat", uid = e.uid, to = if e.inCafe then "storage" else "cafe" })
	end
end)
sellButton.Activated:Connect(function()
	if multi then
		local uids = {}
		for uid in picked do
			table.insert(uids, uid)
			if #uids >= 100 then
				break
			end
		end
		if #uids == 0 then
			return
		end
		if not sellArmed then
			sellArmed = true
			sellButton.Text = "Sure? Tap again"
			return
		end
		actionRemote:FireServer({ kind = "sellCats", uids = uids })
		picked = {}
		refreshBar()
		return
	end
	local e = selectedCat
	if not e then
		return
	end
	if not sellArmed then
		sellArmed = true
		sellButton.Text = "Sure? Tap again"
		return
	end
	actionRemote:FireServer({ kind = "sellCat", uid = e.uid })
	selectCat(nil)
end)

-- Otomatik satış penceresi (panelin içinde küçük kart): nadirlik çipleri aç/kapa
local autoSell: { string } = {}
local autoTiers: { string } = { "Common", "Uncommon", "Rare", "Epic", "Legendary" }
local autoCard = UiKit.card(cats.content, C.cream, UDim2.fromOffset(470, 250))
autoCard.AnchorPoint = Vector2.new(0.5, 0.5)
autoCard.Position = UDim2.fromScale(0.5, 0.46)
autoCard.Rotation = 0.8
autoCard.ZIndex = 20
autoCard.Visible = false
local autoTitle = label(autoCard, "Auto-Sell", 26)
autoTitle.Size = UDim2.new(1, 0, 0, 40)
autoTitle.Position = UDim2.fromOffset(0, 10)
autoTitle.ZIndex = 21
local autoHelp = label(
	autoCard,
	"Cats in these rarities are sold automatically, storage included. New cats, mutated and fused cats are always kept.",
	15,
	C.plumSoft
)
autoHelp.TextWrapped = true
autoHelp.Size = UDim2.new(1, -40, 0, 44)
autoHelp.Position = UDim2.fromOffset(20, 50)
autoHelp.ZIndex = 21
local chipRow = Instance.new("Frame")
chipRow.BackgroundTransparency = 1
chipRow.Size = UDim2.new(1, -30, 0, 60)
chipRow.Position = UDim2.fromOffset(15, 108)
chipRow.ZIndex = 21
chipRow.Parent = autoCard
local chipList = Instance.new("UIListLayout")
chipList.FillDirection = Enum.FillDirection.Horizontal
chipList.HorizontalAlignment = Enum.HorizontalAlignment.Center
chipList.Padding = UDim.new(0, 6)
chipList.Parent = chipRow
local chips: { [string]: TextButton } = {}
local function paintChips()
	for tier, b in chips do
		local on = table.find(autoSell, tier) ~= nil
		b.BackgroundColor3 = if on then (UiKit.TIER[tier] or C.grey) else C.white
		b.Text = (if on then "ON\n" else "") .. Strings.tier(tier)
	end
end
for i, tier in autoTiers do
	local b, h = UiKit.button(chipRow, Strings.tier(tier), C.white, UDim2.fromOffset(84, 56), 14)
	h.LayoutOrder = i
	h.Rotation = tilt(i, 2)
	b.ZIndex = 22
	chips[tier] = b
	b.Activated:Connect(function()
		local at = table.find(autoSell, tier)
		if at then
			table.remove(autoSell, at)
		else
			table.insert(autoSell, tier)
		end
		paintChips()
		actionRemote:FireServer({ kind = "setAutoSell", tiers = table.clone(autoSell) })
	end)
end
local autoClose, autoCloseHolder = UiKit.button(autoCard, "OK", C.mint, UDim2.fromOffset(110, 42), 20)
autoCloseHolder.AnchorPoint = Vector2.new(0.5, 1)
autoCloseHolder.Position = UDim2.new(0.5, 0, 1, -14)
autoClose.ZIndex = 22
autoClose.Activated:Connect(function()
	autoCard.Visible = false
end)
autoButton.Activated:Connect(function()
	autoCard.Visible = not autoCard.Visible
	if autoCard.Visible then
		paintChips()
		UiKit.pop(autoCard, 0.85)
	end
end)

renderers.cats = function(p, data)
	catsCountText.Text = ("Café %d/%d   •   Storage %d/%d"):format(
		data.inCafe,
		data.slots,
		data.total - data.inCafe,
		data.capacity
	)
	if type(data.autoSell) == "table" then
		autoSell = data.autoSell
		if type(data.autoSellTiers) == "table" then
			autoTiers = data.autoSellTiers
		end
		paintChips()
		autoButton.Text = if #autoSell > 0 then ("Auto-Sell %d"):format(#autoSell) else "Auto-Sell"
	end
	for id, b in sortButtons do
		b.BackgroundColor3 = if id == p.arg then C.butter else C.cream
	end
	clear(catsGrid)
	lastList = data.list
	local keep = nil
	local stillPicked: { [string]: { [string]: any } } = {}
	for i, entry in data.list do
		local card = UiKit.card(catsGrid, C.white, UDim2.new())
		card.LayoutOrder = i
		card:SetAttribute("Uid", entry.uid)
		local hit = Instance.new("TextButton")
		hit.BackgroundTransparency = 1
		hit.Text = ""
		hit.Size = UDim2.fromScale(1, 1)
		hit.ZIndex = 5
		hit.Parent = card
		local tierColor = UiKit.TIER[entry.tier] or C.grey
		local band = frame(card, tierColor, UDim2.new(1, -12, 0, 26), 13)
		band.Position = UDim2.fromOffset(6, 6)
		local tierText = label(band, Strings.tier(entry.tier), 16, C.white)
		local ts = Instance.new("UIStroke")
		ts.Color = C.plum
		ts.Thickness = 2
		ts.Parent = tierText
		local face = catThumb(card, entry.catId, 84, tierColor, entry.mutation)
		face.AnchorPoint = Vector2.new(0.5, 0)
		face.Position = UDim2.new(0.5, 0, 0, 28)
		local name = label(card, entry.name, 15)
		name.Size = UDim2.new(1, -12, 0, 32)
		name.Position = UDim2.fromOffset(6, 110)
		-- gelir: kartın alt gölgesinin üstünde, mint hap içinde
		local valuePill = frame(card, C.mint, UDim2.new(1, -30, 0, 22), 11)
		valuePill.AnchorPoint = Vector2.new(0.5, 0)
		valuePill.Position = UDim2.new(0.5, 0, 0, 142)
		valuePill.BackgroundTransparency = 0.35
		local value = label(valuePill, entry.valueText, 14, C.plum)
		value.Size = UDim2.fromScale(1, 1)
		if entry.inCafe then
			local tag = frame(card, C.mint, UDim2.fromOffset(58, 22), 11, 2)
			tag.AnchorPoint = Vector2.new(1, 0)
			tag.Position = UDim2.new(1, 4, 0, 32)
			tag.Rotation = 10
			label(tag, "Café", 12)
			if entry.showcase then
				local star = UiKit.icon(card, "star", 30)
				star.AnchorPoint = Vector2.new(0.5, 0.5)
				star.Position = UDim2.new(1, -8, 0, 64)
				star.Rotation = 14
				star.ZIndex = 5
			end
		end
		if (entry.fuseLevel or 1) > 1 then
			local fuse = frame(card, C.hotPink, UDim2.fromOffset(40, 20), 10, 2)
			fuse.Position = UDim2.new(0, -4, 0, 30)
			fuse.Rotation = -10
			label(fuse, "x" .. tostring(entry.fuseLevel), 12, C.white)
		end
		-- çoklu seçim işareti (pati)
		local check = UiKit.icon(card, "paw", 40)
		check.Name = "Secili"
		check.AnchorPoint = Vector2.new(0.5, 0.5)
		check.Position = UDim2.new(1, -16, 0, 96)
		check.Rotation = 12
		check.ZIndex = 6
		check.Visible = false
		if selectedCat and selectedCat.uid == entry.uid then
			keep = entry
		end
		if picked[entry.uid] then
			stillPicked[entry.uid] = entry
		end
		hit.Activated:Connect(function()
			if multi then
				picked[entry.uid] = if picked[entry.uid] then nil else entry
				refreshBar()
			else
				selectCat(entry)
			end
			paintCards()
			UiKit.pop(card, 0.92)
		end)
	end
	picked = stillPicked
	if multi then
		refreshBar()
	else
		selectCat(keep)
	end
	paintCards()
end

-- Petler (S5.4): koleksiyon, takma; şans metni üzerine gelince (dokunmatikte dokununca) ------------------------
local Pets = require(Shared:WaitForChild("Pets"))
local Accessories = require(Shared:WaitForChild("Accessories"))

local function hexColor(s: string?): Color3
	local ok, c = pcall(Color3.fromHex, s or "#FFFFFF")
	return if ok then c else C.white
end

-- Pet küçük resmi: Blender modeli ViewportFrame'de, önden üç çeyrek açı; bulunmamış pet koyu siluet.
local function petThumb(parent: Instance, id: string, size: number, owned: boolean): GuiObject
	local vp = Instance.new("ViewportFrame")
	vp.BackgroundTransparency = 1
	vp.Size = UDim2.fromOffset(size, size)
	vp.Ambient = Color3.fromRGB(215, 205, 220)
	vp.LightColor = Color3.fromRGB(255, 250, 245)
	vp.LightDirection = Vector3.new(-0.5, -1, -0.6)
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.Parent = vp
	vp.CurrentCamera = cam
	vp.Parent = parent
	local m = PetModels.mesh(id, vp)
	if m and not owned then
		-- siluet: tek renk, düz ışık (şekil belli, renk ve yüz gizli)
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.Color = Color3.fromRGB(78, 64, 98)
				d.Material = Enum.Material.SmoothPlastic
				d.Transparency = if d.Transparency > 0.9 then d.Transparency else 0
				d.Reflectance = 0
			end
		end
		vp.Ambient = Color3.fromRGB(150, 140, 165)
		vp.LightColor = Color3.fromRGB(120, 110, 135)
	end
	if m then
		local cf, box = m:GetBoundingBox()
		local pivot = m:GetPivot()
		local dir = (pivot.LookVector + pivot.RightVector * 0.5 + Vector3.new(0, 0.35, 0)).Unit
		local radius = box.Magnitude / 2
		cam.CFrame = CFrame.lookAt(cf.Position + dir * radius / math.tan(math.rad(15)) * 0.95, cf.Position)
		return vp
	end
	local rig = PetModels.puppet(id, 1, vp)
	if rig then
		CatRig.pose(rig, CFrame.new(), CatPuppet.idlePose("sit", 0) :: any)
		CatPuppet.frame(rig.model, cam, 0.35, 0.72)
		return vp
	end
	vp:Destroy()
	local ic = UiKit.icon(parent, "petpaw", size)
	ic.ImageColor3 = if owned then C.white else Color3.fromRGB(120, 110, 130)
	return ic
end

local pets = makePanel("pets", "Pets", "petpaw", C.pink, 35)
local petsHead = frame(pets.content, C.pink, UDim2.fromOffset(420, 34), 17, 3)
petsHead.Rotation = -1.5
local petsHeadText = label(petsHead, "Pets come from boxes. Equip one to follow you!", 16, C.white)
UiKit.whiteText(petsHeadText, 2)
local petsGrid = scroller(pets.content, UDim2.new(1, 0, 1, -44), UDim2.fromOffset(0, 44))
local petsLayout = Instance.new("UIGridLayout")
petsLayout.CellSize = UDim2.fromOffset(150, 196)
petsLayout.CellPadding = UDim2.fromOffset(12, 14)
petsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
petsLayout.SortOrder = Enum.SortOrder.LayoutOrder
petsLayout.Parent = petsGrid
local petTip = UiKit.card(pets.content, C.cream, UDim2.fromOffset(250, 70))
petTip.ZIndex = 20
petTip.Visible = false
local petTipText = label(petTip, "", 14, C.plum)
petTipText.Size = UDim2.new(1, -16, 1, -10)
petTipText.Position = UDim2.fromOffset(8, 4)
petTipText.TextWrapped = true
petTipText.ZIndex = 21

renderers.pets = function(_p, data)
	clear(petsGrid)
	for i, pet in data.list or {} do
		local def = Pets.get(pet.id)
		local color = hexColor(def and def.color)
		local card = UiKit.card(petsGrid, if pet.owned then C.white else C.grey, UDim2.new())
		card.LayoutOrder = i
		local band = frame(card, UiKit.TIER[pet.rarity] or C.grey, UDim2.new(1, -12, 0, 26), 13)
		band.Position = UDim2.fromOffset(6, 6)
		local bt = label(band, Strings.tier(pet.rarity), 15, C.white)
		UiKit.whiteText(bt, 2)
		local ic = petThumb(card, pet.id, 88, pet.owned == true)
		ic.AnchorPoint = Vector2.new(0.5, 0)
		ic.Position = UDim2.new(0.5, 0, 0, 30)
		if pet.owned then
			-- pet renginde yumuşak hale
			local glow = Instance.new("ImageLabel")
			glow.BackgroundTransparency = 1
			glow.Image = "rbxassetid://80476192455775" -- Aura.TEX.glow (tools/blender/vfx.py)
			glow.ImageColor3 = color
			glow.ImageTransparency = 0.45
			glow.Size = UDim2.fromOffset(120, 120)
			glow.AnchorPoint = Vector2.new(0.5, 0.5)
			glow.Position = UDim2.new(0.5, 0, 0, 74)
			glow.ZIndex = ic.ZIndex
			glow.Parent = card
			ic.ZIndex = glow.ZIndex + 1
		end
		local name = label(card, if pet.owned then pet.name else "???", 15)
		name.Size = UDim2.new(1, -8, 0, 20)
		name.Position = UDim2.fromOffset(4, 116)
		local stats = label(
			card,
			("+%d%% income  +%.2f luck"):format(math.floor(pet.income * 100 + 0.5), pet.luck),
			13,
			C.plumSoft
		)
		stats.Size = UDim2.new(1, -8, 0, 18)
		stats.Position = UDim2.fromOffset(4, 136)
		if pet.owned then
			if pet.equipped then
				local tag = frame(card, C.mint, UDim2.new(1, -24, 0, 30), 15, 2)
				tag.AnchorPoint = Vector2.new(0.5, 1)
				tag.Position = UDim2.new(0.5, 0, 1, -6)
				label(tag, "Equipped", 15)
			else
				local eb, eh = UiKit.button(card, "Equip", C.mint, UDim2.new(1, -24, 0, 34), 16)
				eh.AnchorPoint = Vector2.new(0.5, 1)
				eh.Position = UDim2.new(0.5, 0, 1, -4)
				eb.Activated:Connect(function()
					actionRemote:FireServer({ kind = "equipPet", id = pet.id })
				end)
			end
		else
			local odds = label(card, (pet.oddsText or ""):gsub("\n.*", ""), 13, C.plum)
			odds.Size = UDim2.new(1, -8, 0, 30)
			odds.Position = UDim2.fromOffset(4, 158)
			odds.TextWrapped = true
		end
		-- ayrıntılı şans metni: üzerine gelince
		local hit = Instance.new("TextButton")
		hit.BackgroundTransparency = 1
		hit.Text = ""
		hit.Size = UDim2.new(1, 0, 0, 150)
		hit.ZIndex = 3
		hit.Parent = card
		local function showTip()
			petTipText.Text = pet.oddsText or ""
			local cardPos = card.AbsolutePosition - pets.content.AbsolutePosition
			petTip.Position = UDim2.fromOffset(math.clamp(cardPos.X - 50, 0, 600), math.max(0, cardPos.Y - 74))
			petTip.Visible = true
		end
		hit.MouseEnter:Connect(showTip)
		hit.MouseLeave:Connect(function()
			petTip.Visible = false
		end)
		hit.Activated:Connect(showTip)
	end
end

-- Kedi giydirme (S5.3): elmasla aksesuar al, kafedeki kediye tak ---------------------------------------------
local SLOT_NAMES = { head = "Head", face = "Face", neck = "Neck", back = "Back" }
local dress = makePanel("accessories", "Dress Up", "bow", C.lavender, 95, true)
local dressState = { uid = nil :: string?, slot = "head", data = nil :: any }
local dressLeft = UiKit.card(dress.content, C.cream, UDim2.new(0, 260, 1, 0))
local preview = Instance.new("ViewportFrame")
preview.BackgroundTransparency = 1
preview.Size = UDim2.new(1, -20, 0, 250)
preview.Position = UDim2.fromOffset(10, 8)
preview.Ambient = Color3.fromRGB(215, 205, 220)
preview.LightDirection = Vector3.new(-0.5, -1, 0.6)
preview.Parent = dressLeft
local previewCam = Instance.new("Camera")
previewCam.FieldOfView = 30
previewCam.Parent = preview
preview.CurrentCamera = previewCam
local gemRow = frame(dressLeft, C.lavender, UDim2.new(1, -24, 0, 34), 17, 2)
gemRow.Position = UDim2.fromOffset(12, 262)
local gemIcon = UiKit.icon(gemRow, "diamond", 40)
gemIcon.AnchorPoint = Vector2.new(0.5, 0.5)
gemIcon.Position = UDim2.new(0, 8, 0.5, 0)
local gemText = label(gemRow, "", 17)
local catRow = scroller(dressLeft, UDim2.new(1, -16, 1, -310), UDim2.fromOffset(8, 304))
local catRowLayout = Instance.new("UIGridLayout")
catRowLayout.CellSize = UDim2.fromOffset(72, 72)
catRowLayout.CellPadding = UDim2.fromOffset(6, 6)
catRowLayout.Parent = catRow
local slotRow = Instance.new("Frame")
slotRow.BackgroundTransparency = 1
slotRow.Position = UDim2.fromOffset(276, 0)
slotRow.Size = UDim2.new(1, -276, 0, 40)
slotRow.Parent = dress.content
local slotList = Instance.new("UIListLayout")
slotList.FillDirection = Enum.FillDirection.Horizontal
slotList.Padding = UDim.new(0, 8)
slotList.Parent = slotRow
local slotButtons: { [string]: TextButton } = {}
local itemGrid = scroller(dress.content, UDim2.new(1, -276, 1, -48), UDim2.fromOffset(276, 48))
local itemLayout = Instance.new("UIGridLayout")
itemLayout.CellSize = UDim2.fromOffset(132, 168)
itemLayout.CellPadding = UDim2.fromOffset(10, 12)
itemLayout.SortOrder = Enum.SortOrder.LayoutOrder
itemLayout.Parent = itemGrid
local renderDress: () -> () = function() end
for i, slot in Accessories.SLOTS do
	local b, h = UiKit.button(slotRow, SLOT_NAMES[slot] or slot, C.white, UDim2.fromOffset(110, 38), 16)
	h.LayoutOrder = i
	slotButtons[slot] = b
	b.Activated:Connect(function()
		dressState.slot = slot
		renderDress()
	end)
end
local previewRig: any = nil
local function rebuildPreview()
	if previewRig then
		previewRig.model:Destroy()
		previewRig = nil
	end
	local data = dressState.data
	if not data or not dressState.uid then
		return
	end
	local catId
	for _, c in data.cats do
		if c.uid == dressState.uid then
			catId = c.catId
		end
	end
	local cat = catId and CatCatalog.get(catId)
	if not cat then
		return
	end
	local rig = CatPuppet.build(cat, 1, nil, preview)
	if not rig then
		return
	end
	local AccessoryModels = require(Visual:WaitForChild("AccessoryModels"))
	for _, id in (data.worn[dressState.uid] or {}) do
		AccessoryModels.attach(rig, id)
	end
	CatRig.pose(rig, CFrame.Angles(0, math.rad(-20), 0), CatPuppet.idlePose("sit", 0) :: any)
	CatPuppet.frame(rig.model, previewCam, 0.3, 0.8)
	previewRig = rig
end

renderDress = function()
	local data = dressState.data
	if not data then
		return
	end
	gemText.Text = ("%d diamonds"):format(data.diamonds or 0)
	for slot, b in slotButtons do
		b.BackgroundColor3 = if slot == dressState.slot then C.butter else C.white
	end
	clear(catRow)
	for i, c in data.cats do
		local cell = UiKit.card(catRow, if c.uid == dressState.uid then C.butter else C.white, UDim2.new())
		cell.LayoutOrder = i
		local th = catThumb(cell, c.catId, 64, C.grey, c.mutation)
		th.AnchorPoint = Vector2.new(0.5, 0.5)
		th.Position = UDim2.fromScale(0.5, 0.5)
		local hit = Instance.new("TextButton")
		hit.BackgroundTransparency = 1
		hit.Text = ""
		hit.Size = UDim2.fromScale(1, 1)
		hit.ZIndex = 5
		hit.Parent = cell
		hit.Activated:Connect(function()
			dressState.uid = c.uid
			renderDress()
			rebuildPreview()
		end)
	end
	clear(itemGrid)
	local worn = dressState.uid and data.worn[dressState.uid] or {}
	local order = 0
	for _, item in Accessories.ITEMS do
		if item.slot == dressState.slot then
			order += 1
			local owned = data.owned[item.id] or 0
			local wearing = worn[item.slot] == item.id
			local card = UiKit.card(itemGrid, if wearing then C.mint else C.white, UDim2.new())
			card.LayoutOrder = order
			local band = frame(card, UiKit.TIER[item.rarity] or C.grey, UDim2.new(1, -12, 0, 22), 11)
			band.Position = UDim2.fromOffset(6, 6)
			local bt = label(band, Strings.tier(item.rarity), 13, C.white)
			UiKit.whiteText(bt, 1.6)
			local ic = UiKit.icon(card, "bow", 62)
			ic.AnchorPoint = Vector2.new(0.5, 0)
			ic.Position = UDim2.new(0.5, 0, 0, 28)
			ic.ImageColor3 = C.white:Lerp(hexColor(item.color), 0.6)
			local okName, nm = pcall(Strings.get, "acc_" .. item.id)
			local name = label(card, if okName and nm ~= "acc_" .. item.id then nm else item.id, 14)
			name.Size = UDim2.new(1, -8, 0, 18)
			name.Position = UDim2.fromOffset(4, 90)
			local extra = ("+%d%% income"):format(math.floor(Accessories.bonus(item.id) * 100 + 0.5))
			if item.luck then
				extra ..= (" +%.2f luck"):format(item.luck)
			elseif item.tip then
				extra ..= (" +%d%% tips"):format(math.floor(item.tip * 100 + 0.5))
			end
			local st = label(card, extra, 12, C.plumSoft)
			st.Size = UDim2.new(1, -8, 0, 16)
			st.Position = UDim2.fromOffset(4, 108)
			local text, color, action
			if wearing then
				text, color, action =
					"Take off", C.pink, { kind = "unequipAccessory", uid = dressState.uid, slot = item.slot }
			elseif owned > 0 then
				text, color, action =
					("Wear (x%d)"):format(owned),
					C.mint,
					{ kind = "equipAccessory", id = item.id, uid = dressState.uid, slot = item.slot }
			else
				text, color, action =
					("Buy %d"):format(Accessories.cost(item.id) or 0),
					C.lavender,
					{ kind = "buyAccessory", id = item.id }
			end
			local b, h = UiKit.button(card, text, color, UDim2.new(1, -16, 0, 34), 15)
			h.AnchorPoint = Vector2.new(0.5, 1)
			h.Position = UDim2.new(0.5, 0, 1, -4)
			b.Activated:Connect(function()
				if (action.kind == "equipAccessory" or action.kind == "unequipAccessory") and not dressState.uid then
					return
				end
				actionRemote:FireServer(action)
			end)
		end
	end
end

openDress = function(uid: string)
	UiKit.openPanel(dress.zone)
	dressState.uid = uid
	request("accessories", uid)
end

renderers.accessories = function(_p, data)
	dressState.data = data
	if data.uid then
		dressState.uid = data.uid
	end
	if not dressState.uid and data.cats and data.cats[1] then
		dressState.uid = data.cats[1].uid
	end
	renderDress()
	rebuildPreview()
end

-- Index ------------------------------------------------------------------------------------------------

local index = makePanel("index", "Cat Index", "book", C.lavender, 40)
index.arg = 1
local indexHead = frame(index.content, C.lavender, UDim2.fromOffset(200, 32), 16, 3)
indexHead.Rotation = -1.5
local indexCount = label(indexHead, "", 17)
local tierRow = Instance.new("Frame")
tierRow.BackgroundTransparency = 1
tierRow.Position = UDim2.fromOffset(210, 0)
tierRow.Size = UDim2.new(1, -210 - 214, 0, 34)
tierRow.Parent = index.content
local tierRowList = Instance.new("UIListLayout")
tierRowList.FillDirection = Enum.FillDirection.Horizontal
tierRowList.Padding = UDim.new(0, 3)
tierRowList.Parent = tierRow
local indexGrid = Instance.new("Frame")
indexGrid.BackgroundTransparency = 1
indexGrid.Position = UDim2.fromOffset(0, 42)
indexGrid.Size = UDim2.new(1, 0, 1, -46)
indexGrid.Parent = index.content
local indexLayout = Instance.new("UIGridLayout")
indexLayout.CellSize = UDim2.fromOffset(98, 104)
indexLayout.CellPadding = UDim2.fromOffset(8, 8)
indexLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
indexLayout.SortOrder = Enum.SortOrder.LayoutOrder
indexLayout.Parent = indexGrid
-- sayfalar üst satırın sağında (ızgaranın üstüne binmez)
local prevButton, prevHolder = UiKit.button(index.content, "<", C.pink, UDim2.fromOffset(46, 36), 22)
prevHolder.AnchorPoint = Vector2.new(1, 0)
prevHolder.Position = UDim2.new(1, -168, 0, -2)
local nextButton, nextHolder = UiKit.button(index.content, ">", C.pink, UDim2.fromOffset(46, 36), 22)
nextHolder.AnchorPoint = Vector2.new(1, 0)
nextHolder.Position = UDim2.new(1, 0, 0, -2)
local pageText = label(index.content, "", 17)
pageText.AnchorPoint = Vector2.new(1, 0)
pageText.Position = UDim2.new(1, -48, 0, 0)
pageText.Size = UDim2.fromOffset(118, 32)
local indexPages = 1
prevButton.Activated:Connect(function()
	index.arg = math.max(1, (index.arg or 1) - 1)
	request("index", index.arg)
end)
nextButton.Activated:Connect(function()
	index.arg = math.min(indexPages, (index.arg or 1) + 1)
	request("index", index.arg)
end)

renderers.index = function(p, data)
	p.arg = data.page
	indexPages = data.pages
	indexCount.Text = ("Found %d / %d"):format(data.owned, data.total)
	pageText.Text = ("Page %d / %d"):format(data.page, data.pages)
	clear(tierRow)
	for i, t in data.tiers or {} do
		local chip = frame(tierRow, UiKit.TIER[t.tier] or C.grey, UDim2.fromOffset(36, 30), 10, 2)
		chip.LayoutOrder = i
		chip.Rotation = tilt(i, 4)
		local txt = label(chip, ("%d/%d"):format(t.owned, t.total), 10, C.white)
		local st = Instance.new("UIStroke")
		st.Color = C.plum
		st.Thickness = 1.5
		st.Parent = txt
		if t.complete then
			chip.BackgroundColor3 = C.gold
		end
	end
	clear(indexGrid)
	for i, e in data.entries do
		local tierColor = UiKit.TIER[e.tier] or C.grey
		local cell = frame(
			indexGrid,
			if e.seen then C.white:Lerp(tierColor, 0.18) else Color3.fromRGB(214, 208, 220),
			UDim2.new(),
			14,
			2.5
		)
		cell.LayoutOrder = i
		local ic: GuiObject
		if e.seen then
			ic = catThumb(cell, e.catId, 66, tierColor)
		else
			local lock = UiKit.icon(cell, "lock", 64)
			lock.ImageTransparency = 0.35
			lock.Rotation = tilt(i, 6)
			ic = lock
		end
		ic.AnchorPoint = Vector2.new(0.5, 0)
		ic.Position = UDim2.new(0.5, 0, 0, 2)
		local n = label(cell, e.name, 12, if e.seen then C.plum else C.plumSoft)
		n.Size = UDim2.new(1, -4, 0, 32)
		n.Position = UDim2.fromOffset(2, 68)
	end
end

-- Upgrades -----------------------------------------------------------------------------------------------

local UPGRADE_INFO: { [string]: { name: string, icon: string, unit: string, desc: string } } = {
	lure_speed = { name = "Lure Speed", icon = "paw", unit = "s", desc = "Cats arrive faster" },
	cat_slots = { name = "Café Seats", icon = "catface", unit = " cats", desc = "More cats in your café" },
	box_spots = { name = "Box Spot", icon = "box_basic", unit = " boxes", desc = "Open boxes side by side" },
	storage = { name = "Storage", icon = "house", unit = " cats", desc = "Room for more cats" },
}
local upgrades = makePanel("upgrades", "Upgrades", "arrow_up", C.pink, 50)
local upgradeGrid = Instance.new("Frame")
upgradeGrid.BackgroundTransparency = 1
upgradeGrid.Size = UDim2.fromScale(1, 1)
upgradeGrid.Parent = upgrades.content
local upgradeLayout = Instance.new("UIGridLayout")
upgradeLayout.CellSize = UDim2.new(0.5, -8, 0.5, -8)
upgradeLayout.CellPadding = UDim2.fromOffset(12, 12)
upgradeLayout.SortOrder = Enum.SortOrder.LayoutOrder
upgradeLayout.Parent = upgradeGrid

local function fmtValue(id: string, v: number?): string
	if v == nil then
		return "-"
	end
	if id == "lure_speed" then
		return string.format("%.2g", v) .. "s"
	end
	return tostring(v)
end

renderers.upgrades = function(_p, data)
	clear(upgradeGrid)
	for i, u in data.list do
		local info = UPGRADE_INFO[u.id] or { name = u.id, icon = "star", unit = "", desc = "" }
		local slot = Instance.new("Frame")
		slot.BackgroundTransparency = 1
		slot.LayoutOrder = i
		slot.Parent = upgradeGrid
		local card = frame(slot, C.white, UDim2.new(1, -10, 1, -10), 20, 3)
		card.Position = UDim2.fromOffset(5, 5)
		card.Rotation = tilt(i, 1.2)
		local ic = UiKit.icon(card, info.icon, 96)
		ic.Position = UDim2.fromOffset(4, 4)
		ic.Rotation = -8
		local name = label(card, info.name, 26, C.plum, Enum.TextXAlignment.Left)
		name.Size = UDim2.new(1, -120, 0, 32)
		name.Position = UDim2.fromOffset(106, 14)
		local desc = label(card, info.desc, 16, C.plumSoft, Enum.TextXAlignment.Left)
		desc.Size = UDim2.new(1, -120, 0, 22)
		desc.Position = UDim2.fromOffset(106, 48)
		local change = if u.next ~= nil
			then ("%s  >  %s"):format(fmtValue(u.id, u.now), fmtValue(u.id, u.next))
			else ("%s (max)"):format(fmtValue(u.id, u.now))
		local ch = label(card, change, 20, C.plum, Enum.TextXAlignment.Left)
		ch.Size = UDim2.new(1, -120, 0, 26)
		ch.Position = UDim2.fromOffset(106, 76)
		-- seviye noktaları
		local dots = Instance.new("Frame")
		dots.BackgroundTransparency = 1
		dots.Position = UDim2.fromOffset(16, 128)
		dots.Size = UDim2.new(0, 130, 0, 12)
		dots.Parent = card
		local dl = Instance.new("UIListLayout")
		dl.FillDirection = Enum.FillDirection.Horizontal
		dl.Padding = UDim.new(0, 3)
		dl.Parent = dots
		for k = 1, math.min(u.max, 10) do
			local d = frame(dots, if k <= u.level then C.hotPink else C.white, UDim2.fromOffset(10, 10), 5, 2)
			d.LayoutOrder = k
		end
		local text, color, enabled
		if u.cost == nil then
			text, color, enabled = "MAX", C.grey, false
		elseif u.locked then
			text, color, enabled = ("Lv %d"):format(u.minLevel), C.grey, false
		else
			text, color, enabled = money(u.cost), if data.cash >= u.cost then C.mint else C.pink, true
		end
		local buy, holder = UiKit.button(card, text, color, UDim2.fromOffset(170, 52), 22)
		holder.AnchorPoint = Vector2.new(1, 1)
		holder.Position = UDim2.new(1, -10, 1, -8)
		holder.Rotation = tilt(i + 1, 2)
		if enabled then
			local coin = UiKit.icon(buy, "coin", 30)
			coin.AnchorPoint = Vector2.new(0.5, 0.5)
			coin.Position = UDim2.new(0, 6, 0.5, 0)
			buy.Activated:Connect(function()
				actionRemote:FireServer({ kind = "buyUpgrade", id = u.id })
			end)
		end
	end
end

-- Pati Ağacı -----------------------------------------------------------------------------------------

-- Pati Ağacı (S5.2, PoE2 tarzı): sürüklenip yakınlaştırılan düğüm ağı. Alınmış düğüm parlak, alınabilir düğüm
-- nabız gibi atar, keystone büyük. Düğüme dokun → ayrıntı kartı (Allocate / Refund); PC'de sağ tık iade.
local PawTree = require(Shared:WaitForChild("PawTree"))
local UserInputService = game:GetService("UserInputService")

local CLUSTER_COLOR: { [string]: Color3 } = {
	luck = Color3.fromRGB(140, 220, 160),
	wealth = Color3.fromRGB(255, 205, 90),
	speed = Color3.fromRGB(140, 200, 255),
	care = Color3.fromRGB(255, 170, 195),
	customers = Color3.fromRGB(255, 190, 150),
	fusion = Color3.fromRGB(200, 170, 255),
	mutation = Color3.fromRGB(255, 120, 190),
	index = Color3.fromRGB(255, 230, 140),
}
local KIND_SIZE: { [string]: number } = { start = 70, small = 30, bridge = 26, notable = 50, keystone = 72 }
local EFFECT_TEXT: { [string]: (number) -> string } = {
	luckSkill = function(v)
		return ("%+.2f luck"):format(v)
	end,
	incomeSkill = function(v)
		return ("%+d%% income"):format(math.floor(v * 100 + 0.5))
	end,
	offlineHours = function(v)
		return ("+%d h offline earnings"):format(v)
	end,
	lureNodes = function(v)
		return ("+%d faster boxes"):format(v)
	end,
	extraSpots = function(v)
		return ("+%d box spot"):format(v)
	end,
	walkSpeed = function(v)
		return ("+%d%% walk speed"):format(math.floor(v * 100 + 0.5))
	end,
	autoBoxFaster = function(v)
		return ("+%d%% AUTO speed"):format(math.floor(v * 100 + 0.5))
	end,
	sizeBoost = function(v)
		return ("×%.2f bigger cats"):format(v)
	end,
	storage = function(v)
		return ("+%d storage"):format(v)
	end,
	fuseBonusChance = function(v)
		return ("+%d%% fuse bonus"):format(math.floor(v * 100 + 0.5))
	end,
	slots = function(v)
		return ("+%d café slots"):format(v)
	end,
	petBonus = function(v)
		return ("+%d%% petting bonus"):format(math.floor(v * 100 + 0.5))
	end,
	tipBonus = function(v)
		return ("+%d%% tips"):format(math.floor(v * 100 + 0.5))
	end,
	mutationSource = function(v)
		return ("×%.1f mutation chance"):format(1 + v)
	end,
	luckyEvery = function(v)
		return ("lucky box every %d"):format(v)
	end,
	indexCap = function(v)
		return ("+%d%% Index bonus cap"):format(math.floor(v * 100 + 0.5))
	end,
	zoomies = function(_)
		return "Zoomies: fastest boxes"
	end,
}

local function nodeName(n: PawTree.Node): string
	local key = n.name or ("tree_" .. n.id)
	local ok, text = pcall(Strings.get, key)
	if ok and type(text) == "string" and text ~= key then
		return text
	end
	return (n.cluster or n.kind):gsub("^%l", string.upper) .. " " .. n.kind
end

local function effectLines(n: PawTree.Node): string
	local lines = {}
	for k, v in n.effect do
		local f = EFFECT_TEXT[k]
		table.insert(lines, if f then f(v) else ("%s %s"):format(k, tostring(v)))
	end
	table.sort(lines)
	return table.concat(lines, "\n")
end

local skills = makePanel("skills", "Paw Tree", "tree", C.mint, 60)
local treeState = { nodes = {} :: { [string]: boolean }, diamonds = 0, level = 1, rate = 0, resetCost = 0 }
local selectedNode: string? = nil

local head = frame(skills.content, C.mint, UDim2.fromOffset(250, 36), 18, 3)
head.Rotation = -1.5
local gem = UiKit.icon(head, "diamond", 44)
gem.AnchorPoint = Vector2.new(0.5, 0.5)
gem.Position = UDim2.new(0, 10, 0.5, 0)
local diamondsText = label(head, "", 19)
diamondsText.Size = UDim2.new(1, -40, 1, 0)
diamondsText.Position = UDim2.fromOffset(36, 0)
local hint = label(
	skills.content,
	"Drag to look around, tap a node. Diamonds come from new cats, levels and rebirths.",
	14,
	C.plumSoft,
	Enum.TextXAlignment.Left
)
hint.Position = UDim2.fromOffset(262, 4)
hint.Size = UDim2.new(1, -420, 0, 30)
hint.TextWrapped = true
local resetButton, resetHolder = UiKit.button(skills.content, "Reset", C.pink, UDim2.fromOffset(130, 36), 17)
resetHolder.AnchorPoint = Vector2.new(1, 0)
resetHolder.Position = UDim2.new(1, 0, 0, 0)
local resetArmed = false
resetButton.Activated:Connect(function()
	if not resetArmed then
		resetArmed = true
		resetButton.Text = if treeState.resetCost > 0 then "Sure? " .. money(treeState.resetCost) else "Sure? Free"
		return
	end
	resetArmed = false
	actionRemote:FireServer({ kind = "resetTree" })
end)

-- tuval: kırpılan pencere + sürüklenen dünya
local canvas = Instance.new("Frame")
canvas.BackgroundColor3 = Color3.fromRGB(46, 36, 60)
canvas.BackgroundTransparency = 0.05
canvas.ClipsDescendants = true
canvas.Position = UDim2.fromOffset(0, 44)
canvas.Size = UDim2.new(1, 0, 1, -44)
canvas.Parent = skills.content
UiKit.corner(canvas, 18)
local WORLD = 2300
local world = Instance.new("Frame")
world.BackgroundTransparency = 1
world.Size = UDim2.fromOffset(WORLD, WORLD)
world.AnchorPoint = Vector2.new(0.5, 0.5)
world.Position = UDim2.fromScale(0.5, 0.5)
world.Parent = canvas
local worldScale = Instance.new("UIScale")
worldScale.Scale = 0.45
worldScale.Parent = world
local linkLayer = Instance.new("Frame")
linkLayer.BackgroundTransparency = 1
linkLayer.Size = UDim2.fromScale(1, 1)
linkLayer.Parent = world
local nodeLayer = Instance.new("Frame")
nodeLayer.BackgroundTransparency = 1
nodeLayer.Size = UDim2.fromScale(1, 1)
nodeLayer.ZIndex = 2
nodeLayer.Parent = world

local pan = Vector2.new(0, 0)
local function applyPan()
	world.Position = UDim2.new(0.5, pan.X, 0.5, pan.Y)
end
local function pos(n: PawTree.Node): Vector2
	return Vector2.new(WORLD / 2 + n.x, WORLD / 2 + n.y)
end

-- çizgiler (bir kez)
local linkParts: { { a: string, b: string, line: Frame } } = {}
do
	local seen: { [string]: boolean } = {}
	for _, n in PawTree.NODES do
		for _, other in n.links do
			local key = if n.id < other then n.id .. "|" .. other else other .. "|" .. n.id
			local m = PawTree.node(other)
			if m and not seen[key] then
				seen[key] = true
				local a, b = pos(n), pos(m)
				local d = b - a
				local line = Instance.new("Frame")
				line.BorderSizePixel = 0
				line.AnchorPoint = Vector2.new(0.5, 0.5)
				line.Position = UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2)
				line.Size = UDim2.fromOffset(d.Magnitude, 6)
				line.Rotation = math.deg(math.atan2(d.Y, d.X))
				line.BackgroundColor3 = Color3.fromRGB(110, 96, 130)
				line.Parent = linkLayer
				table.insert(linkParts, { a = n.id, b = other, line = line })
			end
		end
	end
end

-- düğümler (bir kez)
local nodeButtons: { [string]: { button: TextButton, stroke: UIStroke, node: PawTree.Node, state: string? } } = {}
local detail = UiKit.card(skills.content, C.cream, UDim2.fromOffset(300, 190))
detail.AnchorPoint = Vector2.new(1, 1)
detail.Position = UDim2.new(1, -10, 1, -10)
detail.ZIndex = 10
detail.Visible = false
local detailTitle = label(detail, "", 20)
detailTitle.Size = UDim2.new(1, -24, 0, 28)
detailTitle.Position = UDim2.fromOffset(12, 10)
detailTitle.ZIndex = 11
local detailBody = label(detail, "", 15, C.plumSoft, Enum.TextXAlignment.Left)
detailBody.Size = UDim2.new(1, -24, 0, 90)
detailBody.Position = UDim2.fromOffset(12, 40)
detailBody.TextYAlignment = Enum.TextYAlignment.Top
detailBody.TextWrapped = true
detailBody.ZIndex = 11
local actButton, actHolder = UiKit.button(detail, "Allocate", C.mint, UDim2.new(1, -24, 0, 42), 18)
actHolder.AnchorPoint = Vector2.new(0.5, 1)
actHolder.Position = UDim2.new(0.5, 0, 1, -10)
actButton.ZIndex = 12

local function nodeState(id: string): string
	if treeState.nodes[id] or id == PawTree.START then
		return "owned"
	end
	local ok, why = PawTree.canAllocate(treeState.nodes, id, treeState.diamonds, treeState.level)
	if ok then
		return "can"
	end
	return why or "no"
end

local function showDetail(id: string?)
	selectedNode = id
	local n = id and PawTree.node(id)
	if not n or not id then
		detail.Visible = false
		return
	end
	detail.Visible = true
	detailTitle.Text = nodeName(n)
	local st = nodeState(id)
	local body = effectLines(n)
	if n.kind == "keystone" then
		body = "KEYSTONE\n" .. body
	end
	if n.minLevel then
		body ..= ("\nNeeds level %d"):format(n.minLevel)
	end
	detailBody.Text = body
	if st == "owned" then
		if id == PawTree.START then
			actHolder.Visible = false
		else
			actHolder.Visible = true
			actButton.Text = "Refund  " .. money(PawTree.refundCost(treeState.rate, id))
			actButton.BackgroundColor3 = C.pink
		end
	else
		actHolder.Visible = true
		actButton.BackgroundColor3 = if st == "can" then C.mint else C.grey
		actButton.Text = if st == "can"
			then ("Allocate  %d"):format(PawTree.costFor(treeState.nodes, n.id))
			elseif st == "not_adjacent" then "Connect a neighbour first"
			elseif st == "locked" then ("Level %d needed"):format(n.minLevel or 0)
			elseif st == "not_enough_diamonds" then ("Need %d diamonds"):format(PawTree.costFor(treeState.nodes, n.id))
			else "Locked"
	end
end

actButton.Activated:Connect(function()
	local id = selectedNode
	if not id then
		return
	end
	local st = nodeState(id)
	if st == "owned" then
		actionRemote:FireServer({ kind = "refundNode", id = id })
	elseif st == "can" then
		actionRemote:FireServer({ kind = "allocateNode", id = id })
	end
end)

for _, n in PawTree.NODES do
	local size = KIND_SIZE[n.kind] or 30
	local p = pos(n)
	local b = Instance.new("TextButton")
	b.Text = ""
	b.AutoButtonColor = false
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = UDim2.fromOffset(p.X, p.Y)
	b.Size = UDim2.fromOffset(size, size)
	b.BackgroundColor3 = CLUSTER_COLOR[n.cluster or ""] or C.cream
	b.ZIndex = 3
	UiKit.corner(b, if n.kind == "keystone" then size * 0.3 else size / 2)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = if n.kind == "keystone" or n.kind == "start" then 6 else 4
	stroke.Color = C.plum
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = b
	if n.kind == "keystone" then
		b.Rotation = 45
	end
	if n.kind == "start" then
		local ic = UiKit.icon(b, "paw", size)
		ic.ZIndex = 4
	end
	b.Parent = nodeLayer
	nodeButtons[n.id] = { button = b, stroke = stroke, node = n }
	b.Activated:Connect(function()
		showDetail(n.id)
		UiKit.pop(b, 0.8)
	end)
	b.MouseButton2Click:Connect(function()
		if treeState.nodes[n.id] then
			actionRemote:FireServer({ kind = "refundNode", id = n.id })
		end
	end)
end

local function paintTree()
	for id, entry in nodeButtons do
		local st = nodeState(id)
		entry.state = st
		local base = CLUSTER_COLOR[entry.node.cluster or ""] or C.cream
		if st == "owned" then
			entry.button.BackgroundColor3 = base
			entry.button.BackgroundTransparency = 0
			entry.stroke.Color = Color3.fromRGB(255, 240, 180)
		elseif st == "can" then
			entry.button.BackgroundColor3 = base:Lerp(Color3.fromRGB(60, 50, 70), 0.35)
			entry.button.BackgroundTransparency = 0
			entry.stroke.Color = Color3.fromRGB(255, 255, 255)
		else
			entry.button.BackgroundColor3 = base:Lerp(Color3.fromRGB(60, 50, 70), 0.7)
			entry.button.BackgroundTransparency = 0.15
			entry.stroke.Color = Color3.fromRGB(90, 76, 104)
		end
	end
	for _, l in linkParts do
		local both = (treeState.nodes[l.a] or l.a == PawTree.START) and (treeState.nodes[l.b] or l.b == PawTree.START)
		l.line.BackgroundColor3 = if both then Color3.fromRGB(255, 226, 150) else Color3.fromRGB(110, 96, 130)
	end
	diamondsText.Text = ("%d diamonds"):format(treeState.diamonds)
	resetArmed = false
	resetButton.Text = "Reset"
	showDetail(selectedNode)
end

-- sürükleme ve yakınlaştırma
local dragging: InputObject? = nil
local dragFrom = Vector2.zero
local panFrom = Vector2.zero
canvas.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = input
		dragFrom = Vector2.new(input.Position.X, input.Position.Y)
		panFrom = pan
	end
end)
UserInputService.InputChanged:Connect(function(input)
	if not skills.zone.Visible then
		return
	end
	if dragging and (input == dragging or input.UserInputType == Enum.UserInputType.MouseMovement) then
		local now = Vector2.new(input.Position.X, input.Position.Y)
		pan = panFrom + (now - dragFrom)
		applyPan()
	elseif input.UserInputType == Enum.UserInputType.MouseWheel then
		worldScale.Scale = math.clamp(worldScale.Scale + input.Position.Z * 0.06, 0.25, 1.2)
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if dragging and (input == dragging or input.UserInputType == Enum.UserInputType.MouseButton1) then
		dragging = nil
	end
end)
-- dokunmatik yakınlaştırma düğmeleri
for i, spec in { { "+", 0.1 }, { "-", -0.1 } } do
	local zb, zh = UiKit.button(canvas, spec[1], C.cream, UDim2.fromOffset(44, 40), 24)
	zh.AnchorPoint = Vector2.new(0, 1)
	zh.Position = UDim2.new(0, 10 + (i - 1) * 52, 1, -10)
	zb.ZIndex = 8
	zb.Activated:Connect(function()
		worldScale.Scale = math.clamp(worldScale.Scale + spec[2], 0.25, 1.2)
	end)
end

-- nabız: alınabilir düğümler hafifçe büyüyüp küçülür
game:GetService("RunService").RenderStepped:Connect(function()
	if not skills.zone.Visible then
		return
	end
	local k = 1 + math.sin(os.clock() * 5) * 0.08
	for id, entry in nodeButtons do
		if entry.state ~= "owned" then
			local st = entry.state
			local size = KIND_SIZE[entry.node.kind] or 30
			local s = if st == "can" then size * k else size
			entry.button.Size = UDim2.fromOffset(s, s)
		end
	end
end)

renderers.skills = function(_p, data)
	treeState.nodes = {}
	for _, id in data.nodes or {} do
		treeState.nodes[id] = true
	end
	treeState.diamonds = data.diamonds or 0
	treeState.level = data.level or 1
	treeState.rate = data.rate or 0
	treeState.resetCost = data.resetCost or 0
	paintTree()
end

-- Shop -------------------------------------------------------------------------------------------------

local SHOP_INFO: { [string]: { name: string, desc: string, icon: string, color: Color3 } } = {
	starter_paws = {
		name = "Starter Paws",
		desc = "AUTO boxes, Scarf Kitten, +0.25 luck, +10% income",
		icon = "gift",
		color = C.butter,
	},
	lucky_paws = { name = "Lucky Paws", desc = "+0.5 luck on every box", icon = "star", color = C.mint },
	fast_paws = { name = "Fast Paws", desc = "Cats arrive 0.3s faster", icon = "paw", color = C.baby },
	big_storage = { name = "Big Storage", desc = "+50 cat storage", icon = "house", color = C.peach },
	vip = { name = "VIP", desc = "+10% tips and a VIP badge", icon = "heart", color = C.pink },
	cafe_themes = { name = "Café Themes", desc = "Unlock cute café themes", icon = "bag", color = C.lavender },
	double_cash = { name = "2x Cash", desc = "Double passive income", icon = "coin", color = C.butter },
	treat_snack = { name = "Treat Snack", desc = "+0.5 luck for 10 minutes", icon = "fish", color = C.baby },
	treat_potion = { name = "Luck Potion", desc = "+1.0 luck for 15 minutes", icon = "drink_berry_tea", color = C.pink },
	customer_call = {
		name = "Customer Call",
		desc = "A customer visits right away",
		icon = "drink_latte",
		color = C.mint,
	},
}
local shop = makePanel("shop", "Shop", "bag", C.butter, 70)
-- dikey ızgara: kartlar kesilmez; bitmiş teklifler ve hazır olmayan grup ödülü gösterilmez
local shopScroll = scroller(shop.content, UDim2.fromScale(1, 1), UDim2.new())
local shopGrid = Instance.new("UIGridLayout")
shopGrid.CellSize = UDim2.fromOffset(200, 300)
shopGrid.CellPadding = UDim2.fromOffset(14, 10)
shopGrid.HorizontalAlignment = Enum.HorizontalAlignment.Center
shopGrid.SortOrder = Enum.SortOrder.LayoutOrder
shopGrid.Parent = shopScroll

local function shopCard(order: number, color: Color3, icon: string, title: string, body: string): (GuiObject, number)
	local slot = Instance.new("Frame")
	slot.BackgroundTransparency = 1
	slot.LayoutOrder = order
	slot.Parent = shopScroll
	local card = frame(slot, color, UDim2.new(1, -8, 1, -26), 22, 3)
	card.Position = UDim2.fromOffset(4, 22)
	local shade = Instance.new("UIGradient")
	shade.Rotation = 90
	shade.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(226, 220, 232))
	shade.Parent = card
	local ic = UiKit.icon(card, icon, 110)
	ic.AnchorPoint = Vector2.new(0.5, 0)
	ic.Position = UDim2.new(0.5, 0, 0, -26)
	ic.Rotation = tilt(order + 1, 8)
	UiKit.float(ic, 3, 1.4 + (order % 5) * 0.1, order, 4)
	local name = label(card, title, 22)
	name.Size = UDim2.new(1, -12, 0, 28)
	name.Position = UDim2.fromOffset(6, 88)
	local desc = label(card, body, 15, C.plumSoft)
	desc.Size = UDim2.new(1, -20, 0, 76)
	desc.Position = UDim2.fromOffset(10, 118)
	desc.TextWrapped = true
	return card, order
end

renderers.shop = function(_p, data)
	clear(shopScroll)
	-- grup ödülü kartı (en başta): gruba katıl, 3 Fancy kutu; grup kurulana dek gizli
	if data.groupReady or data.groupClaimed then
		local card = shopCard(-1, C.baby, "box_fancy", "Group Gift", "Join our group and get 3 Fancy Boxes!")
		local text, color = "Claim", C.mint
		if data.groupClaimed then
			text, color = "Claimed", C.grey
		end
		local b, holder = UiKit.button(card, text, color, UDim2.new(1, -24, 0, 50), 22)
		holder.AnchorPoint = Vector2.new(0.5, 1)
		holder.Position = UDim2.new(0.5, 0, 1, -10)
		if not data.groupClaimed then
			b.Activated:Connect(function()
				groupRemote:FireServer()
			end)
		end
	end
	for i, item in data.list do
		if not item.owned and not item.canBuy and item.reason == "expired" then
			continue -- süresi biten teklif (Starter Paws)
		end
		local info = SHOP_INFO[item.id] or { name = item.id, desc = "", icon = "star", color = C.cream }
		local card = shopCard(if item.id == "starter_paws" then 0 else i, info.color, info.icon, info.name, info.desc)
		if item.kind == "product" then
			local tag = frame(card, C.white, UDim2.fromOffset(78, 22), 11, 2)
			tag.Position = UDim2.fromOffset(-6, -4)
			tag.Rotation = -10
			label(tag, "Boost", 13, C.hotPink)
		elseif item.id == "starter_paws" and item.canBuy then
			local tag = frame(card, C.hotPink, UDim2.fromOffset(88, 24), 12, 2)
			tag.AnchorPoint = Vector2.new(1, 0)
			tag.Position = UDim2.new(1, 8, 0, -4)
			tag.Rotation = 12
			local h = math.floor((data.starterLeft or 0) / 3600)
			label(tag, ("%dh left"):format(h), 13, C.white)
		end
		local text, color = ("R$ %d"):format(item.robux or 0), C.mint
		if item.owned then
			text, color = "Owned", C.grey
		elseif not item.canBuy then
			text, color = "Unavailable", C.grey
		end
		local buy, holder = UiKit.button(card, text, color, UDim2.new(1, -24, 0, 50), 22)
		holder.AnchorPoint = Vector2.new(0.5, 1)
		holder.Position = UDim2.new(0.5, 0, 1, -10)
		if item.canBuy and not item.owned then
			buy.Activated:Connect(function()
				buyRemote:FireServer(item.id)
			end)
		end
	end
end

-- Café: kafe basamağı ve rebirth ---------------------------------------------------------------------

local UNLOCK_TEXT: { [string]: string } = {
	cosmic_box = "Cosmic Box",
	auto_box = "AUTO boxes",
	cart_special_stock = "Special cart stock",
	cafe_theme = "Café theme",
}
local cafe = makePanel("cafe", "My Café", "house", C.baby, 80)
local tierCard = frame(cafe.content, C.white, UDim2.new(0.5, -8, 1, 0), 22, 3)
tierCard.Rotation = -1
local rebirthCard = frame(cafe.content, C.lavender, UDim2.new(0.5, -8, 1, 0), 22, 3)
rebirthCard.AnchorPoint = Vector2.new(1, 0)
rebirthCard.Position = UDim2.new(1, 0, 0, 0)
rebirthCard.Rotation = 1
local rebirthIcon = UiKit.icon(rebirthCard, "rebirth", 70)
rebirthIcon.AnchorPoint = Vector2.new(0.5, 0.5)
rebirthIcon.Position = UDim2.fromOffset(20, 16)
rebirthIcon.Rotation = -10
UiKit.float(rebirthIcon, 3, 1.5, 0.4, 6)
local houseIcon = UiKit.icon(tierCard, "house", 70)
houseIcon.AnchorPoint = Vector2.new(0.5, 0.5)
houseIcon.Position = UDim2.fromOffset(20, 16)
houseIcon.Rotation = -10
UiKit.float(houseIcon, 3, 1.3, 1.9, 6)
local rebirthArmed = false

-- Tema seçici (Café Themes pass'i): rebirth kartının yerinde açılır
local themePicker = frame(cafe.content, C.cream, UDim2.new(0.5, -8, 1, 0), 22, 3)
themePicker.AnchorPoint = Vector2.new(1, 0)
themePicker.Position = UDim2.new(1, 0, 0, 0)
themePicker.Visible = false
local themeTitle = label(themePicker, "Café Look", 22, C.plum)
themeTitle.Size = UDim2.new(1, -20, 0, 30)
themeTitle.Position = UDim2.fromOffset(10, 8)
local themeHint = label(themePicker, "", 14, C.plumSoft)
themeHint.Size = UDim2.new(1, -30, 0, 34)
themeHint.Position = UDim2.fromOffset(15, 38)
themeHint.TextWrapped = true
local themeGrid = Instance.new("Frame")
themeGrid.BackgroundTransparency = 1
themeGrid.Position = UDim2.fromOffset(12, 78)
themeGrid.Size = UDim2.new(1, -24, 1, -150)
themeGrid.Parent = themePicker
local themeLayout = Instance.new("UIGridLayout")
themeLayout.CellSize = UDim2.new(0.25, -6, 0, 78)
themeLayout.CellPadding = UDim2.fromOffset(6, 6)
themeLayout.SortOrder = Enum.SortOrder.LayoutOrder
themeLayout.Parent = themeGrid
local themeBuy, themeBuyHolder = UiKit.button(themePicker, "Get Café Themes", C.mint, UDim2.new(1, -40, 0, 50), 20)
themeBuyHolder.AnchorPoint = Vector2.new(0.5, 1)
themeBuyHolder.Position = UDim2.new(0.5, 0, 1, -12)
themeBuy.Activated:Connect(function()
	buyRemote:FireServer("cafe_themes")
end)
cafe.zone:GetPropertyChangedSignal("Visible"):Connect(function()
	if not cafe.zone.Visible then
		themePicker.Visible = false
		rebirthCard.Visible = true
	end
end)

-- maliyet ilerlemesi: para / hedef, üstünde "66M / 550M"; yeterliyse dolu ve "Ready!"
local function costBar(parent: GuiObject, y: number, have: number, need: number, color: Color3)
	local track = frame(parent, C.white, UDim2.new(1, -44, 0, 26), 13, 2)
	track.Position = UDim2.fromOffset(22, y)
	local k = if need > 0 then math.clamp(have / need, 0, 1) else 1
	local fill = frame(track, if k >= 1 then C.mint else color, UDim2.fromScale(math.max(k, 0.06), 1), 13)
	fill.ZIndex = track.ZIndex + 1
	local txt = label(
		track,
		if k >= 1 then "Ready!" else ("%s / %s"):format(money(have), money(need)),
		15,
		C.plum
	)
	txt.ZIndex = track.ZIndex + 2
end

-- kafe basamağı merdiveni: 10 yuvarlak, nadirlik renginde; geçilenler dolu, şimdiki büyük ve evli
local function tierLadder(parent: GuiObject, y: number, tiers: { any }, current: number)
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Position = UDim2.fromOffset(22, y)
	row.Size = UDim2.new(1, -44, 0, 44)
	row.Parent = parent
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 5)
	list.Parent = row
	for i, t in tiers do
		local on = i <= current
		local size = if i == current then 40 else 26
		local dot = frame(row, if on then (UiKit.TIER[t.rarity] or C.grey) else C.cream, UDim2.fromOffset(size, size), size / 2, 2)
		dot.LayoutOrder = i
		if i == current then
			local ic = UiKit.icon(dot, "house", 34)
			ic.AnchorPoint = Vector2.new(0.5, 0.5)
			ic.Position = UDim2.fromScale(0.5, 0.45)
		else
			label(dot, tostring(i), 12, if on then C.white else C.plumSoft)
		end
	end
end

renderers.cafe = function(_p, data)
	for _, card in { tierCard, rebirthCard } do
		for _, c in card:GetChildren() do
			if c:IsA("GuiObject") and c ~= rebirthIcon and c ~= houseIcon then
				c:Destroy()
			end
		end
	end
	-- kafe basamağı
	local cur = data.tiers[data.tier]
	local nxt = data.tiers[data.tier + 1]
	local t1 = label(tierCard, "Café Level", 22, C.plum)
	t1.Size = UDim2.new(1, -60, 0, 30)
	t1.Position = UDim2.fromOffset(50, 10)
	local band = frame(tierCard, UiKit.TIER[cur.rarity] or C.grey, UDim2.new(1, -40, 0, 40), 18, 3)
	band.Position = UDim2.fromOffset(20, 50)
	band.Rotation = -1.5
	local bt = label(band, ("%d. %s"):format(data.tier, Strings.get("cafe_tier_" .. cur.id)), 20, C.white)
	local bs = Instance.new("UIStroke")
	bs.Color = C.plum
	bs.Thickness = 2.5
	bs.Parent = bt
	local lines = {}
	if nxt then
		table.insert(lines, ("Next: %s"):format(Strings.get("cafe_tier_" .. nxt.id)))
		table.insert(lines, ("Cost: %s coins"):format(money(nxt.cost)))
		if nxt.rebirths then
			table.insert(lines, ("Needs Rebirth %d  (you: %d)"):format(nxt.rebirths, data.rebirths))
		end
		if nxt.index then
			table.insert(lines, ("Needs %d cats in Index  (you: %d)"):format(nxt.index, data.indexCount))
		end
		table.insert(lines, "New look, new customers, more seats!")
	else
		table.insert(lines, "Your café is at the top. Legendary!")
	end
	local info = label(tierCard, table.concat(lines, "\n"), 19, C.plum, Enum.TextXAlignment.Left)
	info.Size = UDim2.new(1, -40, 0, 120)
	info.Position = UDim2.fromOffset(22, 100)
	info.TextYAlignment = Enum.TextYAlignment.Top
	if nxt then
		costBar(tierCard, 228, data.cash or 0, nxt.cost, C.baby)
	end
	tierLadder(tierCard, 266, data.tiers, data.tier)
	if nxt then
		local up, holder = UiKit.button(
			tierCard,
			"Upgrade Café",
			if data.canUpgrade then C.mint else C.grey,
			UDim2.new(1, -40, 0, 50),
			22
		)
		holder.AnchorPoint = Vector2.new(0.5, 1)
		holder.Position = UDim2.new(0.5, 0, 1, -12)
		holder.Rotation = 1
		if data.canUpgrade then
			up.Activated:Connect(function()
				actionRemote:FireServer({ kind = "buyCafeTier" })
			end)
		end
	end
	local deco, decoHolder = UiKit.button(tierCard, "Decorate", C.pink, UDim2.new(0.5, -26, 0, 46), 20)
	decoHolder.AnchorPoint = Vector2.new(0, 1)
	decoHolder.Position = UDim2.new(0, 20, 1, -70)
	deco.Activated:Connect(function()
		UiKit.closePanel(cafe.zone)
		UiKit.signal("Yerlestir"):Fire() -- yerleştirme modu (BuildMode)
	end)
	-- Café Themes: kafenin görünümü (pass'le 10 tema; yalnızca görsel)
	local themesButton, themesHolder = UiKit.button(tierCard, "Themes", C.lavender, UDim2.new(0.5, -26, 0, 46), 20)
	themesHolder.AnchorPoint = Vector2.new(1, 1)
	themesHolder.Position = UDim2.new(1, -20, 1, -70)
	themesButton.Activated:Connect(function()
		themePicker.Visible = not themePicker.Visible
		rebirthCard.Visible = not themePicker.Visible
	end)
	clear(themeGrid)
	themeHint.Text = if data.themesOwned then "Pick your café's look. Your level and customers stay the same."
		else "Café Themes pass: dress your café in any of the 10 looks!"
	themeBuyHolder.Visible = not data.themesOwned
	for i = 0, #data.tiers do
		local t = data.tiers[i]
		local color = if t then (UiKit.TIER[t.rarity] or C.grey) else C.cream
		local on = (data.theme or 0) == i
		local cell = frame(themeGrid, if on then C.butter else C.white, UDim2.new(), 14, 2.5)
		cell.LayoutOrder = i
		local sw = frame(cell, color, UDim2.new(1, -16, 0, 34), 12)
		sw.Position = UDim2.fromOffset(8, 8)
		local ic = UiKit.icon(sw, if t then "house" else "rebirth", 30)
		ic.AnchorPoint = Vector2.new(0.5, 0.5)
		ic.Position = UDim2.fromScale(0.5, 0.5)
		local n = label(cell, if t then Strings.get("cafe_tier_" .. t.id) else "My Level", 12, C.plum)
		n.Size = UDim2.new(1, -8, 0, 30)
		n.Position = UDim2.fromOffset(4, 44)
		n.TextWrapped = true
		if not data.themesOwned then
			cell.BackgroundTransparency = 0.35
		end
		local hit = Instance.new("TextButton")
		hit.BackgroundTransparency = 1
		hit.Text = ""
		hit.Size = UDim2.fromScale(1, 1)
		hit.ZIndex = 5
		hit.Parent = cell
		hit.Activated:Connect(function()
			if data.themesOwned then
				actionRemote:FireServer({ kind = "setCafeTheme", theme = i })
				task.delay(0.3, request, "cafe", nil)
			else
				buyRemote:FireServer("cafe_themes")
			end
			UiKit.pop(cell, 0.92)
		end)
	end
	-- rebirth
	local r1 = label(rebirthCard, ("Rebirth %d"):format(data.rebirths + 1), 22, C.plum)
	r1.Size = UDim2.new(1, -60, 0, 30)
	r1.Position = UDim2.fromOffset(50, 10)
	local rl = {
		("Cost: %s coins"):format(money(data.rebirthCost)),
		("Income bonus: +%d%%  >  +%d%%"):format(
			math.floor(data.bonusNow.income * 100 + 0.5),
			math.floor(data.bonusNext.income * 100 + 0.5)
		),
		("Luck bonus: +%.2f  >  +%.2f"):format(data.bonusNow.luck, data.bonusNext.luck),
		"Cash and upgrades reset. Cats stay!",
	}
	for _, u in data.unlocks do
		if not u.done then
			table.insert(rl, ("Rebirth %d unlocks: %s"):format(u.rebirth, UNLOCK_TEXT[u.id] or u.id))
			break
		end
	end
	local rinfo = label(rebirthCard, table.concat(rl, "\n"), 19, C.plum, Enum.TextXAlignment.Left)
	rinfo.Size = UDim2.new(1, -40, 0, 150)
	rinfo.Position = UDim2.fromOffset(22, 50)
	rinfo.TextYAlignment = Enum.TextYAlignment.Top
	costBar(rebirthCard, 228, data.cash or 0, data.rebirthCost, C.hotPink)
	rebirthArmed = false
	local rb, rholder = UiKit.button(
		rebirthCard,
		"Rebirth",
		if data.canRebirth then C.hotPink else C.grey,
		UDim2.new(1, -40, 0, 50),
		22
	)
	rholder.AnchorPoint = Vector2.new(0.5, 1)
	rholder.Position = UDim2.new(0.5, 0, 1, -12)
	rholder.Rotation = -1
	if data.canRebirth then
		rb.TextColor3 = C.white
		rb.Activated:Connect(function()
			if not rebirthArmed then
				rebirthArmed = true
				rb.Text = "Sure? Tap again"
				return
			end
			rebirthArmed = false
			actionRemote:FireServer({ kind = "rebirth" })
		end)
	end
end

-- Sunucudan gelenler -------------------------------------------------------------------------------------

panelData.OnClientEvent:Connect(function(kind: any, payload: any)
	local p = type(kind) == "string" and panels[kind]
	local render = type(kind) == "string" and renderers[kind]
	if p and render and type(payload) == "table" then
		local ok, err = pcall(render, p, payload)
		if not ok then
			warn("[KK:Panel] " .. kind .. ": " .. tostring(err))
		end
	end
end)

-- Başarılı eylemden sonra açık panel tazelenir (fiyat, seviye, liste).
resultRemote.OnClientEvent:Connect(function(r)
	if type(r) ~= "table" or not r.ok or r.action == "income" then
		return
	end
	for kind, p in panels do
		if p.zone.Visible then
			request(kind, p.arg)
		end
	end
end)
