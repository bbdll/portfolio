/* Procedural scene. No image, video, bitmap or font assets. */
(()=>{
const canvas=document.getElementById('scene'),ctx=canvas.getContext('2d',{alpha:false});
const mask=document.createElement('canvas');mask.width=400;mask.height=320;const m=mask.getContext('2d',{willReadFrequently:true});
function shape(path,color){m.fillStyle=color;m.fill(new Path2D(path))}
// Angular silhouette, face plate, concentric eyes and broken shoulders.
shape('M18 145 58 85 5 20 116 60 94 4 166 46 202 7 221 50 328 5 291 72 399 42 322 111 382 113 310 156 363 203 289 176 252 237 218 191 176 205 132 177 79 230 89 163 35 192 59 144Z','#eb1839');
shape('M123 130 268 93 276 174 224 232 174 207 139 176Z','#020303');
shape('M143 127 264 104 253 172 157 182Z','#6dff6a');
shape('M149 144 170 123 194 145 181 172 156 166Z','#030404');
shape('M211 127 238 110 258 139 240 168 212 158Z','#030404');
function eye(x,y,rx,ry){m.fillStyle='#4ce3b9';m.beginPath();m.ellipse(x,y,rx,ry,-.15,0,Math.PI*2);m.fill();m.fillStyle='#030404';m.beginPath();m.ellipse(x,y,rx-4,ry-4,-.15,0,Math.PI*2);m.fill();m.fillStyle='#d9ffe5';m.beginPath();m.ellipse(x,y,rx-8,ry-8,-.15,0,Math.PI*2);m.fill()}
eye(177,148,11,18);eye(235,138,20,26);
shape('M173 191 187 188 195 194 207 185 224 181 208 193 198 201 188 193Z','#dcffe7');
m.strokeStyle='#d1f5d9';m.lineWidth=2.7;m.beginPath();m.moveTo(182,193);m.lineTo(193,188);m.lineTo(200,194);m.lineTo(212,184);m.stroke();
shape('M171 218 207 235 224 216 247 235 301 237 257 274 282 318 208 292 177 317 165 272 111 291 135 246Z','#b9142f');
shape('M188 232 209 244 225 232 222 250 198 259Z','#5fd65a');
// Sample the geometric mask into sparse binary characters.
const pixels=m.getImageData(0,0,400,320).data,cells=[];
const noise=n=>{const v=Math.sin(n*127.1+311.7)*43758.5453123;return v-Math.floor(v)};
for(let y=0;y<320;y+=4)for(let x=0;x<400;x+=3){const p=(y*400+x)*4;if(pixels[p+3]&&Math.max(pixels[p],pixels[p+1],pixels[p+2])>35)cells.push({x,y,r:pixels[p],g:pixels[p+1],b:pixels[p+2],n:noise(x*7+y*11)})}
let w=0,h=0,dpr=1,raf=0,last=0,time=0,pulse=0,hover=false,hoverMix=0,cutStart=0,cutProgress=0,cutDone=null,pointer={x:0,y:0,px:-1000,py:-1000};
const reduced=matchMedia('(prefers-reduced-motion: reduce)');
function enabled(){return document.body.dataset.motion!=='off'&&!reduced.matches&&!document.hidden}
function resize(){w=innerWidth;h=innerHeight;dpr=Math.min(devicePixelRatio||1,2);canvas.width=Math.round(w*dpr);canvas.height=Math.round(h*dpr);canvas.style.width=w+'px';canvas.style.height=h+'px';ctx.setTransform(dpr,0,0,dpr,0,0);start()}
function line(points,color,width){ctx.strokeStyle=color;ctx.lineWidth=width;ctx.beginPath();points.forEach((p,i)=>i?ctx.lineTo(...p):ctx.moveTo(...p));ctx.stroke()}
const fragments=['<>','/','+','::','{','}',':','x'];
function frameEdges(t){
const splash=document.body.dataset.screen==='splash',depth=Math.min(w,h)*(splash?.19:.09),pull=cutStart?Math.pow(cutProgress,1.6):0;
ctx.save();ctx.lineCap='round';
function point(side,u,d){let x,y;if(side===0){x=d;y=u*h}else if(side===1){x=w-d;y=u*h}else if(side===2){x=u*w;y=d}else{x=u*w;y=h-d}
const dx=x-pointer.px,dy=y-pointer.py,dist=Math.hypot(dx,dy);if(enabled()&&dist<155){const force=Math.pow(1-dist/155,2)*75;x+=dx/Math.max(dist,1)*force;y+=dy/Math.max(dist,1)*force}
return [x+(w*.5-x)*pull,y+(h*.46-y)*pull];}
for(let side=0;side<4;side++){
for(let strand=0;strand<22;strand++){
const n=noise(side*43+strand*11),phase=t*(.23+n*.19)+side*1.7;
const points=[];
for(let k=0;k<=68;k++){const u=k/68;
const fold=Math.sin(u*12+phase)+.45*Math.sin(u*25-phase*.7);
const d=depth*(.29+strand*.019+fold*(.18+.09*Math.sin(strand*.2))+Math.sin(u*18+strand*.29-phase)*.09);
points.push(point(side,u,d));}
const green=strand%7<3;
const colour=green?'65,207,81':'233,36,84';
ctx.beginPath();points.forEach(([x,y],i)=>i?ctx.lineTo(x,y):ctx.moveTo(x,y));ctx.lineWidth=strand%8===0?1.5:.6;ctx.strokeStyle=`rgba(${colour},${.14+n*.35})`;ctx.stroke();
// Bright packets travel along each filament, with a short luminous tail.
const travel=(t*(.055+n*.045)+n)%1,index=Math.floor(travel*67);
ctx.beginPath();for(let k=Math.max(0,index-3);k<=index;k++){const [x,y]=points[k];k===Math.max(0,index-3)?ctx.moveTo(x,y):ctx.lineTo(x,y)}ctx.strokeStyle=`rgba(${colour},.85)`;ctx.lineWidth=1.2;ctx.stroke();
const [px,py]=points[index];ctx.fillStyle=green?'#b4edbe':'#f48aab';ctx.fillRect(px-1,py-1,2,2);
if(strand%5===0){ctx.font='8px monospace';ctx.fillStyle=`rgba(${colour},.65)`;ctx.fillText(fragments[(strand+side)%fragments.length],px+5,py-5)}
if(strand%4===0){for(let j=0;j<7;j++){const pos=Math.floor(noise(j*31+strand*13+side)*67),[x,y]=points[pos];const shimmer=.15+Math.pow(Math.max(0,Math.sin(t*1.2+j*7+n*18)),14)*.65;ctx.fillStyle=`rgba(216,246,212,${shimmer})`;ctx.fillRect(x,y,1.5,1.5)}}
}
}
ctx.restore();
}
function entity(t){const size=Math.min(w*1.02,h*1.04,880),scale=size/400,ox=(w-size)/2,oy=h*.48-size*.32;const cycle=t%4.8,glitch=cycle>3.5&&cycle<4.55,amount=glitch?42*(1-hoverMix):0,drift=Math.sin(t*.45)*2;ctx.save();ctx.translate(ox+pointer.x*2,oy+drift);ctx.font=`700 ${Math.max(4,4.9*scale)}px monospace`;ctx.textBaseline='top';
for(const c of cells){if(c.y>216)continue;const row=Math.floor(c.y/18),rowShift=glitch&&(row%3===Math.floor(t*5)%3)?(noise(row+Math.floor(t*8))-.5)*amount:0;const dissolve=(!hover&&t%12>11.6&&c.n<.22);if(dissolve)continue;const flicker=.95+.05*Math.sin(c.n*60+t*.9),alpha=(.86+c.n*.14)*flicker;const sparkle=c.r>c.g&&Math.pow(Math.max(0,Math.sin(t*1.4+c.n*530)),38)>.74;ctx.fillStyle=sparkle?'#d8f6d4':c.r>c.g?`rgba(233,36,84,${alpha})`:c.g>c.r*1.2?`rgba(65,207,81,${alpha})`:'#d8f6d4';const scan=Math.abs(c.y-((t*62)%235));if(hoverMix>0&&scan<9){ctx.fillStyle=`rgba(216,246,212,${hoverMix*.8+.2})`}const glyph=(c.n+Math.floor(t*1.6+c.n*7))%2<1?'0':'1';let gx=c.x*scale+rowShift+Math.sin(t*1.6+row*.4)*3,gy=c.y*scale+Math.sin(t*.8+c.x*.025)*2;
if(cutStart){const burst=Math.min(1,cutProgress*2.2),pull=Math.max(0,(cutProgress-.38)/.62);gx+=(c.n-.5)*burst*160;gy+=Math.sin(c.n*70)*burst*90;gx+=(size*.5-gx)*pull;gy+=(size*.3-gy)*pull;ctx.globalAlpha=Math.max(0,1-cutProgress*1.2)}
ctx.fillText(glyph,gx,gy);ctx.globalAlpha=1;
if(glitch&&c.n>.78){ctx.fillStyle='rgba(65,207,81,.3)';ctx.fillText(glyph,c.x*scale-10,c.y*scale+1)}
}
// Sparkles are scarce points and small crosses, never full-frame flashes.
for(let i=0;i<76;i++){const n=noise(i+40),phase=(t*(.2+n*.16)+n*12)%1,brightness=Math.pow(Math.max(0,Math.sin(phase*Math.PI)),10);if(brightness<.05)continue;const x=(noise(i*3+4)*440-20)*scale,y=(noise(i*9+8)*350-15)*scale;ctx.fillStyle=`rgba(${i%5===0?'216,246,212':'233,36,84'},${brightness*.65})`;ctx.fillRect(x,y,1.2,1.2);if(i%7===0){ctx.fillRect(x-2,y,5,.65);ctx.fillRect(x,y-2,.65,5)}}
ctx.restore();
// Disconnected numeric fragments drift in the silhouette's immediate space.
ctx.font='8px monospace';for(let i=0;i<13;i++){const n=noise(i*33);ctx.fillStyle=`rgba(${i%3?'233,36,84':'65,207,81'},.32)`;ctx.fillText(i%2?'01':'10',ox+(n*1.1-.05)*size,oy+noise(i*53)*size*.8+Math.sin(t*.5+i)*5)}
}
function render(t){hoverMix+=((hover&&!cutStart?1:0)-hoverMix)*.12;cutProgress=cutStart?Math.min(1,(performance.now()-cutStart)/1800):0;ctx.fillStyle='#10051e';ctx.fillRect(0,0,w,h);const glow=ctx.createRadialGradient(w*.52,h*.42,0,w*.52,h*.42,w*.65);glow.addColorStop(0,'#340024');glow.addColorStop(.65,'#140926');glow.addColorStop(1,'#10051e');ctx.fillStyle=glow;ctx.fillRect(0,0,w,h);frameEdges(t);if(document.body.dataset.screen==='splash'){entity(t);}const split=t%9.4>8.9&&t%9.4<9.15||pulse>0;if(split&&enabled()){for(let i=0;i<3;i++){const y=Math.floor(noise(i+Math.floor(t*3))*h),height=2+i*2;ctx.drawImage(canvas,0,y*dpr,w*dpr,height*dpr,(i%2?-1:1)*(8+i*4),y,w,height);ctx.fillStyle=i%2?'rgba(39,220,72,.10)':'rgba(230,13,46,.13)';ctx.fillRect(0,y,w,height)}}
// Sparse peripheral sparkle echoes.
for(let i=0;i<36;i++){const x=noise(i*81)*w,y=noise(i*72)*h;if(x>w*.16&&x<w*.84&&y>h*.13&&y<h*.87)continue;const a=Math.pow(Math.max(0,Math.sin(t*.6+i*11)),12)*.5;ctx.fillStyle=`rgba(${i%5?'222,38,70':'94,238,114'},${a})`;ctx.fillRect(x,y,1.2,1.2)}
}
function tick(now){if(cutStart&&(!enabled()||now-cutStart>=1800)){const done=cutDone;cutStart=0;cutProgress=0;cutDone=null;hover=false;done?.()}raf=0;if(document.hidden)return;if(now-last>32||!enabled()){const dt=Math.min((now-last)/1000,.06);if(enabled()){time+=dt;pulse=Math.max(0,pulse-dt)}last=now;render(time)}if(enabled())raf=requestAnimationFrame(tick)}
function start(){if(!raf)raf=requestAnimationFrame(tick)}
window.addEventListener('scene-enter',e=>{if(cutStart)return;if(!enabled()){e.detail.done();return}cutStart=performance.now();cutDone=e.detail.done;start()});
window.addEventListener('resize',resize);window.addEventListener('scene-pulse',()=>{pulse=.22;start()});document.addEventListener('visibilitychange',()=>{last=performance.now();if(document.hidden){cancelAnimationFrame(raf);raf=0}else start()});
new MutationObserver(start).observe(document.body,{attributes:true,attributeFilter:['data-motion','data-screen']});reduced.addEventListener('change',start);
document.addEventListener('pointermove',e=>{pointer.px=e.clientX;pointer.py=e.clientY;pointer.x=(e.clientX/w-.5);pointer.y=e.clientY/h-.5;hover=!!e.target.closest('#enter')},{passive:true});
document.addEventListener('pointerleave',()=>{pointer.px=-1000;pointer.py=-1000;hover=false});
resize();
})();
