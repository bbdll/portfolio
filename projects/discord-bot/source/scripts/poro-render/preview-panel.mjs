import fs from 'node:fs/promises';
import os from 'node:os';
import path from 'node:path';
import {createRequire} from 'node:module';
import {fileURLToPath} from 'node:url';
import {chromium} from 'playwright';
const dir=path.dirname(fileURLToPath(import.meta.url)),root=path.resolve(dir,'../..'),require=createRequire(import.meta.url);
process.env.BOT_DB_FILE=path.join(await fs.mkdtemp(path.join(os.tmpdir(),'poro-preview-')),'db.json');
const state=require('../../src/features/poro-state'),poro=require('../../src/features/poro');
const p=state.get('preview');Object.assign(p,{food:24,joy:69,energy:40,clean:76,biscuits:18,xp:165,accessory:'atki',unlocked:['yok','atki'],log:'Kurabiyeyi tek lokmada yuttu.'});
p.community.cares=6;p.community.helpers=['a','b'];p.community.quizzes=1;
const combat=require('../../src/features/poro-combat'),combatUI=require('../../src/features/poro-combat-ui');
const fighter=combat.ensure(p);fighter.inventory={weapon_rare:1,armor_common:2,charm_epic:1};fighter.equipped={weapon:'weapon_rare',armor:'armor_common',charm:'charm_epic'};fighter.shards=12;combat.learn(p,'power');
const mode=process.argv.find(v=>v.startsWith('--mode='))?.slice(7)??'home';
if(mode==='battle'){p.xp=4900;p.food=80;p.energy=80;combat.start(p,'baron');let b=fighter.battle;combat.turn(p,b.id,b.turn,'ice',Date.now(),n=>n-1);combat.turn(p,b.id,b.turn,'attack',Date.now(),n=>n-1);}
const data=mode==='guide'?combatUI.guide(1):mode==='forge'?combatUI.bag(p,'weapon',true):mode==='bag'?combatUI.bag(p):mode==='skills'?combatUI.skills(p,true):mode==='item'?combatUI.inspect(p,'armor_common'):mode==='loot'?combatUI.result(p,{won:true,enemy:'Uçurum Muhafızı',xp:90,cookies:8,item:'charm_epic'}):mode==='encounters'?combatUI.encounters(p):poro.render(p),esc=s=>String(s).replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const md=s=>String(s).split('\n').map(line=>{
 const body=esc(line.replace(/^(## |-# )/,'' )).replace(/\*\*(.*?)\*\*/g,'<strong>$1</strong>');
 return line.startsWith('## ')?`<h2>${body}</h2>`:line.startsWith('-# ')?`<div class="muted">${body}</div>`:`<div>${body||'&nbsp;'}</div>`;
}).join('');
const images={};
for(const file of data.files??[]){const bytes=Buffer.isBuffer(file.attachment)?file.attachment:await fs.readFile(file.attachment);images[`attachment://${file.name}`]=`data:image/${file.name.endsWith('.gif')?'gif':'png'};base64,${bytes.toString('base64')}`;}
function component(c){
 switch(c.type){
  case 17:return `<article class="card" style="border-left-color:#${c.accent_color.toString(16).padStart(6,'0')}">${c.components.map(component).join('')}</article>`;
  case 9:return `<section class="section"><div class="section-copy">${c.components.map(component).join('')}</div>${component(c.accessory)}</section>`;
  case 10:return `<div class="text">${md(c.content)}</div>`;
  case 11:return `<img class="thumb" src="${images[c.media.url]}" alt="${esc(c.description??'')}">`;
  case 12:return `<div class="gallery">${c.items.map(i=>`<img class="poro" src="${images[i.media.url]}" alt="${esc(i.description??'')}">`).join('')}</div>`;
  case 14:return '<hr>';
  case 1:return `<div class="buttons">${c.components.map(component).join('')}</div>`;
  case 2:return `<button class="${c.style===1?'primary':''}" ${c.disabled?'disabled':''}>${c.emoji?`<span>${esc(c.emoji.name)}</span> `:''}${esc(c.label)}</button>`;
  case 3:return `<div class="select">${esc(c.placeholder)}<span>⌄</span></div>`;
  default:throw Error('Unsupported component '+c.type);
 }
}
const panel=data.components.map(c=>component(c.toJSON())).join('');
const html=`<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width"><style>
*{box-sizing:border-box}body{margin:0;background:#313338;color:#dbdee1;font:14px/1.4 -apple-system,BlinkMacSystemFont,'Segoe UI',sans-serif}.channel{padding:14px 22px;border-bottom:1px solid #25272b;color:#f2f3f5;font-weight:600;font-size:16px}.note{padding:10px 22px;color:#949ba4;font-size:12px}.message{display:flex;gap:12px;margin:12px 24px 28px;align-items:flex-start}.avatar{width:36px;height:36px;border-radius:50%;background:#527e8f;color:white;display:grid;place-items:center;flex:none;font-weight:700}.message-body{min-width:0;max-width:520px;width:100%}.sender{margin-bottom:7px;color:#f2f3f5;font-weight:600}.tag{font-size:10px;color:white;background:#5865f2;border-radius:3px;padding:2px 4px;margin-left:4px}.card{border:1px solid #42464d;border-left:3px solid #8ab7c8;border-radius:8px;background:#2b2d31;padding:16px;overflow:hidden}h2{font-size:22px;line-height:1.2;margin:0 0 4px;color:#f2f3f5}.text{line-height:1.5;margin:8px 0}.muted{color:#aeb5bd;font-size:12px;line-height:1.5}strong{font-weight:650;color:#f2f3f5}.gallery{display:flex;gap:4px;margin:12px 0}.gallery .poro{flex:1;width:0;margin:0;object-fit:cover;aspect-ratio:1.27}.thumb{width:68px;height:68px;border-radius:5px;flex:none;image-rendering:auto}.poro{display:block;width:100%;border-radius:5px;margin:12px 0}.section{display:flex;gap:16px;align-items:center;justify-content:space-between;min-width:0;margin:0}.section-copy{min-width:0;flex:1}.section .text{margin:7px 0}hr{border:0;height:1px;background:#42464d;margin:14px 0}.buttons{display:flex;flex-wrap:wrap;gap:8px;margin:8px 0}.buttons .select{flex:1}button{border:0;background:#4e5058;color:#f2f3f5;border-radius:4px;min-height:34px;font-size:12px;font-weight:600;padding:7px 14px;white-space:nowrap;flex:none}.primary{background:#5865f2}button:disabled{opacity:.45}button span{margin-right:2px}.select{display:flex;justify-content:space-between;gap:8px;padding:9px 12px;background:#1e1f22;border:1px solid #4e5058;border-radius:4px;font-size:13px}.select span{font-size:16px}.section:has(h2){margin-top:-4px;margin-bottom:8px}.section:has(h2) button{min-height:30px;padding:5px 10px;font-size:11px}@media(max-width:450px){.message{margin:10px 10px 22px;gap:8px}.avatar{display:none}.card{padding:12px}.section{gap:10px}.section-copy{font-size:13px}button{font-size:12px;padding:7px 12px}.note{padding-left:12px}.channel{padding-left:12px}.select{font-size:12px}}
</style><div class="channel"># poro-yuvasi</div><div class="note">Panel önizlemesi · Örnek durum · VDS’ye yüklenmedi</div><div class="message"><div class="avatar">c</div><main class="message-body"><div class="sender">catalogue <span class="tag">APP</span></div>${panel}</main></div>`;
await fs.writeFile(path.join(root,`preview/poro-${mode}.html`),html);
const browser=await chromium.launch({executablePath:'/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',headless:true});
try{for(const width of [700,390]){const page=await browser.newPage({viewport:{width,height:300},deviceScaleFactor:1});await page.setContent(html);await page.evaluate(()=>Promise.all([...document.images].map(i=>i.decode())));await page.screenshot({path:path.join(root,`preview/poro-${mode}-${width}.png`),fullPage:true});await page.close();}}
finally{await browser.close();}
