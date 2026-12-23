const { randomUUID, randomInt } = require('node:crypto');
const {ActionRowBuilder,ButtonBuilder,ButtonStyle}=require('discord.js');
const store=require('../utils/store');
const state=require('./poro-state');
const ui=require('../utils/ui');
const {say,fail,shuffle}=require('../utils/helpers');
// Poro yuvamızın kurallarını öğreten küçük, API'siz oyun.
const questions=[
 ['Braum’un kalkanı aslında nedir?', 'Büyülü bir kasa kapısı', 'Dev bir tava', 'Bir gemi yelkeni'],
 ['Ahri kaç kuyruklu tilki olarak bilinir?', 'Dokuz', 'Yedi', 'Üç'],
 ['Sihirdar Vadisi’nde maçı kazanmak için neyi yıkarsınız?', 'Rakibin Nexus’unu', 'Sadece Baron’u', 'Kendi inhibitörünüzü'],
 ['Braum hangi bölgenin kahramanıdır?', 'Freljord', 'Zaun', 'Bilgewater'],
 ['Nexus’u kaç kule korur?', 'İki', 'Üç', 'Beş'],
 ['Sihirdar Vadisi’nde bir takım kaç oyuncudur?', 'Beş', 'Altı', 'Dört'],
 ['LoL’de eşya almak için hangi kaynak kullanılır?', 'Altın', 'Mana', 'Zırh'],
 ['Ormanda hangi ikili tarafsız canavarlardır?', 'Baron ve ejderler', 'Ahri ve Braum', 'Kule ve inhibitör'],
 ['Poro’nun günlük kavanoz ödülü kaç kurabiye?', '5', '2', '10'],
 ['Poro’nun macerası ne kadar sürer?', '30 dakika', '2 saat', '5 dakika'],
 ['Maceralar hangi seviyede açılır?', '3. seviye', '5. seviye', '10. seviye'],
 ['Poro hangi huydayken kartopundan daha çok neşe kazanır?', 'Oyuncu', 'Obur', 'Uysal'],
 ['Hangi huy kurabiyeden daha fazla tokluk kazandırır?', 'Obur', 'Oyuncu', 'Uysal'],
 ['Poro’nun uykusu ne kadar sürer?', '2 saat', '30 dakika', '8 saat'],
 ['Tüylerini taramak hangi ihtiyacını giderir?', 'Temizlik', 'Tokluk', 'Kurabiye'],
 ['Aksesuarlar nasıl açılır?', 'Maceraya çıkarak', 'İsmini değiştirerek', 'Poro’yu uyutarak'],
 ['Günlük ortak hedeflerin ödülü nedir?', '20 kurabiye + 50 XP', '5 kurabiye', 'Bir seviye kaybı'],
 ['Poro maceraya ne sıklıkla çıkabilir?', '6 saatte bir', '5 dakikada bir', 'Haftada bir'],
 ['Sevildiğinde daha çok neşelenen Poro’nun huyu hangisi?', 'Uysal', 'Obur', 'Oyuncu'],
 ['Başarılı bakım kaç dostluk XP kazandırır?', '10 XP', '1 XP', '100 XP'],
];
async function open(i){
 const p=state.get(i.guildId);
 if(i.channelId!==p.channelId)return say(i,fail(`Soru çözmek için <#${p.channelId}> kanalına gel.`));
 const u=(p.users[i.user.id]??={points:0,lastCare:0,lastDaily:0});
 const nextQuiz=(u.lastQuiz??0)+15*60_000;
 if(Date.now()<nextQuiz)return say(i,fail(`Yeni soru <t:${Math.floor(nextQuiz/1000)}:R> açılır. Sorular arasında 15 dakika bekle.`));
 const q=questions[randomInt(questions.length)],options=shuffle(q.slice(1));
 const quiz={id:randomUUID().slice(0,8),question:q[0],options,correct:options.indexOf(q[1]),expiresAt:Date.now()+120000};
 u.quiz=quiz;u.lastQuiz=Date.now();store.save();
 return say(i,{embeds:[ui.panel({title:q[0],description:'**2 kurabiye ve 5 XP** · 2 dakika · Tek cevap'})],components:[new ActionRowBuilder().addComponents(options.map((label,n)=>new ButtonBuilder().setCustomId(`e:quiz:${i.user.id}:${quiz.id}:${n}`).setLabel(label).setStyle(ButtonStyle.Secondary)))],allowedMentions:{parse:[]}});
}
async function answer(i,[owner,id,choice]){
 if(i.user.id!==owner)return say(i,fail('Bu soru başka bir oyuncuya ait.'));
 const p=state.get(i.guildId),u=p.users[owner],q=u?.quiz;
 if(!q||q.id!==id||q.answered||q.expiresAt<Date.now())return say(i,fail('Bu soru yanıtlanmış veya süresi dolmuş.'));
 if(!['0','1','2'].includes(choice))return;
 q.answered=true;const correct=Number(choice)===q.correct;
 if(correct){p.biscuits+=2;p.xp+=5;u.quizWins=(u.quizWins??0)+1;p.log='Doğru cevap: +2 kurabiye ve +5 XP.';state.contribute(p,owner,'quizzes');p.reaction={mode:'happy',until:Date.now()+20000};}
 store.save();
 await i.update({embeds:[ui.panel({title:correct?'Doğru!':'Bu sefer olmadı',description:correct?p.log:`Doğru cevap: **${q.options[q.correct]}**.`})],components:[],allowedMentions:{parse:[]}});
 return true;
}
module.exports={open,answer};
