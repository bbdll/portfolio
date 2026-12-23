const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
process.env.BOT_DB_FILE = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'lol-lobby-')), 'db.json');
const { Engine, validate, inspect } = require('../tools/lol-lobby/engine');
const { credentials } = require('../tools/lol-lobby/lcu');
const { createServer } = require('../tools/lol-lobby/server');
const commands = require('../src/commands/lol-lobby');
const store = require('../src/utils/store');
function plan() {
  return { format: 'priv-lol-lobby', version: 1, match: 7, hostRiotId: 'Player0#TR1', expiresAt: Date.now() + 3_600_000,
    players: Array.from({ length: 10 }, (_, i) => ({ discordId: String(i), riotId: `Player${i}#TR1`, team: i < 5 ? 'A' : 'B', role: ['Top','Jungle','Mid','ADC','Support'][i % 5] })) };
}
function fixture() {
  const players = plan().players.map((p,i)=>({ gameName: `Player${i}`, tagLine: 'TR1', gameTag: 'TR1', puuid: `p${i}`, summonerId: i+1 }));
  const state = { phase: 'None', lobby: null, self: players[0], friends: players.slice(1), calls: [] };
  const api = async (method, url, body) => {
    state.calls.push({method,url,body});
    if (method === 'GET') {
      if (url.endsWith('current-summoner')) return state.self;
      if (url.endsWith('gameflow-phase')) return state.phase;
      if (url.endsWith('/friends')) return state.friends;
      if (url.startsWith('/lol-summoner/v1/alias/lookup?')) { if(state.lookup) return state.lookup(url); throw Object.assign(Error('not found'),{status:404}); }
      if (url.endsWith('/queues')) return state.queues ?? [{id:3130,isCustom:true,mapId:11,gameMode:'CLASSIC',pickMode:'TournamentPickStrategy',queueAvailability:'Available',gameTypeConfig:{id:6}}];
      if (url.endsWith('/lobby')) { if (!state.lobby) throw Object.assign(Error('missing'), {status:404}); return state.lobby; }
    }
    if (url === '/lol-lobby/v2/lobby') { state.phase = 'Lobby'; state.lobby = { gameConfig: { isCustom:true, customLobbyName: body.customGameLobby.lobbyName, customTeam100:[],customTeam200:[] }, localMember: {isLeader:true}, members: [], invitations: [] }; }
    if (url.endsWith('/invitations')) { if (body[0].toPuuid === 'p2') throw Error('offline'); return [{state:'Pending'}]; }
    if (url.endsWith('start-champ-select')) return state.startResult ?? { success:true };
    return {};
  };
  const e = new Engine(async()=>api); e.load(plan());
  return { e, state, players };
}
test('Plan rejects expiry, malformed teams, duplicate accounts and oversized role',()=>{
  assert.equal(validate(plan()).players.length,10);
  for (const change of [p=>p.expiresAt=0, p=>p.players[0].team='B', p=>p.players[1].riotId=p.players[0].riotId, p=>p.players[1].role='x'.repeat(25),p=>p.players.pop()]) { const p=plan(); change(p); assert.throws(()=>validate(p)); }
});
test('Client discovery extracts only League credentials, never Riot client credentials',()=>{
  assert.deepEqual(credentials('/Applications/LeagueClientUx --app-port=1234 --remoting-auth-token=local --riotclient-app-port=9999'),{port:1234,token:'local'});
  assert.throws(()=>credentials('RiotClientServices --app-port=1234 --remoting-auth-token=other'));
});
test('In-progress match and mismatched account block all writes',async()=>{
  const {e,state}=fixture(); state.phase='InProgress';
  for(const a of ['create','invite','team','start']) await assert.rejects(()=>e.act(a),/sürerken/);
  assert.equal(state.calls.filter(c=>c.method==='POST').length,0);
  state.phase='None'; state.self.gameName='Wrong'; await assert.rejects(()=>e.act('create'),/eşleşmiyor/);
});
test('Existing lobby is preserved; own lobby create is idempotent; expired plan blocks writes',async()=>{
  const {e,state}=fixture(); state.lobby={gameConfig:{isCustom:true,customLobbyName:'Other'}};state.phase='Lobby';
  await assert.rejects(()=>e.act('create'),/mevcut lobiden/); assert.equal(state.calls.filter(c=>c.method==='POST').length,0);
  state.lobby=null;state.phase='None'; await e.act('create'); await e.act('create');
  assert.equal(state.calls.filter(c=>c.method==='POST').length,1);
  e.plan.expiresAt=0; await assert.rejects(()=>e.act('invite'),/süresi/);
});
test('Invites only exact roster friends, skips host and joined players; failures and missing friends visible',async()=>{
  const {e,state}=fixture(); await e.act('create'); state.friends=state.friends.filter(p=>p.puuid!=='p9');
  state.friends.push({gameName:'Unrelated',gameTag:'TR1',puuid:'outsider'});
  state.lobby.members=[{puuid:'p1'}];
  await e.act('invite');
  const invited=state.calls.filter(c=>c.url.endsWith('/invitations')).map(c=>c.body[0].toPuuid);
  assert.deepEqual(invited,['p2','p3','p4','p5','p6','p7','p8']);
  const s=await e.status();assert.equal(s.players[9].state,'unresolved');assert.equal(s.players[2].state,'failed');
  await assert.rejects(()=>e.act('invite'),/30 saniye/);
});
test('Start requires every expected player on correct side and no extra players; response failure is surfaced',async()=>{
  const {e,state,players}=fixture();await e.act('create');
  await assert.rejects(()=>e.act('start'),/10 kayıtlı/);
  state.lobby.gameConfig.customTeam100=players.slice(0,5);state.lobby.gameConfig.customTeam200=players.slice(5);
  assert.equal((await e.status()).ready,true);
  const wrong=state.lobby.gameConfig.customTeam100.pop();state.lobby.gameConfig.customTeam200.push(wrong);
  await assert.rejects(()=>e.act('start'),/10 kayıtlı/);
  state.lobby.gameConfig.customTeam200.pop();state.lobby.gameConfig.customTeam100.push(wrong);
  state.lobby.gameConfig.customTeam200.push({puuid:'extra'});await assert.rejects(()=>e.act('start'),/10 kayıtlı/);
  state.lobby.gameConfig.customTeam200.pop();state.startResult={success:false};await assert.rejects(()=>e.act('start'),/başlatamadı/);
  state.startResult={success:true};await e.act('start');
});
test('Only the local player can change side; concurrent actions cannot duplicate requests',async()=>{
  const {e,state}=fixture();await e.act('create');
  const results=await Promise.allSettled([e.act('team'),e.act('team')]);assert.equal(results.filter(r=>r.status==='rejected').length,1);
  assert.equal(state.calls.filter(c=>c.url==='/lol-lobby/v2/lobby/team/100').length,1);
});
test('Local HTTP requires session token, correct host/origin; malformed JSON cannot execute actions',async()=>{
  const {e,state}=fixture();const server=createServer(e);await new Promise(r=>server.listen(0,'127.0.0.1',r));
  const root=`http://127.0.0.1:${server.address().port}`;
  try {
    const html=await (await fetch(root)).text();const token=html.match(/name="lobby-token" content="([a-f0-9]+)"/)[1];
    assert.equal((await fetch(`${root}/api/status`)).status,403);
    assert.equal((await fetch(`${root}/api/status`,{headers:{'X-Lobby-Token':token,Origin:'https://evil.test'}})).status,403);
    assert.equal(await new Promise((resolve, reject) => { const req = require('node:http').get(`${root}/api/status`, {headers:{'X-Lobby-Token':token,Host:'evil.test'}}, res => {res.resume(); resolve(res.statusCode);});req.on('error',reject); }),403);
    assert.equal((await fetch(`${root}/api/plan`,{method:'POST',headers:{'X-Lobby-Token':token,'Content-Type':'application/json'},body:'{' })).status,400);
    assert.equal((await fetch(`${root}/api/status`,{headers:{'X-Lobby-Token':token}})).status,200);
    assert.equal(state.calls.filter(c=>c.method==='POST').length,0);
  } finally {server.closeAllConnections();await new Promise(r=>server.close(r));}
});
test('Discord export requires host/admin, active LoL match and complete unique roster',async()=>{
  const p=plan();const g=store.guild('lobby-test');g.lolProfiles=Object.fromEntries(p.players.map(p=>[p.discordId,{riotId:p.riotId}]));
  const m={number:7,game:'lol',status:'playing',hostId:'0',teams:{A:['0','1','2','3','4'],B:['5','6','7','8','9']},assign:{}};g.matches.one=m;
  assert.equal(commands.makePlan(g,m,'0').players.length,10);
  g.lolProfiles['9'].riotId=g.lolProfiles['8'].riotId;assert.throws(()=>commands.makePlan(g,m,'0'),/aynı Riot/);g.lolProfiles['9'].riotId='Player9#TR1';
  const replies=[];const i={guildId:'lobby-test',guild:{ownerId:'owner'},user:{id:'2'},memberPermissions:{has:()=>false},options:{getInteger:()=>7},reply:async p=>replies.push(p)};
  await commands[1].execute(i);assert.equal(replies.at(-1).files,undefined);
  i.user.id='0';await commands[1].execute(i);assert.equal(replies.at(-1).files.length,1);assert.equal(replies.at(-1).flags,64);
});

test('Create uses current available tournament queue; unavailable mode never sends create',async()=>{ const {e,state}=fixture();state.queues=[];await assert.rejects(()=>e.act('create'),/kullanılamıyor/);assert.equal(state.calls.filter(c=>c.method==='POST').length,0);delete state.queues;await e.act('create');const call=state.calls.find(c=>c.method==='POST');assert.equal(call.body.queueId,3130);assert.deepEqual(call.body.customGameLobby.configuration.gameTypeConfig,{id:6}); });

test('Non-friend Riot ID lookup enables direct invite, caches results and rejects mismatched identity',async()=>{
  const {e,state}=fixture();state.friends=state.friends.filter(p=>p.puuid!=='p9');
  state.lookup=()=>({alias:{gameName:'Player9',tagLine:'TR1'},puuid:'p9'});
  await e.act('create');await e.act('invite');
  assert.ok(state.calls.some(c=>c.url.endsWith('/invitations')&&c.body?.[0]?.toPuuid==='p9'));
  await e.status();assert.equal(state.calls.filter(c=>c.url.startsWith('/lol-summoner/v1/alias/lookup?')).length,1);
  e.load(plan());state.lookup=()=>({alias:{gameName:'Different',tagLine:'TR1'},puuid:'wrong'});
  assert.equal((await e.status()).players[9].state,'unresolved');
  assert.equal((await e.status()).players[9].state,'unresolved');
  assert.equal(state.calls.filter(c=>c.url.startsWith('/lol-summoner/v1/alias/lookup?')).length,2);
});
