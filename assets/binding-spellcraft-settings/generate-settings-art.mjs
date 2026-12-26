import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import crypto from 'node:crypto';
import {fileURLToPath} from 'node:url';
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
const clamp=(v,a=0,b=1)=>Math.max(a,Math.min(b,v));
const mix=(a,b,t)=>a+(b-a)*t;
const rgb=s=>s.match(/../g).map(x=>parseInt(x,16));
const hash=(x,y)=>{let n=Math.sin(x*127.1+y*311.7+19.3)*43758.5453;return n-Math.floor(n)};
const smooth=(a,b,t)=>{const n=clamp((t-a)/(b-a));return n*n*(3-2*n)};
const crcTable=Array.from({length:256},(_,n)=>{let c=n;for(let k=0;k<8;k++)c=(c&1)?0xedb88320^(c>>>1):c>>>1;return c>>>0});
function crc(b){let c=0xffffffff;for(const v of b)c=crcTable[(c^v)&255]^(c>>>8);return (c^0xffffffff)>>>0}
function chunk(n,b){let h=Buffer.alloc(8);h.writeUInt32BE(b.length);h.write(n,4);let t=Buffer.alloc(4);t.writeUInt32BE(crc(Buffer.concat([Buffer.from(n),b])));return Buffer.concat([h,b,t])}
function png(w,h,b){let ih=Buffer.alloc(13);ih.writeUInt32BE(w);ih.writeUInt32BE(h,4);ih[8]=8;ih[9]=6;let raw=Buffer.alloc(h*(w*4+1));for(let y=0;y<h;y++)b.copy(raw,y*(w*4+1)+1,y*w*4,(y+1)*w*4);return Buffer.concat([Buffer.from([137,80,78,71,13,10,26,10]),chunk('IHDR',ih),chunk('IDAT',zlib.deflateSync(raw,{level:9})),chunk('IEND',Buffer.alloc(0))])}
function tga(w,h,b){let hd=Buffer.alloc(18);hd[2]=2;hd.writeUInt16LE(w,12);hd.writeUInt16LE(h,14);hd[16]=32;hd[17]=40;let c=Buffer.from(b);for(let i=0;i<c.length;i+=4){c[i]=b[i+2];c[i+2]=b[i]}return Buffer.concat([hd,c])}
function readtga(p){let b=fs.readFileSync(p);if(b[2]!==2||b[16]!==32||!(b[17]&32)||b[0])throw Error('Unexpected TGA '+p);let w=b.readUInt16LE(12),h=b.readUInt16LE(14);let px=Buffer.from(b.subarray(18));for(let i=0;i<px.length;i+=4)[px[i],px[i+2]]=[px[i+2],px[i]];return {w,h,px}}
function render(w,h,fn,ss=4){let b=Buffer.alloc(w*h*4);for(let y=0;y<h;y++)for(let x=0;x<w;x++){let c=[0,0,0,0];for(let j=0;j<ss;j++)for(let k=0;k<ss;k++){let p=fn(x+(k+.5)/ss,y+(j+.5)/ss);let a=clamp(p[3]);for(let i=0;i<3;i++)c[i]+=p[i]*a;c[3]+=a}let i=(y*w+x)*4;if(c[3])for(let q=0;q<3;q++)b[i+q]=Math.round(clamp(c[q]/c[3],0,255));b[i+3]=Math.round(255*c[3]/(ss*ss))}return b}
const entries=[];const images={};
function save(group,name,w,h,px,extra={}){let p='runtime/'+group+'/'+name+'.tga', s='source/png/'+group+'/'+name+'.png';for(let f of [p,s])fs.mkdirSync(path.join(root,path.dirname(f)),{recursive:true});let data=tga(w,h,px);fs.writeFileSync(path.join(root,p),data);fs.writeFileSync(path.join(root,s),png(w,h,px));entries.push({id:'settings/'+group+'/'+name,file:p,source:s,width:w,height:h,blend:'BLEND',alpha:'straight',sha256:crypto.createHash('sha256').update(data).digest('hex'),...extra});images[name]={w,h,px}}
function rr(x,y,cx,cy,hx,hy,r){let qx=Math.abs(x-cx)-hx+r,qy=Math.abs(y-cy)-hy+r;return Math.hypot(Math.max(qx,0),Math.max(qy,0))+Math.min(Math.max(qx,qy),0)-r}
const states={neutral:['292c2f','535557'],game:['293a43','59717e'],twichui:['2b3d33','64816b'],override:['4a3925','ae8850'],conflict:['43282a','a55e60'],disabled:['242628','3e4143']};
for(let [name,[base,edge]] of Object.entries(states)){
 let f=rgb(base),e=rgb(edge);
 let px=render(64,64,(x,y)=>{
 let d=rr(x,y,32,31,29,28,7),shadow=rr(x,y,32,34,29,28,7);
 if(d>0)return shadow<0?[9,10,11,.78]:[0,0,0,0];
 let inside=-d,top=1-y/64,grain=(hash(Math.floor(x),Math.floor(y))-.5)*2.5;
 let c=inside<1.25?e:inside<3.3?e.map(v=>v*(.45+.45*top)):inside<5.2?f.map(v=>v*.63):f.map(v=>v+(top-.48)*11+grain);
 if(inside<1.25)c=c.map(v=>v*(.70+.5*top));
 return [...c,1]
 });
 save('keycaps',name,64,64,px,{nineSlice:{left:13,right:13,top:13,bottom:13},semantic:name});
}
for(const [name,hex,mode] of [['selected','c49c60','ring'],['focus','d3b782','ring'],['hover','d8c29b','wash'],['pressed','08090a','wash']]){
 let c=rgb(hex),px=render(64,64,(x,y)=>{let d=rr(x,y,32,31,29,28,7);if(d>0)return [0,0,0,0];let a=mode==='ring'?(-d<2.2?.94:-d<3.4?.22:0):name==='pressed'?.22:.085;return [...c,a]});
 save('keycaps',name,64,64,px,{nineSlice:{left:13,right:13,top:13,bottom:13},overlay:true});
}
// Original mouse silhouette with readable wheel channel and buttons; generic device, no logos.
let mouse=render(64,128,(x,y)=>{
 let d=rr(x,y,32,64,27,56,23);if(d>0)return [0,0,0,0];let dep=-d;
 if(dep<1.5)return [119,106,83,1];
 if(dep<3.5)return [32,32,31,1];
 if(y<59&&Math.abs(x-32)<.8||Math.abs(y-59)<.8)return [115,105,87,1];
 let wheel=rr(x,y,32,34,5,15,4);if(wheel<0)return [...(wheel>-1.2?[184,151,98]:[65,60,51]),1];
 let g=(hash(Math.floor(x),Math.floor(y))-.5)*2;
 return [37+8*(1-y/128)+g,39+6*(1-y/128)+g,40+4*(1-y/128)+g,1]
});
save('input','mouse_silhouette',64,128,mouse,{note:'Optional decorative orientation aid. Mouse button bindings use labeled reusable keycaps.'});
// Static library art: composited original approved particle primitives, intentionally distinct
// from live recipes; no runtime effect, timing, or art edits.
const sprite={};for(let f of fs.readdirSync(path.join(root,'source','inputs')))if(f.endsWith('.tga'))sprite[f.slice(0,-4)]=readtga(path.join(root,'source','inputs',f));
const plans={
 holy:[['corner_bloom',66,31,78,41,0,'a9702a',.66],['mist_cloud',61,34,65,30,-15,'f6b95d',.75],['micro_glint',76,23,43,43,0,'fff1c7',1],['light_core',58,36,35,35,0,'ffe2a5',1],['light_dust',31,36,18,18,0,'ffe2a5',.9],['light_dust',94,17,14,14,0,'ffe6a5',1],['light_dust',45,18,10,10,0,'fff4d9',.85]],
 fire:[['corner_bloom',62,36,90,40,0,'c74b18',.9],['flame_plume',60,33,74,53,42,'ff7726',1],['ember_streak',76,25,36,42,40,'ffc568',1],['ember_head',45,38,40,40,15,'ff8532',1],['ember_head',96,17,23,25,30,'ffd990',.92],['light_core',64,33,24,24,0,'fff0b4',.75]],
 shadow:[['corner_bloom',64,33,88,45,0,'6536a3',.75],['smoke_wisp_a',55,34,78,56,-65,'9252cf',1],['smoke_wisp_b',78,27,81,55,-55,'c08bf4',1],['light_core',54,34,21,21,0,'a675ea',.7],['light_dust',95,23,15,15,0,'dbc7ff',.7]],
 frost:[['corner_bloom',65,33,88,45,0,'277eaa',.7],['vapor_cloud',61,36,85,42,-16,'76bfe5',.8],['frost_fleck',52,34,39,39,-25,'b9efff',1],['frost_fleck',78,23,30,30,42,'d6f4ff',1],['micro_glint',88,33,25,25,0,'e8fbff',.9],['frost_fleck',29,29,17,17,20,'76c2fb',.8]],
 nature:[['corner_bloom',65,33,87,45,0,'498a34',.65],['mist_cloud',65,32,82,38,-16,'79b946',.8],['smoke_wisp_b',62,33,76,52,-62,'94cd56',.8],['pollen_mote',38,35,25,25,0,'d1e498',1],['pollen_mote',76,20,22,22,0,'d6ec92',1],['pollen_mote',92,37,16,16,0,'91e074',.9]],
 arcane:[['corner_bloom',63,31,88,46,0,'654bb0',.8],['mist_cloud',63,30,87,32,-14,'9d75e7',.8],['micro_glint',65,30,48,48,-30,'d6c5ff',1],['ember_streak',42,38,27,35,-65,'a08bff',1],['micro_glint',90,19,25,25,12,'eee3ff',.9],['light_dust',29,25,14,14,0,'b0a0f0',.75]],
 blood:[['corner_bloom',65,32,93,44,0,'9b2736',.8],['smoke_wisp_a',65,33,83,45,-70,'ac344b',.9],['light_core',61,33,45,34,0,'ef5c60',.9],['ember_head',86,25,25,25,-30,'ff8d83',.9],['light_dust',39,38,17,17,0,'fa6f70',1],['light_dust',97,35,14,14,0,'fba3a0',.9]],
 poison:[['corner_bloom',65,33,88,44,0,'518d25',.7],['vapor_cloud',64,34,87,40,-12,'91b747',.8],['venom_droplet',50,28,31,34,-20,'a7de58',1],['venom_droplet',76,35,29,31,15,'78c249',.9],['venom_droplet',94,21,17,20,23,'c7e98c',1],['light_dust',33,40,16,16,0,'bcdf71',.85]]
};
const names={holy:'Holy Filament',fire:'Ember Burst',shadow:'Shadow Wisp',frost:'Frost Glint',nature:'Verdant Curl',arcane:'Arcane Trace',blood:'Crimson Pulse',poison:'Venom Dissolve'};
function sample(im,u,v){if(u<0||v<0||u>=1||v>=1)return [0,0,0,0];let x=clamp(u*im.w-.5,0,im.w-1),y=clamp(v*im.h-.5,0,im.h-1),x0=Math.floor(x),y0=Math.floor(y),x1=Math.min(x0+1,im.w-1),y1=Math.min(y0+1,im.h-1);let out=[];for(let i=0;i<4;i++){let a=mix(im.px[(y0*im.w+x0)*4+i],im.px[(y0*im.w+x1)*4+i],x-x0);let b=mix(im.px[(y1*im.w+x0)*4+i],im.px[(y1*im.w+x1)*4+i],x-x0);out.push(mix(a,b,y-y0));}return out}
function compositeThumb(plan){let px=Buffer.alloc(128*64*4);for(let y=0;y<64;y++)for(let x=0;x<128;x++){let c=[0,0,0],alpha=0;for(let [id,cx,cy,w,h,deg,tint,a] of plan){let rad=deg*Math.PI/180,dx=x+.5-cx,dy=y+.5-cy;let u=(dx*Math.cos(rad)+dy*Math.sin(rad))/w+.5,v=(-dx*Math.sin(rad)+dy*Math.cos(rad))/h+.5;let p=sample(sprite[id],u,v),co=rgb(tint);let sa=p[3]/255*a;let val=p[0]/255;for(let k=0;k<3;k++)c[k]=co[k]*val*sa+c[k]*(1-sa);alpha=sa+alpha*(1-sa)}let feather=smooth(2,8,Math.min(x,y,127-x,63-y));let i=(y*128+x)*4;for(let k=0;k<3;k++)px[i+k]=alpha?Math.round(clamp(c[k]/alpha,0,255)):0;px[i+3]=Math.round(clamp(alpha*feather)*255)}return px}
for(let [id,plan] of Object.entries(plans))save('effect-library',id,128,64,compositeThumb(plan),{recipeId:'spellcraft.'+id,displayName:names[id],staticOnly:true,sourcePrimitives:[...new Set(plan.map(x=>x[0]))]});
const manifest={version:'1.0',scope:'settings-only',runtimeFormat:'uncompressed 32-bit top-origin TGA, straight alpha, power of two',sourceNote:'Static library thumbnails are compositions of the 14 unchanged approved elemental particle source textures. Not animation frames. Existing runtime art and recipes remain authoritative.',assets:entries};
fs.writeFileSync(path.join(root,'asset-manifest.json'),JSON.stringify(manifest,null,2));
// Proof sheet with neutral backing and 1x / 2x display. Keycap rows semantic + overlays.
let W=640,H=420,proof=Buffer.alloc(W*H*4);
for(let i=0;i<proof.length;i+=4){proof[i]=21;proof[i+1]=23;proof[i+2]=25;proof[i+3]=255}
function blit(im,x,y,w,h){for(let j=0;j<h;j++)for(let k=0;k<w;k++){let p=sample(im,(k+.5)/w,(j+.5)/h),i=((y+j)*W+x+k)*4,a=p[3]/255;for(let z=0;z<3;z++)proof[i+z]=Math.round(mix(proof[i+z],p[z],a))}}
Object.keys(states).forEach((n,i)=>{blit(images[n],20+i*100,10,64,64);blit(images[n],36+i*100,80,32,32)});
['selected','focus','hover','pressed'].forEach((n,i)=>{blit(images.neutral,20+i*76,124,64,64);blit(images[n],20+i*76,124,64,64)});
blit(images.mouse_silhouette,364,118,40,80);
Object.keys(plans).forEach((n,i)=>{let x=16+(i%4)*156,y=215+Math.floor(i/4)*94;blit(images[n],x,y,128,64);blit(images[n],x+38,y+64,48,24)});
fs.writeFileSync(path.join(root,'preview','artwork-proof.png'),png(W,H,proof));
console.log('Generated '+entries.length+' candidate textures');
