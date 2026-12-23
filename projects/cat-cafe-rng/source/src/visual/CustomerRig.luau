--!strict
-- Blender müşteri iskeleti (tools/blender/customers.py → assemble.py canlilar → HaritaKit.Musteri_<tür>). Her parça
-- "Kemik" özniteliğiyle bir kemiğe bağlı; eklemler tasarım ekseninde (taban ortası orijin, önü +Z). Pozlar tek
-- işlevde karışır: ayakta, zıplayarak yürüme, sandalyeye çıkış (sit 0 → 1), oturma, içme, el sallama.
-- Parçalar sabit (Anchored) ve her karede doğrudan CFrame alır; Motor6D yok.

local CustomerRig = {}

CustomerRig.JOINTS = {
	body = Vector3.new(0, 1.0, 0),
	head = Vector3.new(0, 2.55, 0),
	armL = Vector3.new(-0.9, 2.2, 0),
	armR = Vector3.new(0.9, 2.2, 0),
	legL = Vector3.new(-0.42, 1.05, 0),
	legR = Vector3.new(0.42, 1.05, 0),
	tail = Vector3.new(0, 1.3, -0.8),
} :: { [string]: Vector3 }

type Bone = { part: BasePart, bone: string, offset: CFrame }

export type Rig = {
	model: Model,
	bones: { Bone },
	drop: number, -- oturunca kökün inmesi: ayakta gövdenin alt yüksekliği (gövde tabanı minderde durur)
	seed: number,
	cup: { { part: BasePart, offset: CFrame } }?, -- fincan parçaları (el noktasına göre)
}

-- İçme, el sallama ve oturma ağırlıkları 0..1; air: zıplamada havada olma (0 yerde, 1 tepede).
export type Pose = {
	sit: number,
	air: number,
	walking: boolean,
	drink: number,
	wave: number,
	t: number,
}

function CustomerRig.is(model: Model): boolean
	return model:GetAttribute("Rig") == "chibi"
end

-- Model kütüphanedeki gibi orijinde olmalı (klonlandıktan hemen sonra).
function CustomerRig.new(model: Model): Rig
	local bones: { Bone } = {}
	local bottom = math.huge
	local base = model:GetPivot()
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") then
			local bone = p:GetAttribute("Kemik")
			local name = if type(bone) == "string" and CustomerRig.JOINTS[bone] then bone else "body"
			local rel = base:ToObjectSpace(p.CFrame)
			table.insert(bones, { part = p, bone = name, offset = CFrame.new(CustomerRig.JOINTS[name]):ToObjectSpace(rel) })
			if name == "body" then
				bottom = math.min(bottom, rel.Position.Y - p.Size.Y / 2)
			end
		end
	end
	return {
		model = model,
		bones = bones,
		drop = if bottom < math.huge then bottom else 0.8,
		seed = math.random() * 10,
		cup = nil,
	}
end

-- Fincan (içerken sağ elde; Blender "Fincan" modeli, orijin tabanın ortası): yoksa çizilmez.
function CustomerRig.setCup(rig: Rig, cup: Model)
	local list = {}
	local base = cup:GetPivot()
	for _, p in cup:GetChildren() do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.Transparency = 1
			table.insert(list, { part = p, offset = base:ToObjectSpace(p.CFrame) })
			p.Parent = rig.model
		end
	end
	cup:Destroy()
	rig.cup = list
end

local function rot(x: number, y: number, z: number): CFrame
	return CFrame.fromEulerAnglesYXZ(x, y, z)
end

-- where: tabanın dünya CFrame'i (ayakta: ayak altı; otururken: minderin üstü), önü +Z.
function CustomerRig.pose(rig: Rig, where: CFrame, p: Pose)
	local J = CustomerRig.JOINTS
	local t = p.t + rig.seed
	local sit, air = math.clamp(p.sit, 0, 1), math.clamp(p.air, 0, 1)
	local idle = 1 - (if p.walking then 1 else 0)
	-- kök: oturunca gövde tabanı minderde; zıplamada hafif öne eğilme
	local root = where * CFrame.new(0, -rig.drop * sit, 0)
	local breathe = math.sin(t * 2.1) * 0.025 * idle
	local lean = air * 0.22 - p.drink * 0.06 + (if p.walking then 0.05 else 0)
	local sway = math.sin(t * 1.3) * 0.05 * idle * (1 - p.drink)
	local body = root * CFrame.new(J.body + Vector3.new(0, breathe, 0)) * rot(lean, 0, sway)
	-- baş: boşta sağa sola bakar, içerken geriye, el sallarken yana eğilir
	local look = math.sin(t * 0.7) * 0.25 * idle * (1 - p.drink)
	local nod = math.sin(t * 1.9) * 0.04 - p.drink * 0.18 - air * 0.12
	local tilt = math.sin(t * 1.1) * 0.06 * idle + p.wave * math.sin(t * 3) * 0.12
	local head = body * CFrame.new(J.head - J.body) * rot(nod, look, tilt)
	-- kollar: zıplarken yukarı açılır, otururken dizlerde; sağ kol içerken ağza, el sallarken havada
	local flap = air * 0.9 + (if p.walking then 0.25 else 0)
	local restL = rot(-0.25 * sit, 0, -(0.18 + flap))
	local restR = rot(-0.25 * sit, 0, 0.18 + flap)
	local drinkR = rot(-2.1, 0, -0.35)
	local waveR = rot(0, 0, 2.5 + math.sin(t * 9) * 0.35)
	local armL = body * CFrame.new(J.armL - J.body) * restL
	local armRrot = restR:Lerp(drinkR, p.drink)
	armRrot = armRrot:Lerp(waveR, p.wave * (1 - p.drink))
	local armR = body * CFrame.new(J.armR - J.body) * armRrot
	-- bacaklar kökten: otururken öne uzanır ve hafifçe sallanır, havadayken toplanır
	local swing = math.sin(t * 2.6) * 0.12 * sit
	local legPitch = -1.45 * sit - air * 0.55
	local legL = root * CFrame.new(J.legL) * rot(legPitch + swing, 0, -0.06)
	local legR = root * CFrame.new(J.legR) * rot(legPitch - swing, 0, 0.06)
	-- kuyruk sallanır
	local tail = body * CFrame.new(J.tail - J.body) * rot(0.1, math.sin(t * 5) * 0.45, 0)
	local frames: { [string]: CFrame } = {
		body = body,
		head = head,
		armL = armL,
		armR = armR,
		legL = legL,
		legR = legR,
		tail = tail,
	}
	local list = table.create(#rig.bones)
	local cfs = table.create(#rig.bones)
	for _, b in rig.bones do
		table.insert(list, b.part)
		table.insert(cfs, frames[b.bone] * b.offset)
	end
	local cup = rig.cup
	if cup then
		-- fincan sağ kolun ucunda (el: omuzdan ~0.75 aşağı), gövdeyle dik; yalnızca içerken görünür
		local hand = armR * CFrame.new(0.22, -0.78, 0.3) * armRrot:Inverse()
		local show = p.drink > 0.05
		for _, c in cup do
			c.part.Transparency = if show then 0 else 1
			table.insert(list, c.part)
			table.insert(cfs, hand * c.offset)
		end
	end
	workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

return CustomerRig
