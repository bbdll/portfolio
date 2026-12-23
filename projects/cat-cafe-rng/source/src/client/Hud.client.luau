--!strict
-- Ana HUD (istemci, yalnızca gösterir). Kedi temalı, emojisiz: bütün ikonlar Blender render'ı (UiIcons).
-- Tasarım: öğeler birbirinden ayrı, hafif eğik ve süzülen çıkartmalar; kulaklı haplar, yastık üstünde
-- duran kutular, bantlı görev kâğıdı. Bölgeler çakışmaz: üst orta para; sol menü; sağda teklif ve
-- görevler; alt ortada kutu rafı, OPEN ve AUTO; ortada açılış kartı ve paneller (tek panel).
-- Veri sunucudan: "Hud" (HudModel.build + bekleme bilgisi), "Sonuc" (eylem sonucu ve olaylar).
-- İstemci yalnızca niyet yollar ("Eylem", "Otomatik", "SatinAl"); para ve sonuç sunucuda.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Visual = ReplicatedStorage:WaitForChild("Visual")
local Boxes = require(Shared:WaitForChild("Boxes"))
local CatCatalog = require(Shared:WaitForChild("CatCatalog"))
local Economy = require(Shared:WaitForChild("Economy"))
local Strings = require(Shared:WaitForChild("Strings"))
local Toasts = require(Shared:WaitForChild("Toasts"))
local UiKit = require(Visual:WaitForChild("UiKit"))
local Icons = require(Visual:WaitForChild("UiIcons"))
local HatchReveal = require(Visual:WaitForChild("HatchReveal"))
local Cutscene = require(Visual:WaitForChild("Cutscene"))
local Sfx = require(Visual:WaitForChild("Sfx"))
Sfx.startMusic()

local remotes = ReplicatedStorage:WaitForChild("Uzak")
local hudRemote = remotes:WaitForChild("Hud") :: RemoteEvent
local resultRemote = remotes:WaitForChild("Sonuc") :: RemoteEvent
local actionRemote = remotes:WaitForChild("Eylem") :: RemoteEvent
local autoRemote = remotes:WaitForChild("Otomatik") :: RemoteEvent
local buyRemote = remotes:WaitForChild("SatinAl") :: RemoteEvent

local C = UiKit.C
local root = UiKit.root()

-- Varsayılan oyuncu listesi kapalı: sağ sütunla çakışmasın (kafe tabelaları isimleri gösterir)
pcall(function()
	game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
end)

local BOX_COLOR: { [string]: Color3 } = {
	basic = C.peach,
	cozy = C.pink,
	fancy = C.lavender,
	royal = C.butter,
	cosmic = Color3.fromRGB(170, 160, 240),
	wish = C.baby,
}
local REASON_TEXT: { [string]: string } = {
	not_enough_cash = "Not enough cash!",
	storage_full = "Storage is full! Fuse or sell some cats.",
	locked = "Locked for now!",
	not_ready = "Not ready yet!",
	soon = "Coming soon!",
	owned = "You already own this!",
	expired = "This offer has ended.",
	busy = "One moment...",
	error = "Something went wrong, try again.",
	max_level = "Already maxed!",
	nothing = "Nothing to claim.",
	already_claimed = "Already claimed!",
	not_here = "Go to your café to do that!",
	last_cat = "You can't sell your last cat!",
	cafe_full = "Your café is full! Upgrade Café Seats.",
	storage_full_move = "Storage is full!",
	locked_tier = "Upgrade your café first!",
	locked_rebirth = "Needs more rebirths!",
	locked_index = "Find more cats for your Index!",
	cannot_learn = "You can't learn that yet.",
	no_customer = "That customer isn't waiting.",
	already_served = "Already served!",
	no_tip = "No tip yet!",
	already_tipped = "Tip already collected!",
	max_tier = "Your café is already at the top!",
}

local function money(n: number): string
	return Economy.format(math.max(0, n))
end

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function shortBox(id: string): string
	return (string.gsub(Strings.get("box_" .. id), " Box$", ""))
end

-- Kontur (okunaklı beyaz yazı için)
local function textStroke(label: TextLabel, thickness: number?)
	local s = Instance.new("UIStroke")
	s.Color = C.plum
	s.Thickness = thickness or 2.5
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.Parent = label
end

local function frame(parent: Instance, color: Color3, size: UDim2, radius: number, strokeWidth: number?): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = color
	f.Size = size
	f.BorderSizePixel = 0
	UiKit.corner(f, radius)
	if strokeWidth then
		UiKit.stroke(f, strokeWidth)
	end
	f.Parent = parent
	return f
end

-- Durum ---------------------------------------------------------------------------------------------

local hud: { [string]: any }? = nil
local hudAt = 0
local shownCash = 0
local selected = "basic"
local pendingOpens: { number } = {}
local toastQueue = Toasts.new()

-- Üst orta: kulaklı para hapı, coin çıkartması, gelir etiketi, kalp seviye rozeti -----------------------

-- Ekranın en üstünde (kullanıcı 2026-09-27): Roblox üst çubuğunun ortası boş, para oraya çıkar.
local top = UiKit.zone(root, "Para", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 0), Vector2.new(440, 142))
local function placeTop()
	local inset = GuiService:GetGuiInset()
	top.Position = UDim2.new(0.5, 0, 0, -inset.Y + 2)
end
placeTop()
GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(placeTop)

local cashBody = UiKit.surface(top, "ui_plate", UDim2.fromOffset(270, 78), C.butter)
cashBody.Name = "Cash"
cashBody.AnchorPoint = Vector2.new(0.5, 0)
cashBody.Position = UDim2.new(0.5, 6, 0, 8)
cashBody.ZIndex = 3
local cashText = UiKit.text(cashBody, "0", 40)
cashText.ZIndex = 4
cashText.Size = UDim2.new(1, -70, 1, -14)
cashText.Position = UDim2.fromOffset(56, 0)
cashText.TextWrapped = false
UiKit.whiteText(cashText, 3)

local coin = UiKit.icon(top, "coin", 88)
coin.AnchorPoint = Vector2.new(0.5, 0.5)
coin.Position = UDim2.new(0.5, 6 - 125, 0, 45)
coin.Rotation = -10
coin.ZIndex = 5
UiKit.float(coin, 3, 1.7, 0, 6)

local rateTag = UiKit.surface(top, "ui_plate", UDim2.fromOffset(160, 42), C.mint)
rateTag.AnchorPoint = Vector2.new(0.5, 0)
rateTag.Position = UDim2.new(0.5, -20, 0, 82)
local ratePaw = UiKit.icon(rateTag, "paw", 30)
ratePaw.AnchorPoint = Vector2.new(0, 0.5)
ratePaw.Position = UDim2.new(0, -8, 0.5, 0)
local rateText = UiKit.text(rateTag, "+0/s", 21)
rateText.Size = UDim2.new(1, -28, 1, -8)
rateText.Position = UDim2.fromOffset(22, 0)
UiKit.whiteText(rateText, 2.2)
UiKit.float(rateTag, 2, 1.3, 1.2, 1.5)

local heart = UiKit.icon(top, "heart", 96)
heart.AnchorPoint = Vector2.new(0.5, 0.5)
heart.Position = UDim2.new(0.5, 176, 0, 42)
heart.Rotation = 8
local levelNum = UiKit.text(heart, "1", 26, C.white)
levelNum.Size = UDim2.new(1, 0, 0, 30)
levelNum.Position = UDim2.fromOffset(0, 34)
textStroke(levelNum)
local lvTag = UiKit.text(heart, "Lv", 13, C.white)
lvTag.Size = UDim2.new(1, 0, 0, 14)
lvTag.Position = UDim2.fromOffset(0, 22)
textStroke(lvTag, 2)
UiKit.float(heart, 3, 1.5, 2.4, 5)
local xpTrack = frame(top, C.white, UDim2.fromOffset(66, 12), 6, 2.5)
xpTrack.AnchorPoint = Vector2.new(0.5, 0)
xpTrack.Position = UDim2.new(0.5, 178, 0, 90)
xpTrack.Rotation = 6
xpTrack.ClipsDescendants = true
local xpFill = frame(xpTrack, C.hotPink, UDim2.fromScale(0, 1), 6)
UiKit.float(xpTrack, 3, 1.5, 2.4, 0)

-- Elmas (S5.1): coin'in altında küçük plaka; artınca "+N" uçar. Kombo (S5.5): Cash'in hemen altında küçük satır.
local gemTag = UiKit.surface(top, "ui_plate", UDim2.fromOffset(116, 36), C.lavender)
gemTag.AnchorPoint = Vector2.new(0.5, 0)
gemTag.Position = UDim2.new(0.5, -162, 0, 92)
gemTag.Rotation = -3
local gemIcon = UiKit.icon(gemTag, "diamond", 44)
gemIcon.AnchorPoint = Vector2.new(0.5, 0.5)
gemIcon.Position = UDim2.new(0, 6, 0.5, -2)
gemIcon.ZIndex = 3
local gemText = UiKit.text(gemTag, "0", 19)
gemText.Size = UDim2.new(1, -30, 1, -6)
gemText.Position = UDim2.fromOffset(26, 0)
UiKit.whiteText(gemText, 2)
local shownGems = 0
local comboLine = UiKit.text(top, "", 13, C.white)
comboLine.AnchorPoint = Vector2.new(0.5, 0)
comboLine.Position = UDim2.new(0.5, -20, 0, 124)
comboLine.Size = UDim2.fromOffset(220, 16)
comboLine.Visible = false
UiKit.whiteText(comboLine, 1.8)

-- Sol üst: müzik aç/kapat (ikonun kendisi düğme) -------------------------------------------------------------

local musicZone = UiKit.zone(root, "Muzik", Vector2.new(0, 0), UDim2.new(0, 12, 0, 6), Vector2.new(70, 70))
local musicButton = Instance.new("ImageButton")
musicButton.BackgroundTransparency = 1
musicButton.Image = Icons.music or ""
musicButton.Size = UDim2.fromScale(1, 1)
musicButton.Parent = musicZone
UiKit.float(musicButton, 2, 1.4, 1.1, 4)
musicButton.Activated:Connect(function()
	local on = Sfx.toggleMusic()
	musicButton.ImageColor3 = if on then C.white else Color3.fromRGB(150, 145, 160)
	musicButton.ImageTransparency = if on then 0 else 0.35
	UiKit.pop(musicButton, 0.8)
end)

-- Oynama süresi hediyesi (S5.6): müziğin sağında sayaçlı hediye; hazırken sallanır, tıklayınca alınır.
-- 30. dakikada AUTO kalıcı açılır (alt satır geri sayar).
local giftZone = UiKit.zone(root, "Hediye", Vector2.new(0, 0), UDim2.new(0, 90, 0, 6), Vector2.new(236, 74))
giftZone.Visible = false
local giftPlate = UiKit.surface(giftZone, "ui_plate", UDim2.fromOffset(196, 48), C.butter)
giftPlate.Position = UDim2.fromOffset(34, 6)
local giftButton = Instance.new("TextButton")
giftButton.AutoButtonColor = false
giftButton.Text = ""
giftButton.BackgroundTransparency = 1
giftButton.Size = UDim2.fromScale(1, 1)
giftButton.ZIndex = 6
giftButton.Parent = giftZone
local giftIcon = UiKit.icon(giftZone, "gift", 66)
giftIcon.AnchorPoint = Vector2.new(0.5, 0.5)
giftIcon.Position = UDim2.fromOffset(34, 30)
giftIcon.Rotation = -10
giftIcon.ZIndex = 4
local giftText = UiKit.text(giftPlate, "", 19)
giftText.Size = UDim2.new(1, -40, 1, -6)
giftText.Position = UDim2.fromOffset(34, 0)
giftText.ZIndex = 3
UiKit.whiteText(giftText, 2.2)
local giftSub = UiKit.text(giftZone, "", 13, C.white)
giftSub.Size = UDim2.fromOffset(190, 16)
giftSub.Position = UDim2.fromOffset(40, 56)
giftSub.TextXAlignment = Enum.TextXAlignment.Left
UiKit.whiteText(giftSub, 1.8)
giftSub.TextScaled = true
local giftSubLimit = Instance.new("UITextSizeConstraint")
giftSubLimit.MaxTextSize = 13
giftSubLimit.MinTextSize = 8
giftSubLimit.Parent = giftSub
local giftStep: number? = nil
local giftReady = false
giftButton.Activated:Connect(function()
	if giftReady and giftStep then
		actionRemote:FireServer({ kind = "claimPlaytime", step = giftStep })
		giftReady = false
		UiKit.pop(giftIcon, 1.4)
		Sfx.play("pop")
	else
		UiKit.pop(giftIcon, 0.85)
	end
end)

-- Rehber balonu (ilk oturum): konuşma balonu + hedefi gösteren zıplayan ok ----------------------------------

local guide = UiKit.zone(root, "Rehber", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 136), Vector2.new(560, 116))
guide.Visible = false
local guideCard = UiKit.surface(guide, "ui_card", UDim2.new(1, -60, 1, -6), C.white)
guideCard.Position = UDim2.fromOffset(60, 0)
local guideCat = UiKit.icon(guide, "catface", 100)
guideCat.AnchorPoint = Vector2.new(0.5, 0.5)
guideCat.Position = UDim2.fromOffset(52, 54)
guideCat.Rotation = -8
UiKit.float(guideCat, 3, 1.8, 0.2, 5)
local guideText = UiKit.text(guideCard, "", 19)
guideText.Size = UDim2.new(1, -140, 1, -20)
guideText.Position = UDim2.fromOffset(40, 6)
guideText.TextXAlignment = Enum.TextXAlignment.Left
local guideStep = UiKit.text(guideCard, "", 14, C.plumSoft)
guideStep.Size = UDim2.fromOffset(90, 20)
guideStep.AnchorPoint = Vector2.new(1, 0)
guideStep.Position = UDim2.new(1, -14, 0, 8)
local guideOk, guideOkHolder = UiKit.button(guideCard, "OK", C.mint, UDim2.fromOffset(90, 44), 18)
guideOkHolder.AnchorPoint = Vector2.new(1, 1)
guideOkHolder.Position = UDim2.new(1, -12, 1, -10)
local guideSkip = Instance.new("TextButton")
guideSkip.BackgroundTransparency = 1
guideSkip.Font = UiKit.FONT
guideSkip.Text = "Skip tips"
guideSkip.TextSize = 14
guideSkip.TextColor3 = C.plumSoft
guideSkip.AnchorPoint = Vector2.new(1, 1)
guideSkip.Position = UDim2.new(1, -12, 1, -12)
guideSkip.Size = UDim2.fromOffset(80, 20)
guideSkip.Parent = guideCard
local guideStepId: string? = nil
local tipId: string? = nil -- özellik ipucu (rehber bitince; FeatureTips)
local tipShownAt = 0
local tipClosed: { [string]: boolean } = {}
local function closeTip(hideAll: boolean)
	local id = tipId
	if id then
		tipClosed[id] = true
		actionRemote:FireServer(if hideAll then { kind = "hideTips" } else { kind = "tipSeen", id = id })
	end
	tipId = nil
	guide.Visible = false
end
guideOk.Activated:Connect(function()
	if tipId then
		closeTip(false)
	elseif guideStepId then
		actionRemote:FireServer({ kind = "tutorialAck", step = guideStepId })
	end
end)
guideSkip.Activated:Connect(function()
	if tipId then
		closeTip(true)
		return
	end
	actionRemote:FireServer({ kind = "tutorialSkip" })
	guide.Visible = false
end)
local pointer = Instance.new("ImageLabel")
pointer.Name = "RehberOk"
pointer.BackgroundTransparency = 1
pointer.Image = Icons.arrow_up or ""
pointer.Size = UDim2.fromOffset(56, 56)
pointer.AnchorPoint = Vector2.new(0.5, 1)
pointer.Rotation = 180
pointer.Visible = false
pointer.ZIndex = 20
pointer.Parent = root

-- Sağ üst: etkinlik afişi (Catnip Rain / Cat Party) ---------------------------------------------------------

-- Ekranda düşen ikonlar kaldırıldı (kullanıcı 2026-09-27); etkinlik yalnızca sağ üst afişte görünür.
local EVENT_INFO: { [string]: { name: string, icon: string, color: Color3 } } = {
	catnip_rain = { name = "Catnip Rain!", icon = "cloud", color = C.mint },
	cat_party = { name = "Cat Party!", icon = "gift", color = C.pink },
	lucky_hour = { name = "Lucky Hour!", icon = "star", color = C.butter }, -- S5.5 her saat :15–:25
}
-- Etkinlik kartı sağ sütunda, teklif kartının yerinde durur (üst köşede teklif kartıyla çakışıyordu);
-- etkinlik sürerken teklif kartı gizlenir. Sağ sütun kurulunca oraya taşınır.
local eventZone = Instance.new("Frame")
eventZone.Name = "Etkinlik"
eventZone.BackgroundTransparency = 1
eventZone.Position = UDim2.fromOffset(0, 26)
eventZone.Size = UDim2.fromOffset(262, 104)
eventZone.Visible = false
local eventCard = UiKit.surface(eventZone, "ui_card", UDim2.new(1, -20, 1, -8), C.mint)
eventCard.Position = UDim2.fromOffset(20, 4)
local eventIcon = UiKit.icon(eventZone, "cloud", 86)
eventIcon.AnchorPoint = Vector2.new(0.5, 0.5)
eventIcon.Position = UDim2.fromOffset(34, 44)
eventIcon.Rotation = -10
UiKit.float(eventIcon, 3, 2, 0.4, 6)
local eventTitle = UiKit.text(eventCard, "", 24)
eventTitle.Size = UDim2.new(1, -80, 0, 32)
eventTitle.Position = UDim2.fromOffset(66, 8)
UiKit.whiteText(eventTitle, 2.6)
local eventSub = UiKit.text(eventCard, "", 16)
eventSub.Size = UDim2.new(1, -80, 0, 24)
eventSub.Position = UDim2.fromOffset(66, 42)
UiKit.whiteText(eventSub, 2)

local eventShown: string? = nil

-- Bildirim (paranın altında) --------------------------------------------------------------------------

local toastZone = UiKit.zone(root, "Bildirim", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 80), Vector2.new(560, 50))
local toastPill = UiKit.surface(toastZone, "ui_plate", UDim2.fromOffset(420, 52), C.cream)
toastPill.AnchorPoint = Vector2.new(0.5, 0)
toastPill.Position = UDim2.fromScale(0.5, 0)
toastPill.Visible = false
local toastIcon = UiKit.icon(toastPill, "star", 40)
toastIcon.AnchorPoint = Vector2.new(0.5, 0.5)
toastIcon.Position = UDim2.new(0, 6, 0.5, 0)
toastIcon.Rotation = -12
local toastText = UiKit.text(toastPill, "", 21)
toastText.Size = UDim2.new(1, -48, 1, -10)
toastText.Position = UDim2.fromOffset(34, 0)
UiKit.whiteText(toastText, 2.2)
local toastShown: string? = nil
local localToast: { text: string, endsAt: number, color: Color3?, icon: string? }? = nil

local function flash(text: string, color: Color3?, icon: string?, seconds: number?)
	localToast = { text = text, endsAt = os.clock() + (seconds or 2.2), color = color, icon = icon }
end

-- S5.5 sunucu duyurusu (Mythic+ kedi, Legendary+ pet): sohbete sistem satırı, başkasınınsa bildirim
local announceRemote = remotes:WaitForChild("Duyuru") :: RemoteEvent
announceRemote.OnClientEvent:Connect(function(a)
	if type(a) ~= "table" or type(a.name) ~= "string" then
		return
	end
	local tier = Strings.tier(tostring(a.tier))
	local text
	if a.what == "pet" then
		text = Strings.get("announce_pet", { player = a.name, tier = tier, pet = Strings.get("pet_" .. tostring(a.id)) })
	else
		local cat = CatCatalog.get(a.id)
		text = Strings.get("announce_cat", { player = a.name, tier = tier, cat = if cat then Strings.catName(cat) else "?" })
	end
	local color = UiKit.TIER[tostring(a.tier)] or C.butter
	pcall(function()
		local channels = game:GetService("TextChatService"):FindFirstChild("TextChannels")
		local system = channels and channels:FindFirstChild("RBXSystem") :: TextChannel?
		if system then
			system:DisplaySystemMessage(('<font color="#%s">%s</font>'):format(color:ToHex(), text))
		end
	end)
	if a.name ~= (game:GetService("Players").LocalPlayer :: Player).DisplayName then
		flash(text, color, if a.what == "pet" then "petpaw" else "catface", 4)
	end
end)

-- Alt orta: kutu rafı, OPEN, AUTO ---------------------------------------------------------------------

local shelf = UiKit.zone(root, "KutuRafi", Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -8), Vector2.new(960, 176))

local guarantee = UiKit.surface(shelf, "ui_plate", UDim2.fromOffset(350, 38), C.butter)
guarantee.AnchorPoint = Vector2.new(0.5, 0)
guarantee.Position = UDim2.new(0, 310, 0, 2)
guarantee.Rotation = -1.5
guarantee.Visible = false
local guaranteeStar = UiKit.icon(guarantee, "star", 38)
guaranteeStar.AnchorPoint = Vector2.new(0.5, 0.5)
guaranteeStar.Position = UDim2.new(0, 4, 0.5, 0)
guaranteeStar.Rotation = -14
local guaranteeText = UiKit.text(guarantee, "", 17)
guaranteeText.Size = UDim2.new(1, -30, 1, 0)
guaranteeText.Position = UDim2.fromOffset(24, 0)
UiKit.float(guarantee, 2, 1.1, 0.5, 1)

type Slot = {
	id: string,
	root: Frame,
	hit: TextButton,
	icon: ImageLabel,
	cushion: Frame,
	cushionStroke: UIStroke,
	tag: Frame,
	price: TextLabel,
	coin: ImageLabel,
	lock: ImageLabel,
	gift: TextLabel,
	wishFill: Frame?,
	baseTilt: number,
}
local slots: { [string]: Slot } = {}
local SLOT_X = { 52, 152, 252, 352, 452, 560 }

for order, box in Boxes.BOXES do
	local r = Instance.new("Frame")
	r.Name = box.id
	r.BackgroundTransparency = 1
	r.AnchorPoint = Vector2.new(0.5, 0)
	r.Position = UDim2.fromOffset(SLOT_X[order] or order * 100, 36)
	r.Size = UDim2.fromOffset(100, 136)
	r.Parent = shelf
	local tilt = if order % 2 == 0 then 3 else -3
	local cushion = frame(r, BOX_COLOR[box.id] or C.cream, UDim2.fromOffset(78, 22), 11, 3)
	cushion.AnchorPoint = Vector2.new(0.5, 0.5)
	cushion.Position = UDim2.new(0.5, 0, 0, 92)
	cushion.BackgroundTransparency = 0.1
	local cushionStroke = cushion:FindFirstChildOfClass("UIStroke") :: UIStroke
	local icon = UiKit.icon(r, "box_" .. box.id, 84)
	icon.AnchorPoint = Vector2.new(0.5, 1)
	icon.Position = UDim2.new(0.5, 0, 0, 98)
	icon.Rotation = tilt
	UiKit.float(icon, 3, 1.4 + order * 0.13, order * 0.9, 3)
	local tag = frame(r, C.cream, UDim2.fromOffset(84, 24), 12, 2.5)
	tag.AnchorPoint = Vector2.new(0.5, 0)
	tag.Position = UDim2.new(0.5, 0, 0, 106)
	tag.Rotation = -tilt * 0.8
	local tagCoin = UiKit.icon(tag, "coin", 24)
	tagCoin.AnchorPoint = Vector2.new(0.5, 0.5)
	tagCoin.Position = UDim2.new(0, 6, 0.5, 0)
	local price = UiKit.text(tag, "", 15)
	price.Size = UDim2.new(1, -18, 1, 0)
	price.Position = UDim2.fromOffset(16, 0)
	price.TextWrapped = false
	local lock = UiKit.icon(r, "lock", 40)
	lock.AnchorPoint = Vector2.new(0.5, 0.5)
	lock.Position = UDim2.new(0.5, 26, 0, 74)
	lock.Rotation = 10
	lock.ZIndex = 3
	lock.Visible = false
	local gift = UiKit.text(r, "", 15, C.white)
	gift.BackgroundColor3 = C.hotPink
	gift.BackgroundTransparency = 0
	gift.AnchorPoint = Vector2.new(0.5, 0.5)
	gift.Position = UDim2.new(0.5, 32, 0, 18)
	gift.Size = UDim2.fromOffset(34, 24)
	gift.Rotation = 12
	gift.ZIndex = 4
	gift.Visible = false
	UiKit.corner(gift, 12)
	UiKit.stroke(gift, 2.5)
	local wishFill: Frame? = nil
	if box.wish then
		tagCoin.Image = ""
		local fill = frame(tag, C.gold, UDim2.fromScale(0, 1), 12)
		fill.BackgroundTransparency = 0.35
		fill.ZIndex = 1
		price.ZIndex = 2
		price.Size = UDim2.new(1, -8, 1, 0)
		price.Position = UDim2.fromOffset(4, 0)
		wishFill = fill
	end
	local hit = Instance.new("TextButton")
	hit.Name = "Sec"
	hit.BackgroundTransparency = 1
	hit.Text = ""
	hit.Size = UDim2.fromScale(1, 1)
	hit.ZIndex = 6
	hit.Parent = r
	slots[box.id] = {
		id = box.id,
		root = r,
		hit = hit,
		icon = icon,
		cushion = cushion,
		cushionStroke = cushionStroke,
		tag = tag,
		price = price,
		coin = tagCoin,
		lock = lock,
		gift = gift,
		wishFill = wishFill,
		baseTilt = tilt,
	}
end

-- OPEN: ayrı, kocaman, hafif eğik
local openButton, openHolder = UiKit.button(shelf, "", C.hotPink, UDim2.fromOffset(196, 100))
openHolder.Position = UDim2.fromOffset(648, 52)
openHolder.Rotation = -2
UiKit.corner(openHolder, 30)
UiKit.corner(openButton, 30)
local openGradient = Instance.new("UIGradient")
openGradient.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(235, 225, 235))
openGradient.Rotation = 90
openGradient.Parent = openButton
local openPaw = UiKit.icon(openButton, "paw", 56)
openPaw.AnchorPoint = Vector2.new(0.5, 0.5)
openPaw.Position = UDim2.fromOffset(40, 44)
openPaw.Rotation = -14
local openTitle = UiKit.text(openButton, "OPEN", 38, C.white)
openTitle.Size = UDim2.new(1, -70, 0, 46)
openTitle.Position = UDim2.fromOffset(66, 12)
textStroke(openTitle, 3)
local openSub = UiKit.text(openButton, "", 15, C.white)
openSub.Size = UDim2.new(1, -74, 0, 20)
openSub.Position = UDim2.fromOffset(68, 56)
textStroke(openSub, 2)
local spotsRow = Instance.new("Frame")
spotsRow.BackgroundTransparency = 1
spotsRow.Position = UDim2.new(0, 60, 1, -20)
spotsRow.Size = UDim2.new(1, -60, 0, 12)
spotsRow.Parent = openButton
local spotsList = Instance.new("UIListLayout")
spotsList.FillDirection = Enum.FillDirection.Horizontal
spotsList.HorizontalAlignment = Enum.HorizontalAlignment.Center
spotsList.Padding = UDim.new(0, 6)
spotsList.Parent = spotsRow
local spotDots: { Frame } = {}
for i = 1, Boxes.MAX_SPOTS do
	local d = frame(spotsRow, C.white, UDim2.fromOffset(12, 12), 6, 2)
	d.LayoutOrder = i
	d.Visible = false
	spotDots[i] = d
end
-- Bekleme katmanı: düğmeyle aynı yuvarlak şekil, tam boy; ilerleme saydamlık geçişiyle (keskin kenar).
-- Döndürülmüş düğmede ClipsDescendants çalışmaz, bu yüzden kırpmaya güvenilmez.
local cooldown = frame(openButton, C.plum, UDim2.fromScale(1, 1), 30)
cooldown.Name = "Bekleme"
cooldown.BackgroundTransparency = 0.55
cooldown.ZIndex = 0
cooldown.Visible = false
local cooldownMask = Instance.new("UIGradient")
cooldownMask.Parent = cooldown
local lastCooldown = -1
local function setCooldown(fraction: number)
	if fraction <= 0.002 then
		cooldown.Visible = false
		lastCooldown = -1
		return
	end
	cooldown.Visible = true
	local f = math.clamp(fraction, 0.002, 0.996)
	if math.abs(f - lastCooldown) < 0.004 then
		return -- küçük değişimde yeni NumberSequence kurma
	end
	lastCooldown = f
	cooldownMask.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(f, 0),
		NumberSequenceKeypoint.new(f + 0.002, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
end

-- AUTO: yuvarlak çıkartma
-- AUTO: ikonun kendisi düğme (çerçeve yok)
local autoHolder = Instance.new("Frame")
autoHolder.Name = "Otomatik"
autoHolder.BackgroundTransparency = 1
autoHolder.Position = UDim2.fromOffset(858, 36)
autoHolder.Size = UDim2.fromOffset(100, 100)
autoHolder.Parent = shelf
local autoButton = Instance.new("ImageButton")
autoButton.Name = "Dugme"
autoButton.BackgroundTransparency = 1
autoButton.Image = Icons.auto or ""
autoButton.ScaleType = Enum.ScaleType.Fit
autoButton.AnchorPoint = Vector2.new(0.5, 0.5)
autoButton.Position = UDim2.fromScale(0.5, 0.5)
autoButton.Size = UDim2.fromScale(1, 1)
autoButton.Parent = autoHolder
local autoIcon = autoButton
local autoLock = UiKit.icon(autoHolder, "lock", 38)
autoLock.AnchorPoint = Vector2.new(0.5, 0.5)
autoLock.Position = UDim2.new(1, -6, 0, 8)
autoLock.Rotation = 14
autoLock.ZIndex = 4
local autoTag = UiKit.surface(shelf, "ui_plate", UDim2.fromOffset(96, 32), C.mint)
autoTag.AnchorPoint = Vector2.new(0.5, 0)
autoTag.Position = UDim2.fromOffset(906, 138)
autoTag.Rotation = -3
local autoText = UiKit.text(autoTag, "AUTO", 15)
UiKit.float(autoHolder, 2.5, 1.2, 3.1, 2)

-- Sağ: Starter Paws teklifi (parlayan çıkartma) ve görev kâğıdı -------------------------------------------

-- Alttan, kutu rafının hemen üstüne sabitlenir: rafla hiçbir ekranda çakışmaz (raf 176 + 8 + 12 boşluk).
local right = UiKit.zone(root, "SagSutun", Vector2.new(1, 1), UDim2.new(1, -14, 1, -196), Vector2.new(262, 400))

local offerRoot = Instance.new("Frame")
offerRoot.Name = "Teklif"
offerRoot.BackgroundTransparency = 1
offerRoot.Size = UDim2.fromOffset(262, 150)
offerRoot.Visible = false
offerRoot.Parent = right
local offerBg = UiKit.surface(offerRoot, "ui_card", UDim2.fromOffset(236, 112), C.butter)
offerBg.Position = UDim2.fromOffset(18, 18)
offerBg.ZIndex = 1
local offer = Instance.new("TextButton")
offer.AutoButtonColor = false
offer.Text = ""
offer.BackgroundTransparency = 1
offer.Position = UDim2.fromOffset(18, 18)
offer.Size = UDim2.fromOffset(236, 104)
offer.ZIndex = 2
offer.Parent = offerRoot
local offerTitle = UiKit.text(offer, "Starter Paws", 25)
UiKit.whiteText(offerTitle, 2.6)
offerTitle.ZIndex = 3
offerTitle.Size = UDim2.new(1, -60, 0, 30)
offerTitle.Position = UDim2.fromOffset(54, 10)
local offerSub = UiKit.text(offer, "AUTO + Scarf Kitten + Luck", 14, C.plumSoft)
offerSub.ZIndex = 3
offerSub.Size = UDim2.new(1, -60, 0, 36)
offerSub.Position = UDim2.fromOffset(54, 40)
local offerIcon = UiKit.icon(offerRoot, "gift", 84)
offerIcon.AnchorPoint = Vector2.new(0.5, 0.5)
offerIcon.Position = UDim2.fromOffset(40, 44)
offerIcon.Rotation = -12
offerIcon.ZIndex = 4
UiKit.float(offerIcon, 4, 2.1, 0.3, 8)
local timerTag = UiKit.surface(offerRoot, "ui_plate", UDim2.fromOffset(146, 40), C.hotPink)
timerTag.AnchorPoint = Vector2.new(1, 0)
timerTag.Position = UDim2.fromOffset(250, 110)
timerTag.Rotation = -4
timerTag.ZIndex = 5
local offerTimer = UiKit.text(timerTag, "", 17, C.white)
offerTimer.ZIndex = 6
textStroke(offerTimer, 2)
local limited = UiKit.surface(offerRoot, "ui_plate", UDim2.fromOffset(92, 32), C.white)
limited.AnchorPoint = Vector2.new(0.5, 0.5)
limited.Position = UDim2.fromOffset(222, 22)
limited.Rotation = 14
limited.ZIndex = 5
local limitedText = UiKit.text(limited, "LIMITED", 14, C.hotPink)
limitedText.ZIndex = 6
UiKit.float(offerRoot, 2, 1.0, 1.9, 0)

eventZone.Parent = right

local quest = Instance.new("Frame")
quest.Name = "Gorevler"
quest.BackgroundTransparency = 1
quest.Position = UDim2.fromOffset(0, 150)
quest.Size = UDim2.fromOffset(262, 250)
quest.Parent = right
local paper = UiKit.surface(quest, "ui_card", UDim2.fromOffset(240, 60), Color3.fromRGB(255, 246, 226))
paper.Position = UDim2.fromOffset(16, 24)
paper.AutomaticSize = Enum.AutomaticSize.Y
paper.ZIndex = 2
UiKit.pad(paper, 12, 10)
local paperList = Instance.new("UIListLayout")
paperList.Padding = UDim.new(0, 6)
paperList.SortOrder = Enum.SortOrder.LayoutOrder
paperList.Parent = paper
local questHead = UiKit.text(paper, "Quests", 24)
UiKit.whiteText(questHead, 2.4)
questHead.ZIndex = 3
questHead.Size = UDim2.new(1, 0, 0, 26)
questHead.TextXAlignment = Enum.TextXAlignment.Left
questHead.LayoutOrder = 0
local headPad = Instance.new("UIPadding")
headPad.PaddingLeft = UDim.new(0, 40)
headPad.Parent = questHead
local scrollIcon = UiKit.icon(quest, "scroll", 64)
scrollIcon.AnchorPoint = Vector2.new(0.5, 0.5)
scrollIcon.Position = UDim2.fromOffset(30, 34)
scrollIcon.Rotation = -12
scrollIcon.ZIndex = 5
UiKit.float(scrollIcon, 2.5, 1.6, 0.8, 5)

-- Hedef çubukları (S5.5 HudModel.goals): görevlerin altında "Next up", en yakın 3 hedef; sunucu hedefi ve Claim.
type GoalRow = { frame: Frame, text: TextLabel, fill: Frame, track: GuiObject, claim: TextButton, claimHolder: Frame, tier: number? }
local goalRows: { GoalRow } = {}
local goalHead = UiKit.text(paper, "Next up", 18)
goalHead.ZIndex = 3
goalHead.Size = UDim2.new(1, 0, 0, 20)
goalHead.TextXAlignment = Enum.TextXAlignment.Left
goalHead.LayoutOrder = 10
UiKit.whiteText(goalHead, 2)
local serverClaimed: { [string]: boolean } = {}
for i = 1, 4 do
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.new(1, 0, 0, 34)
	f.LayoutOrder = 10 + i
	f.Visible = false
	f.ZIndex = 3
	f.Parent = paper
	local t = UiKit.text(f, "", 13, C.plum)
	t.ZIndex = 3
	t.Size = UDim2.new(1, -4, 0, 18)
	t.TextScaled = true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 14
	limit.MinTextSize = 11
	limit.Parent = t
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextTruncate = Enum.TextTruncate.AtEnd
	local track = frame(f, C.white, UDim2.new(1, -70, 0, 10), 5, 2)
	track.Position = UDim2.fromOffset(0, 21)
	track.ZIndex = 3
	local fill = frame(track, C.butter, UDim2.fromScale(0, 1), 4)
	fill.ZIndex = 3
	local claim, claimHolder = UiKit.button(f, "Claim!", C.mint, UDim2.fromOffset(62, 28), 14)
	claimHolder.AnchorPoint = Vector2.new(1, 0)
	claimHolder.Position = UDim2.new(1, 0, 0, 4)
	claimHolder.Visible = false
	local row: GoalRow = { frame = f, text = t, fill = fill, track = track, claim = claim, claimHolder = claimHolder, tier = nil }
	claim.Activated:Connect(function()
		if row.tier then
			actionRemote:FireServer({ kind = "claimServerGift", tier = row.tier })
			serverClaimed[tostring(math.floor(os.time() / 3600)) .. ":" .. row.tier] = true
			claimHolder.Visible = false
		end
	end)
	goalRows[i] = row
end

type QuestRow = {
	frame: Frame,
	text: TextLabel,
	fill: Frame,
	count: TextLabel,
	claim: TextButton,
	claimHolder: Frame,
	key: string?,
}
local questRows: { QuestRow } = {}
for i = 1, 3 do
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.new(1, 0, 0, 50)
	f.LayoutOrder = i
	f.Visible = false
	f.ZIndex = 3
	f.Parent = paper
	local bullet = UiKit.icon(f, "paw", 20)
	bullet.Position = UDim2.fromOffset(-2, 1)
	bullet.ZIndex = 3
	-- görev yazısı en çok iki satır (kesilmez), sığmazsa küçülür
	local t = UiKit.text(f, "", 14)
	t.ZIndex = 3
	t.Size = UDim2.new(1, -84, 0, 32)
	t.Position = UDim2.fromOffset(20, 0)
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextYAlignment = Enum.TextYAlignment.Center
	t.TextWrapped = true
	t.TextScaled = true
	local fit = Instance.new("UITextSizeConstraint")
	fit.MaxTextSize = 14
	fit.MinTextSize = 10
	fit.Parent = t
	local track = frame(f, C.white, UDim2.new(1, -84, 0, 16), 8, 2)
	track.Position = UDim2.fromOffset(20, 33)
	track.ZIndex = 3
	local fill = frame(track, C.mint, UDim2.fromScale(0, 1), 8)
	fill.ZIndex = 3
	local count = UiKit.text(track, "", 12, C.plum)
	count.Size = UDim2.fromScale(1, 1)
	count.ZIndex = 4
	local claim, claimHolder = UiKit.button(f, "Claim", C.mint, UDim2.fromOffset(62, 40), 16)
	claimHolder.AnchorPoint = Vector2.new(1, 0.5)
	claimHolder.Position = UDim2.new(1, 0, 0.5, 0)
	claimHolder.Rotation = if i % 2 == 0 then 4 else -4
	claimHolder.ZIndex = 3
	claim.ZIndex = 3
	questRows[i] = {
		frame = f,
		text = t,
		fill = fill,
		count = count,
		claim = claim,
		claimHolder = claimHolder,
		key = nil,
	}
end

-- Sol menü: günlük ödül ----------------------------------------------------------------------------------

local dailyButton, dailyHolder = UiKit.menuButton("Daily", "gift", C.pink, 20)
local dailyDot = UiKit.text(dailyHolder, "!", 18, C.white)
dailyDot.BackgroundColor3 = C.hotPink
dailyDot.BackgroundTransparency = 0
dailyDot.AnchorPoint = Vector2.new(0.5, 0.5)
dailyDot.Position = UDim2.new(1, -6, 0, 8)
dailyDot.Size = UDim2.fromOffset(26, 26)
dailyDot.ZIndex = 5
dailyDot.Visible = false
UiKit.corner(dailyDot, 13)
UiKit.stroke(dailyDot, 2.5)

-- Sol menü düğmesine "!" rozeti (Panels düğmeleri sonradan kurar: her güncellemede adıyla bulunur)
local function menuDot(name: string, on: boolean)
	local menu = UiKit.root():FindFirstChild("SolMenu", true)
	local slot = menu and menu:FindFirstChild(name, true)
	if not slot or not slot:IsA("GuiObject") then
		return
	end
	local dot = slot:FindFirstChild("Rozet") :: TextLabel?
	if not dot and on then
		local d = UiKit.text(slot, "!", 18, C.white)
		d.Name = "Rozet"
		d.BackgroundColor3 = C.hotPink
		d.BackgroundTransparency = 0
		d.AnchorPoint = Vector2.new(0.5, 0.5)
		d.Position = UDim2.new(1, -6, 0, 8)
		d.Size = UDim2.fromOffset(26, 26)
		d.ZIndex = 5
		UiKit.corner(d, 13)
		UiKit.stroke(d, 2.5)
		dot = d
	end
	if dot then
		dot.Visible = on
	end
end

-- Orta: kutu açılış kartı (kulaklı kart, içinde oyundaki kedinin aynısı) ---------------------------------

-- Kutu açılışı: HatchReveal (ekranda, Pet Simulator tarzı; kart yok)

-- Orta panel: çevrimdışı kazanç ------------------------------------------------------------------------

local offlinePanel, offlineBody =
	UiKit.panel("Cevrimdisi", "Welcome back!", Vector2.new(460, 300), nil, "catface", C.mint)
local offlineCoin = UiKit.icon(offlineBody, "coin", 90)
offlineCoin.AnchorPoint = Vector2.new(0.5, 0)
offlineCoin.Position = UDim2.new(0.5, -130, 0, 0)
offlineCoin.Rotation = -10
local offlineText = UiKit.text(offlineBody, "", 22)
offlineText.Size = UDim2.new(1, -110, 0, 100)
offlineText.Position = UDim2.fromOffset(110, 0)
local collect, collectHolder = UiKit.button(offlineBody, "Collect", C.mint, UDim2.new(1, -20, 0, 72), 30)
collectHolder.Position = UDim2.new(0, 10, 1, -76)
collectHolder.Rotation = -1.5
local offlineShownFor: number? = nil
collect.Activated:Connect(function()
	actionRemote:FireServer({ kind = "claimOffline" })
	UiKit.closePanel(offlinePanel)
end)

-- Eylemler -------------------------------------------------------------------------------------------

local function available(h: { [string]: any }): (number, number, number)
	local lure = h.lure or { time = 4, spots = 1, opens = {} }
	local t = now()
	local busy = 0
	local soonest = math.huge
	for _, list in { lure.opens or {}, pendingOpens } do
		for _, o in list do
			if o > t - lure.time then
				busy += 1
				soonest = math.min(soonest, o + lure.time)
			end
		end
	end
	return lure.spots - busy, lure.spots, if soonest == math.huge then 0 else soonest - t
end

local function boxCard(id: string): { [string]: any }?
	local h = hud
	if not h then
		return nil
	end
	for _, b in h.boxes do
		if b.id == id then
			return b
		end
	end
	return nil
end

local function openSelected()
	local h = hud
	if not h then
		return
	end
	local card = boxCard(selected)
	if not card then
		return
	end
	if card.wish then
		if card.ready then
			actionRemote:FireServer({ kind = "openBox", box = selected })
		else
			flash("Collect more Star Treats first!", C.butter, "star")
		end
		return
	end
	if card.locked then
		flash(card.lockText or "Locked!", C.lavender, "lock")
		return
	end
	local free, _, wait = available(h)
	if free <= 0 then
		flash(("Luring a cat... %.1fs"):format(wait), C.baby, "paw")
		return
	end
	if not card.affordable then
		flash(REASON_TEXT.not_enough_cash, C.pink, "coin")
		return
	end
	if (card.gifts or 0) == 0 and (h.boxesOpened or 0) > 0 then
		table.insert(pendingOpens, now())
	end
	UiKit.pop(openHolder, 0.92)
	actionRemote:FireServer({ kind = "openBox", box = selected })
end

openButton.Activated:Connect(openSelected)
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.ButtonX then
		openSelected()
	end
end)

for id, slot in slots do
	slot.hit.Activated:Connect(function()
		selected = id
		UiKit.pop(slot.icon, 0.8)
		local h = hud
		if h and h.auto and not (Boxes.box(id) :: any).wish then
			autoRemote:FireServer(true, id)
		end
	end)
end

autoButton.Activated:Connect(function()
	local h = hud
	if not h then
		return
	end
	if not h.autoOwned then
		local pt = h.playtime
		if type(pt) == "table" and type(pt.autoText) == "string" then
			flash(pt.autoText .. " (or get Starter Paws)", C.butter, "gift", 3)
		else
			flash("AUTO comes with Starter Paws!", C.butter, "gift")
		end
		buyRemote:FireServer("starter_paws")
		return
	end
	local box = if (Boxes.box(selected) :: any).wish then "basic" else selected
	autoRemote:FireServer(not h.auto, box)
end)

offer.Activated:Connect(function()
	buyRemote:FireServer("starter_paws")
end)

dailyButton.Activated:Connect(function()
	local h = hud
	if h and h.daily and h.daily.canClaim then
		actionRemote:FireServer({ kind = "claimDaily" })
	else
		flash("Come back tomorrow for more gifts!", C.pink, "gift")
	end
end)

for _, r in questRows do
	r.claim.Activated:Connect(function()
		if r.key then
			local set, index = string.match(r.key, "^(%a+):(%d+)$")
			if set and index then
				actionRemote:FireServer({ kind = "claimQuest", set = set, index = tonumber(index) })
			end
		end
	end)
end

-- Sunucudan gelenler ----------------------------------------------------------------------------------

local function applyHud(h: { [string]: any })
	pendingOpens = {}
	hud = h
	hudAt = os.clock()
	if shownCash == 0 or math.abs(h.cash - shownCash) > h.cash * 0.5 then
		shownCash = h.cash
	end
	rateText.Text = h.rateText
	levelNum.Text = tostring(h.level or 1)
	xpFill.Size = UDim2.fromScale(h.xpFrac or 0, 1)
	for _, b in h.boxes do
		local slot = slots[b.id]
		if slot then
			if b.wish then
				slot.price.Text = ("%d/%d"):format(math.floor((b.progress or 0) * 50 + 0.5), 50)
				if b.progressText then
					local have, need = string.match(b.progressText, "^(%d+)/(%d+)")
					if have and need then
						slot.price.Text = have .. "/" .. need
					end
				end
				if slot.wishFill then
					(slot.wishFill :: Frame).Size = UDim2.fromScale(b.progress or 0, 1)
				end
				slot.lock.Visible = false
				slot.icon.ImageColor3 = if b.ready then C.white else Color3.fromRGB(235, 230, 240)
			else
				local free = (b.gifts or 0) > 0
				slot.price.Text = if free then "FREE" else b.priceText
				slot.coin.Visible = not free
				slot.lock.Visible = b.locked == true
				slot.icon.ImageColor3 = if b.locked then Color3.fromRGB(170, 165, 180) else C.white
				slot.price.TextColor3 = if b.affordable then C.plum else Color3.fromRGB(215, 90, 115)
			end
			slot.gift.Visible = (b.gifts or 0) > 0
			slot.gift.Text = "x" .. tostring(b.gifts or 0)
		end
	end
	if h.nextGuarantee then
		guarantee.Visible = true
		guaranteeText.Text = h.nextGuarantee.text
	else
		guarantee.Visible = false
	end
	autoLock.Visible = not h.autoOwned
	if not h.autoOwned then
		autoButton.ImageColor3 = Color3.fromRGB(185, 180, 192)
		autoText.Text = "AUTO"
	elseif h.auto then
		autoButton.ImageColor3 = C.white
		autoText.Text = "ON: " .. shortBox(h.autoBox or "basic")
	else
		autoButton.ImageColor3 = Color3.fromRGB(230, 226, 234)
		autoText.Text = "AUTO OFF"
	end
	offerRoot.Visible = h.starterOffer ~= nil and not eventZone.Visible
	quest.Position = UDim2.fromOffset(0, if offerRoot.Visible then 150 else 150)
	local shown = 0
	for _, q in h.quests or {} do
		if not q.claimed and shown < #questRows then
			shown += 1
			local r = questRows[shown]
			r.frame.Visible = true
			r.text.Text = q.text
			r.fill.Size = UDim2.fromScale(math.clamp(q.progress / math.max(1, q.target), 0, 1), 1)
			r.count.Text = ("%s / %s"):format(
				money(math.min(q.progress, q.target)),
				money(q.target)
			)
			r.claimHolder.Visible = q.ready == true
			r.key = q.set .. ":" .. tostring(q.index)
		end
	end
	for i = shown + 1, #questRows do
		questRows[i].frame.Visible = false
		questRows[i].key = nil
	end
	-- hedefler: en yakın 2 (sunucu hedefi ayrı satır)
	local goalShown = 0
	local SERVER_GOALS = { 500, 2000, 5000 }
	local sb = h.serverBoxes or 0
	local serverTier, serverTarget = nil, nil
	for tier, target in SERVER_GOALS do
		if not serverClaimed[tostring(math.floor(os.time() / 3600)) .. ":" .. tier] then
			serverTier, serverTarget = tier, target
			break
		end
	end
	for _, g in h.goals or {} do
		if goalShown >= 2 then
			break
		end
		if g.id ~= "combo" and not string.find(g.id, "^pity_") or (g.left and g.left < 60) then
			goalShown += 1
			local r = goalRows[goalShown]
			r.frame.Visible = true
			r.text.Text = g.text
			r.tier = nil
			r.claimHolder.Visible = false
			r.track.Visible = g.total ~= nil
			r.frame.Size = UDim2.new(1, 0, 0, if g.total then 32 else 20)
			r.text.Size = UDim2.new(1, -4, 0, 18)
			if g.total then
				r.fill.Size = UDim2.fromScale(math.clamp(1 - (g.left or 0) / math.max(1, g.total), 0, 1), 1)
			end
			r.fill.BackgroundColor3 = if g.active then C.butter else C.mint
		end
	end
	if serverTier and serverTarget then
		goalShown += 1
		local r = goalRows[goalShown]
		r.frame.Visible = true
		r.text.Text = ("Server goal: %d/%d boxes"):format(math.min(sb, serverTarget), serverTarget)
		r.track.Visible = true
		r.frame.Size = UDim2.new(1, 0, 0, 32)
		r.text.Size = UDim2.new(1, if sb >= serverTarget then -70 else -4, 0, 18)
		r.fill.Size = UDim2.fromScale(math.clamp(sb / serverTarget, 0, 1), 1)
		r.fill.BackgroundColor3 = C.lavender
		r.tier = serverTier
		r.claimHolder.Visible = sb >= serverTarget
	end
	for i = goalShown + 1, #goalRows do
		goalRows[i].frame.Visible = false
	end
	goalHead.Visible = goalShown > 0
	quest.Visible = shown > 0 or goalShown > 0
	-- elmas ve kombo
	if type(h.diamonds) == "number" and h.diamonds ~= shownGems then
		if h.diamonds > shownGems and shownGems > 0 then
			UiKit.pop(gemTag, 1.25)
			Sfx.playPitch("chime", 1.6, 0.25)
		end
		shownGems = h.diamonds
		gemText.Text = money(h.diamonds)
	end
	-- oynama hediyesi
	local pt = h.playtime
	giftZone.Visible = type(pt) == "table" and pt.step ~= nil
	if giftZone.Visible then
		giftStep = pt.step
		local ready = pt.ready == true
		if ready and not giftReady then
			UiKit.pop(giftPlate, 1.2)
			Sfx.playPitch("chime", 1.3, 0.35)
		end
		giftReady = ready
		giftPlate.ImageColor3 = if ready then C.mint else C.butter
		giftText.Text = if ready
			then (if (pt.readyCount or 1) > 1 then ("Claim %d gifts!"):format(pt.readyCount) else "Claim gift!")
			else ("Gift in %d:%02d"):format(math.floor((pt.secondsLeft or 0) / 60), math.floor((pt.secondsLeft or 0) % 60))
		giftSub.Text = if pt.autoText then pt.autoText else ""
		giftSub.Visible = pt.autoText ~= nil
	end
	comboLine.Visible = type(h.comboText) == "string"
	if comboLine.Visible then
		comboLine.Text = h.comboText
	end
	local tut = h.tutorial
	if tut then
		guideStepId = tut.id
		tipId = nil
		guideText.Text = tut.text
		guideStep.Text = ("Tip %d/%d"):format(tut.index or 1, tut.total or 1)
		local ack = tut.id == "index"
		guideOkHolder.Visible = ack
		guideSkip.Visible = not ack
		guideSkip.Text = "Skip tips"
		guideOk.Text = "OK"
		guideSkip.Position = UDim2.new(1, -12, 1, -12)
	else
		guideStepId = nil
		local tip = h.tip
		if tip and not tipClosed[tip.id] then
			if tipId ~= tip.id then
				tipShownAt = os.clock()
			end
			tipId = tip.id
			guideText.Text = tip.text
			guideStep.Text = "New!"
			guideOk.Text = "Got it"
			guideOkHolder.Visible = true
			guideSkip.Visible = true
			guideSkip.Text = "Hide tips"
			guideSkip.Position = UDim2.new(1, -110, 1, -12)
		else
			tipId = nil
		end
	end
	local ready = h.daily and h.daily.canClaim == true
	dailyDot.Visible = ready
	-- sol menü rozetleri: alınabilir yükseltme, kafe basamağı hazır
	menuDot("Upgrades", h.upgradeReady == true)
	menuDot("My Café", h.tier ~= nil and h.tier.canUpgrade == true)
	dailyButton.BackgroundColor3 = if ready then C.butter else C.pink
	if h.offline and h.offline > 0 and offlineShownFor ~= h.offline and not UiKit.isPanelOpen() then
		offlineShownFor = h.offline
		offlineText.Text = ("While you were away, your cats earned %s coins!"):format(money(h.offline))
		UiKit.openPanel(offlinePanel)
	end
end

hudRemote.OnClientEvent:Connect(function(h)
	if type(h) == "table" then
		applyHud(h)
	end
end)

resultRemote.OnClientEvent:Connect(function(r)
	if type(r) ~= "table" then
		return
	end
	if not r.ok then
		if r.reason and r.reason ~= "cooldown" then
			flash(REASON_TEXT[r.reason] or "Can't do that right now.", C.pink, "catface")
		end
		if r.reason == "storage_full" then
			UiKit.signal("DepoDolu"):Fire() -- Panels: My Cats satış seçimiyle açılır
		end
		pendingOpens = {}
		return
	end
	local events = r.events or {}
	Toasts.pushAll(toastQueue, events)
	for _, e in events do
		if e.kind == "box_opened" then
			local h = hud
			local auto = h ~= nil and h.auto == true
			local notable = e.newSpecies or (e.tier ~= "Common" and e.tier ~= "Uncommon")
			if Cutscene.wants(e) then
				Cutscene.rareReveal(e) -- Legendary+ / Şanslı Pati: 3B sinematik (Sol's RNG tarzı)
			elseif (not auto or notable) and not UiKit.isPanelOpen() then
				HatchReveal.play(e)
			else
				Sfx.play("pop", 0.2)
			end
			local slot = slots[e.box]
			if slot then
				UiKit.pop(slot.icon, 1.25)
			end
		elseif e.kind == "playtime_claimed" and not e.autoUnlocked then
			-- S5.6 oynama hediyesi: içerik bildirimi (AUTO açılışı Juice'ta tam ekran)
			local parts = {}
			for boxId, count in (if type(e.boxes) == "table" then e.boxes else {}) :: { [string]: number } do
				table.insert(parts, ("+%d %s box"):format(count, boxId:sub(1, 1):upper() .. boxId:sub(2)))
			end
			if type(e.diamonds) == "number" and e.diamonds > 0 then
				table.insert(parts, ("+%d diamonds"):format(e.diamonds))
			end
			flash(if #parts > 0 then "Gift: " .. table.concat(parts, ", ") else "Gift claimed!", C.mint, "gift", 3)
			Sfx.play("yay")
		elseif e.kind == "tip" or e.kind == "offline_claimed" then
			Sfx.play("coin", 0.15)
			if e.kind == "tip" then
				flash(("+%s tip!"):format(money(e.amount or 0)), C.butter, "coin")
			end
		elseif e.kind == "customer_served" then
			Sfx.play("pop", 0.2)
		elseif e.kind == "level_up" or e.kind == "quest_complete" or e.kind == "tier_up" then
			Sfx.play("yay")
		end
		if e.kind == "daily_claimed" then
			flash(("Daily gift claimed! Day %d"):format(e.day or 1), C.butter, "gift")
		elseif e.kind == "offline_claimed" then
			flash(("+%s coins collected!"):format(money(e.amount or 0)), C.mint, "coin")
			UiKit.pop(cashBody, 1.15)
		elseif e.kind == "quest_complete" then
			flash("Quest complete!", C.mint, "scroll")
		elseif e.kind == "product_used" then
			flash("Thank you!", C.pink, "heart")
		end
	end
end)

-- Kare döngüsü ----------------------------------------------------------------------------------------

local TOAST_ICON: { [string]: string } = { level = "heart", badge = "star", tier_up = "catface", tip = "coin" }

RunService.RenderStepped:Connect(function(dt)
	local h = hud
	local clock = os.clock()
	-- panel açıkken raf ve sağ sütun gizli (panel başka yoldan kapansa da doğru kalsın)
	local panelOpen = UiKit.isPanelOpen() or UiKit.isBuilding()
	if shelf.Visible == panelOpen then
		shelf.Visible = not panelOpen
		right.Visible = not panelOpen
	end
	if h then
		local target = h.cash + (h.rate or 0) * math.min(clock - hudAt, 1.5)
		shownCash += (target - shownCash) * math.min(1, dt * 10)
		local cashString = money(math.floor(shownCash + 0.5))
		if cashText.Text ~= cashString then
			cashText.Text = cashString
		end
		local free, spots, wait = available(h)
		local lureTime = if h.lure then h.lure.time else 4
		setCooldown(if free <= 0 then math.clamp(wait / lureTime, 0, 1) else 0)
		for i, d in spotDots do
			d.Visible = spots > 1 and i <= spots
			d.BackgroundColor3 = if i <= free then C.white else C.plumSoft
		end
		local card = boxCard(selected)
		if card then
			if card.wish then
				openSub.Text = if card.ready then "Make a Wish!" else "Wish Box"
			elseif card.locked then
				openSub.Text = card.lockText or "Locked"
			else
				openSub.Text = shortBox(card.id) .. " • " .. card.luckText
			end
			local canOpen = (card.wish and card.ready)
				or (not card.wish and not card.locked and card.affordable and free > 0)
			openButton.BackgroundColor3 = if canOpen then C.hotPink else Color3.fromRGB(232, 178, 198)
		end
		-- seçili kutu: büyük, parlayan yastık
		for id, slot in slots do
			local isSel = id == selected
			local size = if isSel then 100 else 80
			slot.icon.Size = slot.icon.Size:Lerp(UDim2.fromOffset(size, size), math.min(1, dt * 12))
			slot.cushionStroke.Color = if isSel then C.hotPink else C.plum
			slot.cushionStroke.Thickness = if isSel then 3 + 1.5 * (0.5 + 0.5 * math.sin(clock * 5)) else 3
			slot.cushion.Size = UDim2.fromOffset(if isSel then 92 else 74, if isSel then 26 else 20)
		end
		if h.auto then
			autoIcon.Rotation -= dt * 90
		else
			autoIcon.Rotation = 0
		end
		if h.starterOffer then
			local left = math.max(0, h.starterOffer.secondsLeft - (clock - hudAt))
			offerTimer.Text = ("%02d:%02d:%02d"):format(left // 3600, (left % 3600) // 60, math.floor(left % 60))
			local pulse = 0.5 + 0.5 * math.sin(clock * 4)
			offerBg.ImageColor3 = C.butter:Lerp(C.pink, pulse * 0.6)
		end
		-- rehber: panel ve açılış yokken; ok hedefin üstünde zıplar
		local tut = h.tutorial
		local quiet = not panelOpen and not HatchReveal.isPlaying() and not Cutscene.isPlaying()
		if tipId and clock - tipShownAt > 12 then
			closeTip(false) -- ipucu kendiliğinden kapanır (bir daha gösterilmez)
		end
		local showGuide = (tut ~= nil or tipId ~= nil) and quiet
		guide.Visible = showGuide
		local target: GuiObject? = nil
		local want = if tut then tut.target elseif tipId and h.tip then h.tip.target else nil
		if showGuide and want then
			if want == "box_basic" then
				target = slots.basic and slots.basic.icon
			elseif want == "upgrade_button" or want == "index_button" or string.sub(want, 1, 5) == "menu:" then
				local name = if want == "upgrade_button" then "Upgrades" elseif want == "index_button" then "Cat Index" else string.sub(want, 6)
				local menu = root:FindFirstChild("SolMenu")
				local slot = menu and menu:FindFirstChild(name)
				target = slot and slot:FindFirstChild("Dugme") :: GuiObject?
			elseif want == "decorate" then
				local zone = root:FindFirstChild("DuzenleDugmesi")
				target = zone and zone:FindFirstChildWhichIsA("GuiButton", true) :: GuiObject?
			end
		end
		if tipId and not quiet then
			tipShownAt += 1 / 60 -- panel ya da açılış sürerken süre işlemez
		end
		if target then
			local ap, as = target.AbsolutePosition, target.AbsoluteSize
			pointer.Visible = true
			pointer.Position = UDim2.fromOffset(ap.X + as.X / 2, ap.Y - 4 - math.abs(math.sin(clock * 5)) * 14)
		else
			pointer.Visible = false
		end
		-- etkinlik afişi ve yağmur
		local ev = h.eventTimer
		local info = ev and EVENT_INFO[ev.id]
		if info then
			local left = math.max(0, ev.secondsLeft - (clock - hudAt))
			if eventShown ~= ev.id then
				eventShown = ev.id
				eventZone.Visible = true
				eventCard.ImageColor3 = info.color
				eventIcon.Image = Icons[info.icon] or ""
				eventTitle.Text = info.name
				UiKit.pop(eventZone, 0.6)
				Sfx.play("yay")
			end
			eventSub.Text = ("Extra luck! %d:%02d"):format(left // 60, math.floor(left % 60))
		elseif eventShown then
			eventShown = nil
			eventZone.Visible = false
		end
		-- günlük ödül hazırsa hediye ikonu sallanır
		dailyButton.Rotation = if h.daily and h.daily.canClaim then math.sin(clock * 7) * 10 else 0
	end
	-- bildirim
	local t = Toasts.next(toastQueue, clock)
	local text, color, icon = nil, nil, nil
	if localToast and clock < localToast.endsAt then
		text, color, icon = localToast.text, localToast.color, localToast.icon
	elseif t then
		text = t.text
		local tier = string.match(t.key, "^tier:(%a+)$")
		color = if tier then UiKit.TIER[tier] else C.butter
		icon = if tier then "catface" else (TOAST_ICON[string.match(t.key, "^(%a+)") or ""] or "star")
	end
	if text then
		if toastShown ~= text then
			toastShown = text
			toastText.Text = text
			toastPill.BackgroundColor3 = color or C.cream
			toastIcon.Image = Icons[icon or "star"] or ""
			toastPill.Size = UDim2.fromOffset(math.clamp(#text * 10 + 70, 220, 540), 42)
			toastPill.Rotation = (math.random() - 0.5) * 3
			toastPill.Visible = true
			UiKit.pop(toastPill, 0.8)
		end
	elseif toastPill.Visible then
		toastPill.Visible = false
		toastShown = nil
	end
end)

-- Panel açıkken kutu rafı ve sağ sütun gizlenir (panel geniş; hiçbir şey üst üste binmesin).
UiKit.onPanelChanged(function()
	local open = UiKit.isPanelOpen() or UiKit.isBuilding()
	shelf.Visible = not open
	right.Visible = not open
end)
