--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ServiceBootstrap = require(ReplicatedStorage.Shared.Util.ServiceBootstrap)

local ORDER = {
	"ModelLibrary",
	"PolicyGate",
	"DataService",
	"EconomyService",
	"ReceiptService",
	"AntiCheat",
	"OnboardingService",
	"BoostService",
	"QuestService",
	"LoginService",
	"SkipService",
	"GamepassService",
	"AquariumService",
	"ShopService",
	"PetService",
	"LakeService",
	"WorldService",
	"NightService",
	"FunService",
	"VisitService",
	"PlotService",
	"GiftService",
	"AnnouncementService",
	"LeaderboardService",
	"CodesService",
	"Metrics",
	"SettingsService",
	"QuoteService",
	"GoreService",
	"RemoteIngress",
}

local server = ServerScriptService:WaitForChild("Server")
local services = server:WaitForChild("Services")
ServiceBootstrap.run(services, ORDER, false)
