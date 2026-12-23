// Offline asset build only; does not control the user's browser or connect to Discord.
import http from 'node:http';
import fs from 'node:fs/promises';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {chromium} from 'playwright';
const dir=path.dirname(fileURLToPath(import.meta.url)),root=path.resolve(dir,'../..');
const server=http.createServer(async(req,res)=>{try{
 const u=new URL(req.url,'http://localhost'),asset=['/poro.glb','/howling-abyss.png'].includes(u.pathname);
 const file=asset?path.join(root,'assets/poro',u.pathname.slice(1)):path.join(dir,u.pathname==='/'?'combat-viewer.html':u.pathname);
 if(!asset&&!file.startsWith(dir+path.sep))throw Error('path');
 const buf=await fs.readFile(file);res.setHeader('Content-Type',file.endsWith('.js')?'text/javascript':file.endsWith('.html')?'text/html':'application/octet-stream');res.end(buf);
}catch{res.writeHead(404).end();}});
await new Promise(r=>server.listen(0,'127.0.0.1',r));
const browser=await chromium.launch({executablePath:'/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',headless:true,args:['--use-angle=swiftshader','--enable-unsafe-swiftshader']});
try{
 const page=await browser.newPage({viewport:{width:560,height:440}});page.on('pageerror',e=>{throw e;});
 await page.goto('http://127.0.0.1:'+server.address().port);await page.waitForFunction(()=>window.ready);
 for(const look of ['yok','atki','tac','gozluk','biyik']){
  await page.evaluate(k=>window.setLook(k),look);
  for(const mode of ['combat-idle','strike','ice','guard','dodge','heal','hit','victory','defeat']){
   const folder=path.join(dir,'combat-frames',look+'-'+mode);await fs.rm(folder,{recursive:true,force:true});await fs.mkdir(folder,{recursive:true});
   for(let n=0;n<25;n++){
    await page.evaluate(({mode,t})=>window.combatFrame(mode,t),{mode,t:n/12});
    await page.screenshot({type:'jpeg',quality:90,path:path.join(folder,String(n).padStart(3,'0')+'.jpg')});
   }
   console.log(look,mode);
  }
 }
}finally{await browser.close();server.close();}
