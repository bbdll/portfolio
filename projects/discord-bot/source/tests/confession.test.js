const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
process.env.BOT_DB_FILE = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'confession-test-')), 'db.json');
const { ChannelType } = require('discord.js');
const [confess, setup] = require('../src/commands/confession');
const store = require('../src/utils/store');
let serial = 0;
function fixture() {
 const sent = [], replies = [];
 const guildId = `g${++serial}`;
 const channel = { id: 'confess', guildId, type: ChannelType.GuildText, permissionsFor: () => ({has: () => true}), send: async (p) => sent.push(p) };
 const i = { guildId, user: {id:'author-secret'}, member: {}, memberPermissions: {has:()=>true}, options: {getString:()=> 'Bir itiraf @everyone',getChannel:()=>channel}, guild: {members:{me:{}},channels:{fetch:async()=>channel}}, deferReply: async function(p){this.deferred=true;assert.equal(p.flags,64);}, editReply:async(p)=>replies.push(p), followUp:async(p)=>replies.push(p), reply:async(p)=>replies.push(p) };
 return {i,channel,sent,replies};
}
test('anonymous publication, no pings, private receipt and cooldown', async()=>{
 const {i,sent,replies}=fixture();
 await setup.execute(i);
 await confess.execute(i);
 assert.equal(sent.length,1);
 assert.deepEqual(sent[0].allowedMentions,{parse:[]});
 assert.equal(JSON.stringify(sent).includes('author-secret'),false);
 await confess.execute(i);
 assert.equal(sent.length,1);
 assert.match(JSON.stringify(replies.at(-1)),/1 dakika/);
});
test('setup requires permission; unconfigured and inaccessible channels cannot publish',async()=>{
 const {i,channel,sent}=fixture();
 i.memberPermissions.has=()=>false;
 await setup.execute(i);
 assert.equal(store.guild(i.guildId).settings.confessionChannel,undefined);
 await confess.execute(i);
 store.guild(i.guildId).settings.confessionChannel=channel.id;
 channel.permissionsFor=()=>({has:()=>false});
 await confess.execute(i);
 assert.equal(sent.length,0);
});
test('failed delivery can be retried and simultaneous submissions publish once',async()=>{
 const {i,channel,sent}=fixture();
 store.guild(i.guildId).settings.confessionChannel=channel.id;
 channel.send=async()=>{throw Error('network');};
 await confess.execute(i);
 assert.equal(store.guild(i.guildId).confessionCooldowns[i.user.id],undefined);
 channel.send=async(p)=>sent.push(p);
 await Promise.all([confess.execute(i),confess.execute(i)]);
 assert.equal(sent.length,1);
});
