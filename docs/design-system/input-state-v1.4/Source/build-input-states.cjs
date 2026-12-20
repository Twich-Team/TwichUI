const fs=require('fs'), path=require('path'), sharp=require('sharp'),crypto=require('crypto');
const src=path.resolve(process.argv[2]||'TwichUI-Design-System-v1.0/Artwork/PNG/Controls');
const dst=path.resolve(process.argv[3]||'TwichUI-Input-State-Textures-v1.4');
const states={normal:null,hover:[114,117,113],focus:[118,150,167],invalid:[173,116,109],disabled:[51,53,53]};
const slices=['','_left','_center','_right'];
const clamp=(x,a,b)=>Math.max(a,Math.min(x,b));
function smooth(a,b,x){const t=clamp((x-a)/(b-a),0,1);return t*t*(3-2*t)}
function sha(b){return crypto.createHash('sha256').update(b).digest('hex')}
function tga(data,w,h){
 const b=Buffer.alloc(18+data.length); b[2]=2;b.writeUInt16LE(w,12); b.writeUInt16LE(h,14);b[16]=32;b[17]=0x28;
 for(let i=0;i<data.length;i+=4){b[18+i]=data[i+2];b[19+i]=data[i+1];b[20+i]=data[i];b[21+i]=data[i+3]}
 return b;
}
function decodedTga(b){let buf=Buffer.alloc(b.length-18);for(let i=0;i<buf.length;i+=4){buf[i]=b[20+i];buf[i+1]=b[19+i];buf[i+2]=b[18+i];buf[i+3]=b[21+i]}return buf}
function recolor(data,w,h,suffix,target){
 const out=Buffer.from(data);
 if(!target)return out;
 for(let y=0;y<h;y++)for(let x=0;x<w;x++){
  const i=(y*w+x)*4,a=data[i+3];
  if(a<=32) continue;
  // Only recolor the original rim's specular pixels; no new alpha, contour,
  // outer or inner halo, or fill tint. The center slice has no side borders.
  const inBand=y<13||y>=h-13||((suffix===''||suffix==='_left')&&x<14)||((suffix===''||suffix==='_right')&&x>=w-14);
  if(!inBand)continue;
  const luminance=.2126*data[i]+.7152*data[i+1]+.0722*data[i+2];
  const strength=smooth(40,64,luminance);
  if(strength===0)continue;
  for(let ch=0;ch<3;ch++){
   let material=target[ch]+clamp((luminance-80)*.15,-6,6);
   out[i+ch]=Math.round(clamp(data[i+ch]*(1-strength)+material*strength,0,255));
  }
 }
 return out;
}
(async()=>{
 for(const d of ['PNG/Controls','Textures/Controls','QA'])fs.mkdirSync(path.join(dst,d),{recursive:true});
 const manifest={name:'TwichUI Input State Textures',version:'1.4',supplements:'TwichUI Design System v1.0',status:'Format and artwork derivation verified offline; native rendering and interaction approval pending.',encoding:'Uncompressed truecolor TGA type 2; 32-bit BGRA, 8-bit straight alpha, top-left origin, power-of-two dimensions.',reference:'Reference/Approved-Input-State-Refinement-Board.png',source:'Original supplied Controls/text_field assets from v1.0.',states:{normal:'Reuse original text_field* assets; optional compact normal included.',hover:'text_field_hover',focus:'text_field_focus',invalid:'text_field_invalid',disabled:'text_field_disabled'},geometry:{standard:{heightPx:64,capPx:32,centerWidthPx:256},compact:{heightPx:32,capPx:16,centerWidthPx:128,usage:'optional matched set, prefiltered for very small physical controls'}},textures:{},sourceHashes:{},validation:{alphaInvariantStandard:true,interiorInvariantStandard:true,pngTgaPixelEquivalent:true,allPowerOfTwo:true}};
 let runtimeBytes=0;
 for(const suffix of slices){
  const filename='text_field'+suffix+'.png';
  const original=await sharp(path.join(src,filename)).ensureAlpha().raw().toBuffer({resolveWithObject:true});
  const {width:w,height:h}=original.info;
  manifest.sourceHashes[filename]=sha(fs.readFileSync(path.join(src,filename)));
  for(const [state,target] of Object.entries(states)){
   const recolored=recolor(original.data,w,h,suffix,target);
   for(let i=0;i<recolored.length;i+=4)if(recolored[i+3]!==original.data[i+3])throw new Error('Alpha unexpectedly changed');
   for(let y=13;y<h-13;y++)for(let x=0;x<w;x++){if((suffix===''||suffix==='_left')&&x<14)continue;if((suffix===''||suffix==='_right')&&x>=w-14)continue;const i=(y*w+x)*4;for(let k=0;k<4;k++)if(recolored[i+k]!==original.data[i+k])throw new Error('Interior unexpectedly changed');}
   for(const compact of [false,true]){
    if(state==='normal'&&!compact)continue;
    let data=recolored,ww=w,hh=h;
    if(compact){
      ww=w/2;hh=h/2;
      // Prefilter all four matched pieces consistently for smaller physical screens.
      data=await sharp(recolored,{raw:{width:w,height:h,channels:4}}).resize(ww,hh,{kernel:'lanczos3',fit:'fill'}).raw().toBuffer();
    }
    if((ww&(ww-1))||(hh&(hh-1)))throw new Error('non power of two');
    const name='text_field'+(compact?'_compact':'')+(state==='normal'?'':'_'+state)+suffix;
    const png='PNG/Controls/'+name+'.png', tex='Textures/Controls/'+name+'.tga';
    await sharp(data,{raw:{width:ww,height:hh,channels:4}}).png().toFile(path.join(dst,png));
    const b=tga(data,ww,hh);fs.writeFileSync(path.join(dst,tex),b);
    const check=await sharp(path.join(dst,png)).ensureAlpha().raw().toBuffer();
    if(!check.equals(decodedTga(b)))throw new Error('PNG/TGA mismatch '+name);
    runtimeBytes+=b.length; let amin=255,amax=0,nonzero=0;
    for(let i=3;i<data.length;i+=4){amin=Math.min(amin,data[i]);amax=Math.max(amax,data[i]);if(data[i])nonzero++;}
    manifest.textures['Controls/'+name]={file:tex,png,width:ww,height:hh,format:'uncompressed 32-bit TGA',alphaMin:amin,alphaMax:amax,opaqueOrPartialPixels:nonzero,sha256:sha(b)};
   }
  }
 }
 manifest.runtimeBytes=runtimeBytes;fs.writeFileSync(path.join(dst,'manifest.json'),JSON.stringify(manifest,null,2)+'\n');
 console.log(Object.keys(manifest.textures).length+' validated TGA/PNG pairs, '+runtimeBytes+' runtime bytes');
})();
