// Run on the VDS after installing the combat update; idempotent channel announcement.
require('dotenv').config({quiet:true});
const {Client,GatewayIntentBits,Events}=require('discord.js');
const store=require('../src/utils/store'),combat=require('../src/features/poro-combat'),poro=require('../src/features/poro');
const client=new Client({intents:[GatewayIntentBits.Guilds]});
const timeout=setTimeout(()=>{client.destroy();process.exit(1);},60000);
client.once(Events.ClientReady,async()=>{
 try{
  const guild=await client.guilds.fetch(process.env.GUILD_ID),p=store.guild(guild.id).poro;
  if(!p?.channelId)throw Error('Poro channel not configured');
  combat.ensure(p);store.flush();
  await poro.refresh(guild);
  const channel=await guild.channels.fetch(p.channelId);
  const content='Poro savaşları yenilendi! **Öğrenmek için /poro rehber** yaz.\n\n• **/poro savas** — orman kampları, ejderler, Alamet, Kadim ve Baron.\n• **/poro canta** — 48 eşya; kuşan, geliştir veya Demirci’den üret.\n• **/poro beceriler** — tank, büyücü, kritik veya can çalma buildini kur.\n\nDüşmanın sıradaki hamlesi panelde yazıyor. Kalkanı kır, iyileşmesini buzla kes, zehri arındır, infazdan sıyrıl. Bosslar %40 canda ikinci faza geçer; fazla beklersen öfkelenir.\n\nPoro ortak: herkesin hamlesi aynı karakteri etkiler. Eski eşya ve puanlar korundu. Görseller Riot Games’in LoL dosyalarından; savaş değerleri Poro’ya özel.';
  const id=p.combat.guideMessageId;
  let message=id?await channel.messages.fetch(id).catch(e=>{if(e.code===10008)return null;throw e;}):null;
  if(message)await message.edit({content,allowedMentions:{parse:[]}});
  else message=await channel.send({content,allowedMentions:{parse:[]}});
  p.combat.guideMessageId=message.id;store.flush();console.log('PORO COMBAT GUIDE READY',message.url);
 }catch(err){console.error(err.message);process.exitCode=1;}
 finally{clearTimeout(timeout);client.destroy();}
});
client.login(process.env.DISCORD_TOKEN).catch(err=>{console.error(err.message);clearTimeout(timeout);process.exitCode=1;});
