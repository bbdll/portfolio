--!strict
-- S4.7 İlk oturum rehberi (ARASTIRMA "Yeni Oyuncu Dopamin Döngüsü"): adım makinesi. Her adımda tek ipucu
-- (arayüz kuralı: tek balon), olaylarla ilerler, istenirse atlanır. Adımlar: ilk kutu → kediyi kafede gör
-- → müşteriye servis → kediyi sev → ilk yükseltme → Index. "see_cat" süreyle, "index" arayüz onayıyla
-- (tutorialAck) biter. Saf modül: Roblox API'si ve require yok.

local Tutorial = {}

export type Step = { id: string, event: string?, timer: number?, ack: boolean?, hint: string, target: string }
-- Adımlar (altın liste). hint: Strings anahtarı; target: arayüzün vurgulayacağı öğe.
Tutorial.STEPS = {
	{ id = "open_box", event = "box_opened", hint = "tutorial_open_box", target = "box_basic" },
	{ id = "see_cat", timer = 5, hint = "tutorial_see_cat", target = "cafe_cat" },
	{ id = "serve", event = "customer_served", hint = "tutorial_serve", target = "customer" },
	{ id = "pet", event = "cat_petted", hint = "tutorial_pet", target = "cafe_cat" },
	{ id = "upgrade", event = "upgrade_bought", hint = "tutorial_upgrade", target = "upgrade_button" },
	{ id = "index", ack = true, hint = "tutorial_index", target = "index_button" },
} :: { Step }

export type State = { step: number, since: number, skipped: boolean }

function Tutorial.newState(now: number): State
	return { step = 1, since = now, skipped = false }
end

function Tutorial.done(state: State): boolean
	return state.skipped or state.step > #Tutorial.STEPS
end

local function advance(s: State, now: number, completed: { string })
	table.insert(completed, Tutorial.STEPS[s.step].id)
	s.step += 1
	s.since = now
end

-- Süreli adımlar (see_cat) ve olaylar. Dönüş: (yeni durum, tamamlanan adım kimlikleri).
function Tutorial.onEvents(state: State, events: { { kind: string } }, now: number): (State, { string })
	local s = table.clone(state)
	local completed: { string } = {}
	if Tutorial.done(s) then
		return s, completed
	end
	local changed = true
	while changed and not Tutorial.done(s) do
		changed = false
		local step = Tutorial.STEPS[s.step]
		if step.timer and now - s.since >= step.timer then
			advance(s, now, completed)
			changed = true
		elseif step.event then
			for _, e in events do
				if e.kind == step.event then
					advance(s, now, completed)
					changed = true
					break
				end
			end
		end
	end
	return s, completed
end

-- Arayüz onayı (ör. Index panelini açtı): yalnızca bekleyen onay adımını bitirir.
function Tutorial.ack(state: State, stepId: string, now: number): State?
	if Tutorial.done(state) then
		return nil
	end
	local step = Tutorial.STEPS[state.step]
	if not step.ack or step.id ~= stepId then
		return nil
	end
	local s = table.clone(state)
	advance(s, now, {})
	return s
end

function Tutorial.skip(state: State): State
	local s = table.clone(state)
	s.skipped = true
	return s
end

-- Şu anki tek ipucu (yoksa nil).
function Tutorial.hint(state: State): { id: string, hint: string, target: string, index: number, total: number }?
	if Tutorial.done(state) then
		return nil
	end
	local step = Tutorial.STEPS[state.step]
	return { id = step.id, hint = step.hint, target = step.target, index = state.step, total = #Tutorial.STEPS }
end

return Tutorial
