// Riot's original Howling Abyss illustration, cropped around the bridge.
export async function backdrop(THREE) {
 const image=await new Promise((resolve,reject)=>{const img=new Image();img.onload=()=>resolve(img);img.onerror=reject;img.src='/howling-abyss.png';});
 const c=document.createElement('canvas');c.width=560;c.height=440;const x=c.getContext('2d');
 const height=840,width=height*c.width/c.height;
 x.drawImage(image,550,0,width,height,0,0,c.width,c.height);
 const shade=x.createLinearGradient(0,0,0,440);shade.addColorStop(0,'rgba(4,16,32,.03)');shade.addColorStop(1,'rgba(4,16,32,.20)');x.fillStyle=shade;x.fillRect(0,0,560,440);
 const texture=new THREE.CanvasTexture(c);texture.colorSpace=THREE.SRGBColorSpace;return texture;
}
