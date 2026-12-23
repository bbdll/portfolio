import http from 'node:http';
import fs from 'node:fs/promises';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {chromium} from 'playwright';
const dir=path.dirname(fileURLToPath(import.meta.url));
const server=http.createServer(async(req,res)=>{try{const url=new URL(req.url,'http://localhost');const file=['/poro.glb','/howling-abyss.png'].includes(url.pathname)?path.resolve(dir,'../../assets/poro',url.pathname.slice(1)):path.join(dir,url.pathname==='/'?'viewer.html':url.pathname);if(!file.startsWith(dir)&&!['/poro.glb','/howling-abyss.png'].includes(url.pathname)){res.writeHead(403).end();return;}const buf=await fs.readFile(file);res.setHeader('Content-Type',file.endsWith('.js')?'text/javascript':file.endsWith('.wasm')?'application/wasm':file.endsWith('.html')?'text/html':'application/octet-stream');res.end(buf);}catch{res.writeHead(404).end();}});
await new Promise(r=>server.listen(0,'127.0.0.1',r));
const browser=await chromium.launch({executablePath:'/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',headless:true,args:['--use-angle=swiftshader','--enable-unsafe-swiftshader']});
try{
 const page=await browser.newPage({viewport:{width:560,height:440}});page.on('pageerror',e=>console.error(e));
 await page.goto(`http://127.0.0.1:${server.address().port}`);await page.waitForFunction(()=>window.ready,{timeout:60000});
 await page.screenshot({path:'/tmp/real-poro-preview.png'});
 if(process.argv.includes('--all')||process.argv.includes('--sample')){
  const clips={idle:'Idle1',eat:'Eat',happy:'HappyLick',play:'Poro_jump.anm',sleep:'Idle1',adventure:'Run1'},meta={};
  const looks=process.argv.includes('--sample')?['yok']:['yok','atki','tac','gozluk','biyik'];
  for(const look of looks){await page.evaluate(k=>window.setLook(k),look);
   for(const [name,clip] of Object.entries(clips)){
    await page.evaluate(k=>window.setMode(k),name);
    const duration=await page.evaluate(c=>window.animations.find(x=>x.name===c).duration,clip);
    const frames=Math.max(12,Math.ceil(duration*15));const folder=path.resolve(dir,'frames',`${look}-${name}`);
    await fs.rm(folder,{recursive:true,force:true});await fs.mkdir(folder,{recursive:true});
    for(let n=0;n<frames;n++){await page.evaluate(({clip,time,duration})=>window.frame(clip,time,duration),{clip,time:n*duration/(frames-1),duration});await page.screenshot({path:path.join(folder,`${String(n).padStart(3,'0')}.png`)});}
    meta[`${look}-${name}`]={frames,duration};console.log(look,name,frames);
   }
  }
  await fs.writeFile(path.resolve(dir,process.argv.includes('--sample')?'frames/sample.json':'frames/meta.json'),JSON.stringify(meta));
 }
}finally{await browser.close();server.close();}
