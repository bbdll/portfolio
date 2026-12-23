--!strict
-- Oturum kilidi: bir oyuncunun verisi aynı anda iki sunucuda açılmasın (eşya kopyalama / veri kaybı).
-- Kayıttaki "session" alanını yorumlar. Saf modül.

local SessionLock = {}

export type Session = { jobId: string, time: number }

-- "free": kilit yok | "mine": bu sunucunun | "stale": sahibi çökmüş, devralınabilir | "busy": başka sunucuda açık
export type State = "free" | "mine" | "stale" | "busy"

function SessionLock.evaluate(session: any, myJobId: string, now: number, staleSeconds: number): State
	if type(session) ~= "table" or type(session.jobId) ~= "string" then
		return "free"
	end
	if session.jobId == myJobId then
		return "mine"
	end
	local time = session.time
	if type(time) ~= "number" or time ~= time then
		return "stale"
	end
	-- Çok eski kilit ya da bozuk (gelecekten) zaman damgası: oyuncuyu sonsuza dek kilitli bırakma.
	if now - time >= staleSeconds or time - now >= staleSeconds then
		return "stale"
	end
	return "busy"
end

function SessionLock.claim(myJobId: string, now: number): Session
	return { jobId = myJobId, time = now }
end

function SessionLock.isOwnedBy(session: any, myJobId: string): boolean
	return type(session) == "table" and session.jobId == myJobId
end

return SessionLock
