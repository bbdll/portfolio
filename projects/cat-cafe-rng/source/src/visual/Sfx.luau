--!strict
-- Sesler (istemci): arka plan müziği (sıralı çalma listesi) ve kısa efektler. Yalnızca Roblox'un resmi
-- lisanslı kütüphaneleri (APM Music, Pro Sound Effects; CLAUDE.md "ses hariç, APM/Monstercat" kuralı).

local SoundService = game:GetService("SoundService")

local Sfx = {}

Sfx.MUSIC = {
	"rbxassetid://1835966134", -- Paris Go Round (Alt 2), APM: oyuncaklı, neşeli
	"rbxassetid://1838560840", -- Childhood - Music Box, APM: sakin müzik kutusu
}
Sfx.EFFECTS = {
	pop = { id = "rbxassetid://9117841544", volume = 0.5, pitch = 1.15 }, -- Pop Airy 3 (Pro Sound Effects)
	click = { id = "rbxassetid://9119668796", volume = 0.35, pitch = 1.3 }, -- Suction Pop 2
	coin = { id = "rbxassetid://9117841863", volume = 0.45, pitch = 1.8 }, -- Pop Airy 7, tiz "bloop"
	chime = { id = "rbxassetid://9114369623", volume = 0.5, pitch = 1 }, -- Fairy Dust 1
	yay = { id = "rbxassetid://9040476898", volume = 0.45, pitch = 1 }, -- Early Bird - Hit1 (APM)
	-- Cutscene (nadir kedi, basamak, rebirth, tanıtım): yalnızca APM ve Pro Sound Effects
	riser = { id = "rbxassetid://9040281024", volume = 0.3, pitch = 1 }, -- Amplified Expanse (APM, beyaz gürültü yükselişi)
	suck = { id = "rbxassetid://9125807267", volume = 0.45, pitch = 1 }, -- Rising Whoosh Hissing Suck Burst 4 (PSE)
	boom = { id = "rbxassetid://9125484367", volume = 0.5, pitch = 1 }, -- Deep Hits Big Reverberant Booms 2 (PSE)
	subboom = { id = "rbxassetid://1837830050", volume = 0.45, pitch = 1 }, -- BOOM-Sub Boom 01 (APM)
	thunder = { id = "rbxassetid://9119841013", volume = 0.4, pitch = 1 }, -- Synth Thunder Tubular Cracks Rolls 1 (PSE)
	whoosh = { id = "rbxassetid://9126228631", volume = 0.35, pitch = 1 }, -- Whoosh Back Zoom Swoosh 2 (PSE)
	fanfare = { id = "rbxassetid://1841210893", volume = 0.45, pitch = 1 }, -- Eyes Open (b) (APM, yükselen tanıtım)
	magic = { id = "rbxassetid://9048757954", volume = 0.45, pitch = 1 }, -- White Owl - Tag2 (APM, sihirli çanlar)
}
Sfx.MUSIC_VOLUME = 0.22

local folder = Instance.new("Folder")
folder.Name = "KediSesleri"
folder.Parent = SoundService

local sounds: { [string]: Sound } = {}
for name, spec in Sfx.EFFECTS do
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = spec.id
	s.Volume = spec.volume
	s.PlaybackSpeed = spec.pitch
	s.Parent = folder
	sounds[name] = s
end

local lastPlay: { [string]: number } = {}

-- Kısa efekt (aynı efekt çok sık üst üste binmesin).
function Sfx.play(name: string, pitchJitter: number?)
	local s = sounds[name]
	if not s then
		return
	end
	local now = os.clock()
	if lastPlay[name] and now - lastPlay[name] < 0.06 then
		return
	end
	lastPlay[name] = now
	local spec = Sfx.EFFECTS[name]
	s.PlaybackSpeed = spec.pitch * (1 + (math.random() - 0.5) * (pitchJitter or 0.08))
	SoundService:PlayLocalSound(s)
end

-- Belirli perdede efekt (kombo: art arda yükselen ses). Aynı efektin kopyası çalınır, üst üste binebilir.
function Sfx.playPitch(name: string, pitch: number, volume: number?)
	local s = sounds[name]
	if not s then
		return
	end
	local c = s:Clone()
	c.PlaybackSpeed = pitch
	c.Volume = volume or s.Volume
	c.Parent = folder
	SoundService:PlayLocalSound(c)
	task.delay(2, function()
		c:Destroy()
	end)
end

-- Uzun efekt (cutscene: yükseliş, patlama kuyruğu): kopya seconds sonra silinir.
function Sfx.playFor(name: string, seconds: number, pitch: number?, volume: number?)
	local s = sounds[name]
	if not s then
		return
	end
	local c = s:Clone()
	c.PlaybackSpeed = pitch or Sfx.EFFECTS[name].pitch
	c.Volume = volume or s.Volume
	c.Parent = folder
	SoundService:PlayLocalSound(c)
	task.delay(seconds, function()
		c:Destroy()
	end)
end

-- Arka plan müziği: parçalar sırayla, bitince sonraki.
local music = Instance.new("Sound")
music.Name = "Muzik"
music.Volume = Sfx.MUSIC_VOLUME
music.Looped = false
music.Parent = folder
local track = 0

local function nextTrack()
	track = track % #Sfx.MUSIC + 1
	music.SoundId = Sfx.MUSIC[track]
	music.TimePosition = 0
	music:Play()
end

music.Ended:Connect(nextTrack)

function Sfx.startMusic()
	if not music.IsPlaying then
		nextTrack()
	end
end

function Sfx.setMusicVolume(v: number)
	music.Volume = math.clamp(v, 0, 1) * Sfx.MUSIC_VOLUME / 0.6
end

-- Müzik aç/kapat (yerel tercih). Dönen: açık mı.
local musicOn = true

-- Cutscene sırasında müzik kısılır (duck), sonra eski seviyeye döner.
local ducked = false
function Sfx.duck(on: boolean)
	if on == ducked then
		return
	end
	ducked = on
	local target = if not musicOn then 0 elseif on then Sfx.MUSIC_VOLUME * 0.25 else Sfx.MUSIC_VOLUME
	game:GetService("TweenService"):Create(music, TweenInfo.new(0.6), { Volume = target }):Play()
end
function Sfx.toggleMusic(): boolean
	musicOn = not musicOn
	music.Volume = if musicOn then Sfx.MUSIC_VOLUME else 0
	return musicOn
end

return Sfx
