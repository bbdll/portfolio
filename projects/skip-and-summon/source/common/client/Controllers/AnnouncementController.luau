--!strict

-- One banner at a time, held for 3 seconds. Hidden when announcements are off.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net.Client)
local AnnounceText = require(script.Parent.Parent.Util.AnnounceText)
local ClientStore = require(script.Parent.Parent.Util.ClientStore)
local NoticeMap = require(script.Parent.Parent.Util.NoticeMap)
local CameraController = require(script.Parent.CameraController)
local SoundController = require(script.Parent.SoundController)
local VfxController = require(script.Parent.VfxController)

type Banner = {
	kind: string,
	name: string,
	creatureId: number,
	muts: { number },
	oneInXLog: number,
	value: number,
}

local AnnouncementController = {}

local queue: { Banner } = {}
local showing = ""
local showingKind = ""
local secret = false
local untilAt = 0
local bannerGen = 0

local function releaseOwn()
	if bannerGen > 0 then
		CameraController.clearOwn(bannerGen)
		bannerGen = 0
	end
end

function AnnouncementController.current(): (string, boolean)
	return showing, secret
end

function AnnouncementController.tick(now: number)
	if ClientStore.get().announcements == 0 then
		local droppedGlobal = false
		local kept: { Banner } = {}
		for _, item in queue do
			if item.kind == "Global" or item.kind == "Divine" then
				droppedGlobal = true
			else
				table.insert(kept, item)
			end
		end
		queue = kept
		if showingKind == "Global" or showingKind == "Divine" then
			releaseOwn()
			showing = ""
			showingKind = ""
			secret = false
			untilAt = 0
			SoundController.duckReason("banner", false)
		elseif droppedGlobal and showing == "" then
			local gen = CameraController.ownGen()
			if gen > 0 then
				CameraController.clearOwn(gen)
			end
		end
	end
	if now < untilAt then
		return
	end
	if showingKind == "Global" or showingKind == "Secret" then
		releaseOwn()
	end
	local nextBanner = table.remove(queue, 1)
	if nextBanner == nil then
		showing = ""
		showingKind = ""
		secret = false
		SoundController.duckReason("banner", false)
		return
	end
	showingKind = nextBanner.kind
	showing = AnnounceText.banner(
		nextBanner.kind,
		nextBanner.name,
		nextBanner.creatureId,
		nextBanner.muts,
		nextBanner.oneInXLog,
		nextBanner.value
	)
	secret = nextBanner.kind == "Secret"
	if nextBanner.kind == "Global" or nextBanner.kind == "Secret" then
		bannerGen = CameraController.ownGen()
	else
		bannerGen = 0
	end
	untilAt = now + NoticeMap.holdSec
	SoundController.duckReason("banner", true)
	VfxController.remoteMoment(nextBanner.kind)
end

function AnnouncementController.init() end

function AnnouncementController.start()
	Net.Announce.On(function(message)
		table.insert(queue, {
			kind = message.kind,
			name = message.name,
			creatureId = message.creatureId,
			muts = message.muts,
			oneInXLog = message.oneInXLog,
			value = message.value,
		})
	end)
end

return AnnouncementController
