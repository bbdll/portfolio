const fs = require('node:fs');
const path = require('node:path');
module.exports = function visual(p) {
  const battle=p.combat?.battle;
  const combatMode=battle ? (battle.animationUntil>Date.now()?battle.animation:'combat-idle') : p.combatReaction?.until>Date.now()?p.combatReaction.mode:null;
  const combatLook=p.accessory==='bıyık'?'biyik':(p.accessory??'yok');
  if(combatMode){
    const file=path.join(__dirname,'../../assets/poro/battle',`${combatLook}-${combatMode}.gif`);
    if(fs.existsSync(file))return {attachment:file,name:'poro-battle.gif'};
  }
  const mode = p.combat?.battle ? 'idle' : p.trip ? 'adventure' : p.sleepUntil ? 'sleep' : p.reaction?.until > Date.now() ? p.reaction.mode : 'idle';
  const look = p.accessory === 'bıyık' ? 'biyik' : p.accessory;
  const big = p.xp >= 400 ? 'big-' : '';
  const file = path.join(__dirname, '../../assets/poro', `${big}${look}-${mode}.gif`);
  if (fs.existsSync(file)) return { attachment: file, name: 'poro.gif' };
  return { attachment: path.join(__dirname, '../../assets/poro/preview.png'), name: 'poro.png' };
};
