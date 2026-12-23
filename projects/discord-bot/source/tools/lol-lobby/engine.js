const { randomBytes } = require('node:crypto');
const normalize = s => String(s ?? '').normalize('NFKC').toLowerCase();
const riotId = p => p.gameName && (p.tagLine || p.gameTag) ? `${p.gameName}#${p.tagLine || p.gameTag}` : '';
const validId = s => typeof s === 'string' && /^[^#\r\n]{3,16}#[A-Za-z0-9]{2,5}$/.test(s);
function validate(plan, now = Date.now()) {
  if (!plan || plan.format !== 'priv-lol-lobby' || plan.version !== 1 || !Number.isSafeInteger(plan.match) || plan.match < 1 || !validId(plan.hostRiotId)) throw Error('Geçerli bir /lollobi dosyası seç.');
  if (!Number.isFinite(plan.expiresAt) || plan.expiresAt <= now || plan.expiresAt > now + 2 * 60 * 60_000 + 60_000) throw Error('Dosyanın süresi geçersiz. Discord’dan yeni /lollobi dosyası al.');
  if (!Array.isArray(plan.players) || plan.players.length !== 10 || plan.players.some(p => !validId(p.riotId) || !['A', 'B'].includes(p.team) || typeof p.role !== 'string' || p.role.length > 24)) throw Error('Dosyada 10 geçerli oyuncu ve takım bilgisi olmalı.');
  if (new Set(plan.players.map(p => normalize(p.riotId))).size !== 10 || plan.players.filter(p => p.team === 'A').length !== 5) throw Error('Her takımda 5 farklı oyuncu olmalı.');
  return JSON.parse(JSON.stringify(plan));
}
function roster(plan, friends, self) {
  return plan.players.map(p => {
    const matches = [self, ...friends].filter(f => normalize(riotId(f)) === normalize(p.riotId));
    const found = matches.find(f => f.puuid) || matches[0];
    return { ...p, puuid: found?.puuid || null, summonerId: found?.summonerId || null, self: normalize(p.riotId) === normalize(riotId(self)) };
  });
}
function inspect(players, lobby, invitations = {}) {
  const cfg = lobby?.gameConfig;
  const members = cfg ? [...(cfg.customTeam100 ?? []).map(p => ({ ...p, teamId: 100 })), ...(cfg.customTeam200 ?? []).map(p => ({ ...p, teamId: 200 }))] : [];
  const rows = players.map(p => {
    const member = members.find(m => p.puuid && m.puuid === p.puuid);
    const actual = member?.teamId;
    const state = member ? (actual === (p.team === 'A' ? 100 : 200) ? 'ready' : 'wrong-team') : !p.puuid ? 'unresolved' : invitations[p.riotId] ?? 'waiting';
    return { riotId: p.riotId, role: p.role, team: p.team, state, actualTeam: actual === 100 ? 'A' : actual === 200 ? 'B' : null };
  });
  const unknown = members.filter(m => !players.some(p => p.puuid && p.puuid === m.puuid)).length;
  return { players: rows, unknown, ready: members.length === 10 && !unknown && rows.every(p => p.state === 'ready') };
}
class Engine {
  constructor(connect) { this.connect = connect; this.plan = null; this.lookups = new Map(); this.invited = {}; this.lastInvite = 0; this.busy = false; }
  load(raw) {
    this.plan = validate(raw); this.lookups.clear(); this.lobbyName = `Priv 5v5 #${raw.match} ${randomBytes(3).toString('hex')}`;
    this.password = randomBytes(6).toString('hex'); this.invited = {}; this.lastInvite = 0;
    return { match: this.plan.match, players: this.plan.players };
  }
  async context() {
    if (!this.plan) throw Error('Önce Discord’daki /lollobi dosyasını aç.');
    const api = await this.connect();
    const self = await api('GET', '/lol-summoner/v1/current-summoner');
    if (normalize(riotId(self)) !== normalize(this.plan.hostRiotId)) throw Error('Açık LoL hesabı dosyadaki lobi sahibiyle eşleşmiyor. Doğru hesapla giriş yap veya kendi hesabından yeni dosya al.');
    const phase = await api('GET', '/lol-gameflow/v1/gameflow-phase');
    const friends = await api('GET', '/lol-chat/v1/friends');
    let lobby = null;
    try { lobby = await api('GET', '/lol-lobby/v2/lobby'); } catch (e) { if (e.status !== 404) throw e; }
    const players = roster(this.plan, friends, self);
    await Promise.all(players.filter(p => !p.puuid).map(async p => {
      const key = normalize(p.riotId);
      let cached = this.lookups.get(key);
      if (!cached || Date.now() - cached.at > (cached.puuid ? 600_000 : 30_000)) {
        const [gameName, tagLine] = p.riotId.split('#');
        const lookup = (async () => {
          try {
            const result = await api('GET', `/lol-summoner/v1/alias/lookup?${new URLSearchParams({ gameName, tagLine })}`);
            return { at: Date.now(), puuid: normalize(riotId(result.alias ?? {})) === key && typeof result.puuid === 'string' ? result.puuid : null };
          } catch { return { at: Date.now(), puuid: null }; }
        })();
        cached = { at: Date.now(), pending: lookup };
        this.lookups.set(key, cached);
      }
      if (cached.pending) {
        const result = await cached.pending;
        if (this.lookups.get(key) === cached) this.lookups.set(key, result);
        cached = result;
      }
      p.puuid = cached.puuid || null;
    }));
    return { api, self, phase, lobby, players };
  }
  owned(lobby) { return lobby?.gameConfig?.isCustom && lobby.gameConfig.customLobbyName === this.lobbyName && lobby.localMember?.isLeader; }
  async status() {
    const c = await this.context();
    const owned = this.owned(c.lobby);
    return { match: this.plan.match, phase: c.phase, owned: !!owned, expired: Date.now() >= this.plan.expiresAt, lobbyName: owned ? this.lobbyName : null,
      ...inspect(c.players, owned ? c.lobby : null, this.invited) };
  }
  async act(action) {
    if (this.busy) throw Error('Önceki işlem devam ediyor.');
    this.busy = true;
    try {
      validate(this.plan);
      const c = await this.context();
      if (!['None', 'Lobby'].includes(c.phase)) throw Error('Maç, şampiyon seçimi veya eşleştirme sürerken lobi değiştirilemez.');
      if (action === 'create') {
        if (this.owned(c.lobby)) return { message: 'Bu maçın lobisi zaten açık.' };
        if (c.lobby || c.phase !== 'None') throw Error('Önce mevcut lobiden LoL içinde ayrıl. Açık lobin otomatik kapatılmaz.');
        const queues = await c.api('GET', '/lol-game-queues/v1/queues');
        const queue = queues.find(q => q.isCustom && q.mapId === 11 && q.gameMode === 'CLASSIC' && q.pickMode === 'TournamentPickStrategy' && q.queueAvailability === 'Available');
        if (!queue) throw Error('Turnuva draftı şu anda LoL istemcisinde kullanılamıyor.');
        await c.api('POST', '/lol-lobby/v2/lobby', { queueId: queue.id, customGameLobby: {
          lobbyName: this.lobbyName, lobbyPassword: this.password,
          configuration: { gameMode: 'CLASSIC', mapId: 11, mutators: queue.gameTypeConfig, gameTypeConfig: queue.gameTypeConfig, spectatorPolicy: 'LobbyAllowed', teamSize: 5 },
        } });
        return { message: 'Özel lobi açıldı. Oyunculara davet gönderebilirsin.' };
      }
      if (!this.owned(c.lobby)) throw Error('Önce bu maçın özel lobisini aç.');
      if (action === 'invite') {
        if (Date.now() - this.lastInvite < 30_000) throw Error('Tekrar davet göndermeden önce 30 saniye bekle.');
        this.lastInvite = Date.now();
        const present = new Set((c.lobby.members ?? []).map(m => m.puuid));
        const invitations = c.lobby.invitations ?? [];
        for (const p of c.players) {
          if (p.self || !p.puuid || present.has(p.puuid)) continue;
          if (invitations.some(inv => inv.toPuuid === p.puuid && inv.state === 'Pending')) { this.invited[p.riotId] = 'invited'; continue; }
          try {
            const result = await c.api('POST', '/lol-lobby/v2/lobby/invitations', [{ toSummonerId: p.summonerId ?? 0, toPuuid: p.puuid }]);
            this.invited[p.riotId] = Array.isArray(result) && result.some(inv => ['Pending', 'Accepted'].includes(inv.state)) ? 'invited' : 'failed';
          } catch { this.invited[p.riotId] = 'failed'; }
        }
        return { message: 'Davetler işlendi. Eksik ve başarısız davetleri kadroda görebilirsin.' };
      }
      if (action === 'team') {
        const me = c.players.find(p => p.self);
        if (!me) throw Error('Bu maçta oyuncu değilsin. LoL içinden izleyici tarafına geçebilirsin.');
        await c.api('POST', `/lol-lobby/v2/lobby/team/${me.team === 'A' ? '100' : '200'}`);
        return { message: 'Kendi takım tarafına geçtin. Diğer oyuncular kendi taraflarına geçmeli.' };
      }
      if (action === 'start') {
        if (!inspect(c.players, c.lobby).ready) throw Error('Başlatmak için 10 kayıtlı oyuncunun da doğru takımda olması gerekiyor.');
        const result = await c.api('POST', '/lol-lobby/v1/lobby/custom/start-champ-select');
        if (result?.success === false) throw Error('LoL şampiyon seçimini başlatamadı. İstemcideki oyuncu uyarılarını kontrol et.');
        return { message: 'Şampiyon seçimi başlatıldı.' };
      }
      throw Error('Bilinmeyen işlem.');
    } finally { this.busy = false; }
  }
}
module.exports = { Engine, validate, roster, inspect };
