const ramp=[79,128,165,187,200,207,211,213,212,210,208,206,204,202,200,198,195,192,189,186,183,179,174,168,161,153,143,131,117,101,84,64];
const clamp=(v,lo,hi)=>Math.max(lo,Math.min(hi,v));
const hash=(x,y)=>{let a=Math.imul((x&255)+1,812419)^Math.imul((y+1),736387);a=Math.imul(a^(a>>>15),0x2c1b3c6d);a=Math.imul(a^(a>>>12),0x297a2d39);return ((a^(a>>>15))>>>0)/2147483648-1};
function stroke(x,y,len){
 let a=Math.floor(x/len),f=x/len-a; f=f*f*(3-2*f);
 return (1-f)*hash(a,y)+f*hash((a+1)%(256/len),y);
}
let header=[0,0,2,0,0,0,0,0,0,0,0,0,0,1,32,0,32,40], data=[...header];
for(let y=0;y<32;y++)for(let x=0;x<256;x++){
 const p=2.8*stroke(x,y,16)+1.6*stroke(x,y+32,4)+1.2*stroke(x,y+75,32);
 const v=clamp(Math.round(ramp[y]+p),0,255);
 data.push(v,v,v,255);
}
require("node:fs").writeFileSync("forged_pigment.tga",Buffer.from(data)); 