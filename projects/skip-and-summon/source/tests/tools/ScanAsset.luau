--!strict

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

-- any: runner harness, plus scanAsset/stripScripts from tests/run.
return function(t: any)
	local Scan = t.scanAsset
	local Strip = t.stripScripts
	local root = t.root
	local fixtureDir = root .. "/tests/fixtures/assets"

	local function ensureDir(path: string)
		if not fs.isDir(path) then
			fs.writeDir(path)
		end
	end
	ensureDir(root .. "/tests/fixtures")
	ensureDir(fixtureDir)

	local function vec(x: number, y: number, z: number)
		return roblox.Vector3.new(x, y, z)
	end

	local function newModel(name: string)
		local model = roblox.Instance.new("Model")
		model.Name = name
		model.WorldPivot = roblox.CFrame.new(0, 0, 0)
		return model
	end

	local function newPart(className: string, parent: any, name: string, size: any, position: any, transparency: number)
		local part = roblox.Instance.new(className)
		part.Name = name
		part.Size = size
		part.Position = position
		part.Transparency = transparency
		part.Parent = parent
		return part
	end

	local function docOf(model: any)
		return {
			format = "model",
			xml = true,
			roots = { model },
			place = nil,
		}
	end

	local function countKind(report: any, kind: string): number
		local count = 0
		for _, finding in report.findings do
			if finding.kind == kind then
				count += 1
			end
		end
		return count
	end

	local function hasPath(report: any, kind: string, name: string): boolean
		for _, finding in report.findings do
			if finding.kind == kind and string.find(finding.path, name, 1, true) ~= nil then
				return true
			end
		end
		return false
	end

	local function describe(report: any): string
		local bits = {}
		for _, finding in report.findings do
			table.insert(bits, finding.kind .. "@" .. finding.path .. ":" .. finding.detail)
		end
		if #bits == 0 then
			return "(no findings)"
		end
		return table.concat(bits, " | ")
	end

	local function saveModel(model: any, fileName: string): string
		local path = fixtureDir .. "/" .. fileName
		Scan.savePath(docOf(model), path)
		return path
	end

	local bodySize = vec(4, 2, 4)

	local clean = newModel("CleanProp")
	local body = newPart("Part", clean, "Body", bodySize, vec(0, 2, 0), 0)
	local trim = newPart("Part", clean, "Trim", vec(2, 2, 2), vec(3, 2, 0), 0)
	local goodWeld = roblox.Instance.new("Weld")
	goodWeld.Name = "GoodWeld"
	goodWeld.Part0 = body
	goodWeld.Part1 = trim
	goodWeld.Parent = clean
	local goodConstraint = roblox.Instance.new("WeldConstraint")
	goodConstraint.Name = "GoodConstraint"
	goodConstraint.Part0 = body
	goodConstraint.Part1 = trim
	goodConstraint.Parent = clean
	local goodMotor = roblox.Instance.new("Motor6D")
	goodMotor.Name = "GoodMotor"
	goodMotor.Part0 = body
	goodMotor.Part1 = trim
	goodMotor.Parent = clean
	local chirp = roblox.Instance.new("Sound")
	chirp.Name = "Chirp"
	chirp.SoundId = "rbxassetid://999"
	chirp.Parent = clean

	local malicious = newModel("RequireProp")
	local carrier = newPart("MeshPart", malicious, "Carrier", bodySize, vec(0, 2, 0), 0)
	local evil = roblox.Instance.new("ModuleScript")
	evil.Name = "Evil"
	evil.Source = "require(123)\n"
	evil.Parent = carrier

	local hidden = newModel("HiddenProp")
	newPart("Part", hidden, "Visible", bodySize, vec(0, 2, 0), 0)
	newPart("Part", hidden, "GlassOk", bodySize, vec(2, 2, 0), 0.5)
	newPart("Part", hidden, "Almost", bodySize, vec(4, 2, 0), 0.94)
	newPart("Part", hidden, "AtLimit", bodySize, vec(5000, 0, 0), 0)
	newPart("Part", hidden, "EdgeSize", vec(0.05, 2, 2), vec(0, 4, 0), 0)
	newPart("Part", hidden, "Ghost", bodySize, vec(0, 6, 0), 0.95)
	newPart("MeshPart", hidden, "Tiny", vec(0.02, 2, 2), vec(0, 2, 2), 0)
	newPart("Part", hidden, "Far", bodySize, vec(6000, 0, 0), 0)

	local welded = newModel("WeldProp")
	local inner = newPart("Part", welded, "Inner", bodySize, vec(0, 2, 0), 0)
	local outside = newPart("Part", nil, "Outside", bodySize, vec(8, 2, 0), 0)
	local badWeld = roblox.Instance.new("Weld")
	badWeld.Name = "BadWeld"
	badWeld.Part0 = inner
	badWeld.Part1 = outside
	badWeld.Parent = welded
	local looseMotor = roblox.Instance.new("Motor6D")
	looseMotor.Name = "LooseMotor"
	looseMotor.Parent = welded
	local looseConstraint = roblox.Instance.new("WeldConstraint")
	looseConstraint.Name = "LooseConstraint"
	looseConstraint.Parent = welded

	local longModel = newModel("LongStringProp")
	local big = roblox.Instance.new("Script")
	big.Name = "Big"
	big.Source = 'local payload = "' .. string.rep("B", 501) .. '"\n'
	big.Parent = longModel

	local exactModel = newModel("ExactLimits")
	local exact = roblox.Instance.new("Script")
	exact.Name = "Exact"
	exact.Source = 'local payload = "' .. string.rep("C", 500) .. '"\n' .. string.rep("y", 1000)
	exact.Parent = exactModel

	local patterns = newModel("PatternProp")
	local patternScript = roblox.Instance.new("LocalScript")
	patternScript.Name = "Patterns"
	local patternSource = [[
require(123)
require(tonumber('4'))
require(script.Parent.Ok)
require(0x7B)
require(1 + 2)
require("mod")
require(
	123
)
getfenv()
setfenv(1, {})
loadstring('a')
game:GetService('HttpService')
game:GetService('MarketplaceService')
PromptPurchase()
PromptGamePassPurchase()
PromptProductPurchase()
game:GetService('TeleportService')
game:GetService('InsertService')
game:GetService('AssetService')
string.char(65)
string['char'](66)
]]
	patternSource ..= '"' .. string.rep("Ab3+", 16) .. '"\n'
	patternSource ..= '"' .. string.rep("\\65", 8) .. '"\n'
	patternSource ..= string.rep("x", 1001) .. "\n"
	patternScript.Source = patternSource
	patternScript.Parent = patterns

	local commented = newModel("CommentProp")
	local note = roblox.Instance.new("Script")
	note.Name = "Note"
	note.Source = "-- getfenv\n-- require(123)\n-- HttpService\n"
	note.Parent = commented

	local benign = newModel("BenignRequire")
	local widget = roblox.Instance.new("ModuleScript")
	widget.Name = "Widget"
	widget.Source = "local other = require(script.Parent.Widget)\nreturn {}\n"
	widget.Parent = benign

	local cleanPath = saveModel(clean, "clean.rbxmx")
	saveModel(clean, "clean.rbxm")
	local requirePath = saveModel(malicious, "require.rbxmx")
	local hiddenPath = saveModel(hidden, "hidden.rbxmx")
	local weldPath = saveModel(welded, "weld.rbxmx")
	local longPath = saveModel(longModel, "long_string.rbxmx")
	saveModel(patterns, "patterns.rbxmx")

	local place = roblox.Instance.new("DataModel")
	local workspace = place:GetService("Workspace")
	newPart("Part", workspace, "Placed", bodySize, vec(0, 2, 0), 0)
	local serverScript = roblox.Instance.new("Script")
	serverScript.Name = "ServerHook"
	serverScript.Source = "require(55)\n"
	serverScript.Parent = workspace
	local placeDoc = {
		format = "place",
		xml = true,
		roots = {},
		place = place,
	}
	local placePath = fixtureDir .. "/place.rbxlx"
	Scan.savePath(placeDoc, placePath)
	local placeBinPath = fixtureDir .. "/place.rbxl"
	Scan.savePath(placeDoc, placeBinPath)

	local cleanReport = Scan.scan(docOf(clean))
	t.checkTrue(cleanReport.clean, "clean model has no findings", "clean", describe(cleanReport))
	t.checkTrue(countKind(cleanReport, "weld") == 0, "good welds stay", "0", describe(cleanReport))
	t.checkTrue(#cleanReport.sounds == 1, "clean model lists its sound", "1", tostring(#cleanReport.sounds))
	t.checkTrue(
		cleanReport.sounds[1].soundId == "rbxassetid://999",
		"sound id is kept for the rights check",
		"rbxassetid://999",
		tostring(cleanReport.sounds[1] and cleanReport.sounds[1].soundId)
	)
	t.checkTrue(cleanReport.counts.Part == 2, "clean part count", "2", tostring(cleanReport.counts.Part))
	t.checkTrue(cleanReport.counts.Sound == 1, "clean sound count", "1", tostring(cleanReport.counts.Sound))
	t.checkTrue(
		string.find(cleanReport.sounds[1].path, "Chirp", 1, true) ~= nil,
		"sound path",
		"Chirp",
		cleanReport.sounds[1].path
	)

	local loadedClean = Scan.scan(Scan.loadPath(cleanPath))
	t.checkTrue(loadedClean.clean, "clean.rbxmx reloads clean", "clean", describe(loadedClean))
	t.checkTrue(#loadedClean.sounds == 1, "reloaded sound list", "1", tostring(#loadedClean.sounds))
	local loadedBin = Scan.scan(Scan.loadPath(fixtureDir .. "/clean.rbxm"))
	t.checkTrue(loadedBin.clean, "clean.rbxm reloads clean", "clean", describe(loadedBin))

	local requireReport = Scan.scan(docOf(malicious))
	t.checkTrue(not requireReport.clean, "require(123) is not clean", "findings", describe(requireReport))
	t.checkTrue(countKind(requireReport, "script") == 1, "module script is reported", "1", describe(requireReport))
	t.checkTrue(countKind(requireReport, "require") == 1, "numeric require", "1", describe(requireReport))
	t.checkTrue(hasPath(requireReport, "require", "Evil"), "require path", "Evil", describe(requireReport))
	t.checkTrue(
		hasPath(requireReport, "script_in_part", "Evil"),
		"script inside MeshPart",
		"Evil",
		describe(requireReport)
	)
	local requireDetail = ""
	for _, finding in requireReport.findings do
		if finding.kind == "require" then
			requireDetail = finding.detail
			t.checkTrue(finding.className == "ModuleScript", "require class", "ModuleScript", finding.className)
		end
	end
	t.checkTrue(string.find(requireDetail, "123", 1, true) ~= nil, "require detail", "123", requireDetail)
	t.checkTrue(carrier:IsA("MeshPart"), "carrier is a MeshPart", "true", tostring(carrier:IsA("MeshPart")))

	local loadedRequire = Scan.scan(Scan.loadPath(requirePath))
	t.checkTrue(countKind(loadedRequire, "require") == 1, "require.rbxmx", "1", describe(loadedRequire))
	t.checkTrue(
		countKind(loadedRequire, "script_in_part") == 1,
		"require.rbxmx script in part",
		"1",
		describe(loadedRequire)
	)

	local hiddenReport = Scan.scan(docOf(hidden))
	t.checkTrue(countKind(hiddenReport, "hidden_part") == 3, "ghost, tiny, and far parts", "3", describe(hiddenReport))
	t.checkTrue(hasPath(hiddenReport, "hidden_part", "Ghost"), "transparent part", "Ghost", describe(hiddenReport))
	t.checkTrue(hasPath(hiddenReport, "hidden_part", "Tiny"), "tiny MeshPart", "Tiny", describe(hiddenReport))
	t.checkTrue(hasPath(hiddenReport, "hidden_part", "Far"), "far part", "Far", describe(hiddenReport))
	t.checkTrue(not hasPath(hiddenReport, "hidden_part", "Visible"), "visible part", "absent", describe(hiddenReport))
	t.checkTrue(
		not hasPath(hiddenReport, "hidden_part", "GlassOk"),
		"partial transparency",
		"absent",
		describe(hiddenReport)
	)
	t.checkTrue(
		not hasPath(hiddenReport, "hidden_part", "Almost"),
		"transparency 0.94",
		"absent",
		describe(hiddenReport)
	)
	t.checkTrue(
		not hasPath(hiddenReport, "hidden_part", "AtLimit"),
		"5000 studs is not over",
		"absent",
		describe(hiddenReport)
	)
	t.checkTrue(
		not hasPath(hiddenReport, "hidden_part", "EdgeSize"),
		"0.05 stud axis",
		"absent",
		describe(hiddenReport)
	)
	local loadedHidden = Scan.scan(Scan.loadPath(hiddenPath))
	t.checkTrue(countKind(loadedHidden, "hidden_part") == 3, "hidden.rbxmx", "3", describe(loadedHidden))

	local weldReport = Scan.scan(docOf(welded))
	t.checkTrue(countKind(weldReport, "weld") == 3, "outside weld and two nil joints", "3", describe(weldReport))
	local outsideDetail = ""
	local nilJoints = 0
	for _, finding in weldReport.findings do
		if finding.kind == "weld" and string.find(finding.path, "BadWeld", 1, true) ~= nil then
			outsideDetail = finding.detail
		elseif finding.kind == "weld" then
			nilJoints += 1
			t.checkTrue(
				string.find(finding.detail, "nil", 1, true) ~= nil,
				"nil joint " .. finding.path,
				"nil",
				finding.detail
			)
		end
	end
	t.checkTrue(
		string.find(outsideDetail, "outside", 1, true) ~= nil,
		"Part1 outside the model",
		"outside",
		outsideDetail
	)
	t.checkTrue(nilJoints == 2, "nil Motor6D and WeldConstraint", "2", tostring(nilJoints))
	local loadedWeld = Scan.scan(Scan.loadPath(weldPath))
	t.checkTrue(countKind(loadedWeld, "weld") == 3, "weld.rbxmx still flags the joints", "3", describe(loadedWeld))

	local longReport = Scan.scan(docOf(longModel))
	t.checkTrue(countKind(longReport, "long_string") == 1, "501 char literal", "1", describe(longReport))
	t.checkTrue(
		countKind(longReport, "long_line") == 0,
		"501 char literal is not a long line",
		"0",
		describe(longReport)
	)
	t.checkTrue(
		countKind(longReport, "script_in_part") == 0,
		"script on the model is not inside a part",
		"0",
		describe(longReport)
	)
	t.checkTrue(countKind(Scan.scan(Scan.loadPath(longPath)), "long_string") == 1, "long_string.rbxmx", "1", "missing")

	local exactReport = Scan.scan(docOf(exactModel))
	t.checkTrue(countKind(exactReport, "long_string") == 0, "500 char literal is allowed", "0", describe(exactReport))
	t.checkTrue(countKind(exactReport, "long_line") == 0, "1000 char line is allowed", "0", describe(exactReport))

	local patternReport = Scan.scan(docOf(patterns))
	t.checkTrue(countKind(patternReport, "require") == 5, "numeric and tonumber requires", "5", describe(patternReport))
	t.checkTrue(countKind(patternReport, "getfenv") == 1, "getfenv", "1", describe(patternReport))
	t.checkTrue(countKind(patternReport, "setfenv") == 1, "setfenv", "1", describe(patternReport))
	t.checkTrue(countKind(patternReport, "loadstring") == 1, "loadstring", "1", describe(patternReport))
	t.checkTrue(countKind(patternReport, "http_service") == 1, "HttpService", "1", describe(patternReport))
	t.checkTrue(
		countKind(patternReport, "marketplace_service") == 1,
		"MarketplaceService",
		"1",
		describe(patternReport)
	)
	t.checkTrue(countKind(patternReport, "teleport_service") == 1, "TeleportService", "1", describe(patternReport))
	t.checkTrue(countKind(patternReport, "insert_service") == 1, "InsertService", "1", describe(patternReport))
	t.checkTrue(countKind(patternReport, "asset_service") == 1, "AssetService", "1", describe(patternReport))
	t.checkTrue(countKind(patternReport, "prompt_purchase") == 1, "purchase prompts", "1", describe(patternReport))
	t.checkTrue(countKind(patternReport, "string_char") == 1, "string.char", "1", describe(patternReport))
	t.checkTrue(countKind(patternReport, "escape") == 1, "numeric escapes", "1", describe(patternReport))
	t.checkTrue(countKind(patternReport, "base64") == 1, "base64-like literal", "1", describe(patternReport))
	t.checkTrue(countKind(patternReport, "long_line") == 1, "1001 char line", "1", describe(patternReport))
	t.checkTrue(
		patternReport.findings[1].className == "LocalScript",
		"pattern script class",
		"LocalScript",
		patternReport.findings[1].className
	)
	local promptDetail = ""
	for _, finding in patternReport.findings do
		if finding.kind == "prompt_purchase" then
			promptDetail = finding.detail
		end
	end
	t.checkTrue(
		string.find(promptDetail, "PromptPurchase", 1, true) ~= nil,
		"PromptPurchase",
		"PromptPurchase",
		promptDetail
	)
	t.checkTrue(
		string.find(promptDetail, "PromptGamePass", 1, true) ~= nil,
		"PromptGamePass",
		"PromptGamePass",
		promptDetail
	)
	t.checkTrue(
		string.find(promptDetail, "PromptProduct", 1, true) ~= nil,
		"PromptProduct",
		"PromptProduct",
		promptDetail
	)

	local commentReport = Scan.scan(docOf(commented))
	t.checkTrue(
		countKind(commentReport, "script") == 1,
		"commented script is still a script",
		"1",
		describe(commentReport)
	)
	t.checkTrue(countKind(commentReport, "getfenv") == 0, "commented getfenv", "0", describe(commentReport))
	t.checkTrue(countKind(commentReport, "require") == 0, "commented require", "0", describe(commentReport))
	t.checkTrue(countKind(commentReport, "http_service") == 0, "commented HttpService", "0", describe(commentReport))

	local benignReport = Scan.scan(docOf(benign))
	t.checkTrue(countKind(benignReport, "script") == 1, "module require is still a script", "1", describe(benignReport))
	t.checkTrue(
		countKind(benignReport, "require") == 0,
		"require(script.Parent) is not numeric",
		"0",
		describe(benignReport)
	)

	local placeReport = Scan.scan(placeDoc)
	t.checkTrue(countKind(placeReport, "script") == 1, "place script", "1", describe(placeReport))
	t.checkTrue(countKind(placeReport, "require") == 1, "place require(55)", "1", describe(placeReport))
	t.checkTrue(
		not hasPath(placeReport, "hidden_part", "Placed"),
		"place part is visible",
		"absent",
		describe(placeReport)
	)
	local loadedPlace = Scan.scan(Scan.loadPath(placePath))
	t.checkTrue(countKind(loadedPlace, "require") == 1, "place.rbxlx", "1", describe(loadedPlace))
	local loadedPlaceBin = Scan.scan(Scan.loadPath(placeBinPath))
	t.checkTrue(countKind(loadedPlaceBin, "require") == 1, "place.rbxl", "1", describe(loadedPlaceBin))

	local wrap = roblox.Instance.new("Script")
	wrap.Name = "Wrap"
	wrap.Source = "print(1)\n"
	local kept = newPart("Part", wrap, "Kept", bodySize, vec(0, 1, 0), 0)
	local nested = roblox.Instance.new("ModuleScript")
	nested.Name = "Nested"
	nested.Source = "return 1\n"
	nested.Parent = wrap
	local wrapDoc = docOf(wrap)
	local removed = Strip.strip(wrapDoc)
	t.checkTrue(removed == 2, "strip removes the script and the nested module", "2", tostring(removed))
	t.checkTrue(#wrapDoc.roots == 1, "kept part becomes the root", "1", tostring(#wrapDoc.roots))
	t.checkTrue(
		wrapDoc.roots[1].Name == "Kept",
		"lifted part name",
		"Kept",
		tostring(wrapDoc.roots[1] and wrapDoc.roots[1].Name)
	)
	local strippedWrap = Scan.scanRoots(wrapDoc.roots)
	t.checkTrue(strippedWrap.clean, "lifted part scans clean", "clean", describe(strippedWrap))
	t.checkTrue(kept.Parent == nil, "lifted part is unparented", "nil", tostring(kept.Parent))

	local stripDoc = Scan.loadPath(requirePath)
	local strippedCount = Strip.strip(stripDoc)
	t.checkTrue(strippedCount == 1, "strip removes the module", "1", tostring(strippedCount))
	local strippedReport = Scan.scan(stripDoc)
	t.checkTrue(strippedReport.clean, "stripped require model is clean", "clean", describe(strippedReport))
	t.checkTrue(
		strippedReport.counts.MeshPart == 1,
		"mesh survives the strip",
		"1",
		tostring(strippedReport.counts.MeshPart)
	)

	local strippedPlace = Scan.loadPath(placePath)
	t.checkTrue(Strip.strip(strippedPlace) == 1, "strip removes the place script", "1", "0")
	t.checkTrue(Scan.scan(strippedPlace).clean, "stripped place is clean", "clean", describe(Scan.scan(strippedPlace)))

	local function runTool(program: string, args: { string }): (number, string, string)
		local full = { "run", root .. "/tools/" .. program }
		for _, arg in args do
			table.insert(full, arg)
		end
		local child = process.create("lune", full)
		local status = child:status()
		return status.code, child.stdout:readToEnd(), child.stderr:readToEnd()
	end

	local function summaryOf(text: string): any
		local trimmed = text
		if string.sub(trimmed, -1) == "\n" then
			trimmed = string.sub(trimmed, 1, -2)
		end
		local line = string.match(trimmed, "\n([^\n]*)$") or trimmed
		return serde.decode("json", line)
	end

	local cleanCode, cleanOut, cleanErr = runTool("scan_asset", { cleanPath })
	t.checkTrue(cleanCode == 0, "clean scan exits 0", "0", tostring(cleanCode) .. " " .. cleanErr)
	t.checkTrue(string.find(cleanOut, "rbxassetid://999", 1, true) ~= nil, "cli prints the sound id", "sound", cleanOut)
	local cleanSummary = summaryOf(cleanOut)
	t.checkTrue(cleanSummary.clean == true, "cli json clean", "true", cleanOut)
	t.checkTrue(cleanSummary.counts.Part == 2, "cli json part count", "2", tostring(cleanSummary.counts.Part))
	t.checkTrue(cleanSummary.findingCount == 0, "cli json finding count", "0", tostring(cleanSummary.findingCount))
	t.checkTrue(string.find(cleanOut, '"findings":[]', 1, true) ~= nil, "empty findings stay an array", "[]", cleanOut)

	local badCode, badOut, badErr = runTool("scan_asset", { requirePath })
	t.checkTrue(badCode == 1, "malicious scan exits 1", "1", tostring(badCode) .. " " .. badErr)
	t.checkTrue(
		string.find(badOut, "finding\trequire", 1, true) ~= nil,
		"cli prints the require finding",
		"require",
		badOut
	)
	local badSummary = summaryOf(badOut)
	t.checkTrue(badSummary.clean == false, "cli json not clean", "false", badOut)
	t.checkTrue(badSummary.findingCount >= 1, "cli json findings", ">=1", tostring(badSummary.findingCount))
	t.checkTrue(string.find(badOut, '"sounds":[]', 1, true) ~= nil, "empty sounds stay an array", "[]", badOut)

	local usageCode = runTool("scan_asset", {})
	t.checkTrue(usageCode == 1, "scan usage exits 1", "1", tostring(usageCode))
	local missingCode = runTool("scan_asset", { fixtureDir .. "/missing.rbxm" })
	t.checkTrue(missingCode == 1, "missing file exits 1", "1", tostring(missingCode))
	fs.writeFile(fixtureDir .. "/notes.txt", "hello")
	local textCode = runTool("scan_asset", { fixtureDir .. "/notes.txt" })
	t.checkTrue(textCode == 1, "plain text exits 1", "1", tostring(textCode))

	local strippedOutPath = fixtureDir .. "/require_stripped.rbxmx"
	local stripCode, stripOut, stripErr = runTool("strip_scripts", { requirePath, strippedOutPath })
	t.checkTrue(stripCode == 0, "strip exits 0", "0", tostring(stripCode) .. " " .. stripErr .. stripOut)
	local afterStrip = Scan.scan(Scan.loadPath(strippedOutPath))
	t.checkTrue(afterStrip.clean, "cli strip then scan is clean", "clean", describe(afterStrip))
	t.checkTrue(afterStrip.counts.MeshPart == 1, "cli strip keeps the mesh", "1", tostring(afterStrip.counts.MeshPart))

	local stripUsage = runTool("strip_scripts", {})
	t.checkTrue(stripUsage == 1, "strip usage exits 1", "1", tostring(stripUsage))

	local reportPath = fixtureDir .. "/reports/clean.txt"
	local reportCode, reportOut, reportErr = runTool("scan_asset", { cleanPath, "--out", reportPath })
	t.checkTrue(reportCode == 0, "scan --out exits 0", "0", tostring(reportCode) .. " " .. reportErr)
	t.checkTrue(fs.isFile(reportPath), "report file exists", "file", reportPath)
	local reportText = fs.readFile(reportPath)
	t.checkTrue(reportText == reportOut, "written report matches stdout", "match", reportText)
	local written = summaryOf(reportText)
	t.checkTrue(written.clean == true, "written report is clean", "true", reportText)
	t.checkTrue(
		string.find(reportText, "rbxassetid://999", 1, true) ~= nil,
		"written report keeps the sound",
		"sound",
		reportText
	)

	local positional = fixtureDir .. "/reports/clean-positional.txt"
	local posCode, posOut = runTool("scan_asset", { cleanPath, positional })
	t.checkTrue(posCode == 0, "positional report path exits 0", "0", tostring(posCode))
	t.checkTrue(fs.readFile(positional) == posOut, "positional report matches stdout", "match", posOut)

	local badReport = fixtureDir .. "/reports/require.txt"
	local badWriteCode, badWriteOut = runTool("scan_asset", { requirePath, badReport })
	t.checkTrue(badWriteCode == 1, "dirty scan still writes the report", "1", tostring(badWriteCode))
	t.checkTrue(fs.readFile(badReport) == badWriteOut, "dirty report matches stdout", "match", badWriteOut)
	t.checkTrue(
		string.find(badWriteOut, "finding\trequire", 1, true) ~= nil,
		"dirty report contains the require finding",
		"require",
		badWriteOut
	)

	local extraCode = runTool("scan_asset", { cleanPath, positional, "extra" })
	t.checkTrue(extraCode == 1, "too many scan args exits 1", "1", tostring(extraCode))
	local missingOut = runTool("scan_asset", { cleanPath, "--out" })
	t.checkTrue(missingOut == 1, "scan --out needs a path", "1", tostring(missingOut))
end
