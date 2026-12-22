import sharp from 'sharp'
const [SP,O]=process.argv.slice(2);let s=11;const R=()=>(s=(s*16807)%2147483647)/2147483647,U=(a,b)=>a+R()*(b-a)
async function one(src,box,out,W,H){const c=box.map(v=>Math.round(v*1024/480));const e={left:c[0],top:c[1],width:c[2],height:c[3]}
 const g=async x=>sharp(await sharp(SP+`/leaf/${src}-${x}.png`).resize(1024,1024).removeAlpha().png().toBuffer()).extract(e)
 const a=await (await g('a')).greyscale().resize(W,H,{fit:'fill'}).raw().toBuffer()
 const d=await (await g('d')).resize(W,H,{fit:'fill'}).raw().toBuffer();const o=Buffer.alloc(W*H*4);let m=[0,0,0],n=0
 for(let i=0;i<W*H;i++)if(a[i]>200){for(let k=0;k<3;k++)m[k]+=d[i*3+k];n++}
 for(let i=0;i<W*H;i++){for(let k=0;k<3;k++)o[i*4+k]=a[i]>20?d[i*3+k]:m[k]/n;o[i*4+3]=a[i]}
 await sharp(o,{raw:{width:W,height:H,channels:4}}).png().toFile(`${O}/${out}.png`)}
await one('shrub_01',[202,2,122,196],'folha_verde',256,384);await one('shrub_03',[228,288,134,160],'folha_larga',256,320)
// trigo: hastes, folhas e espigas com arista
let p='';for(let i=0;i<24;i++){const x=30+i*19.500+U(-8,8),h=U(330,455),lx=x+U(-26,26),y=512-h,g=`rgb(${U(150,190)|0},${U(140,165)|0},${U(70,95)|0})`
 p+=`<path d="M${x} 512 Q${x} ${512-h*.6} ${lx} ${y}" stroke="${g}" stroke-width="3.500" fill="none"/><path d="M${x} ${512-h*.35} q${U(-40,40)} ${U(-60,-20)} ${U(-60,60)} ${U(-10,40)}" stroke="${g}" stroke-width="5" fill="none"/>`
 const t=(lx-x)*.5;for(let k=0;k<11;k++){const yy=y-k*7+20,xx=lx+t*k*.02;for(const sd of[-1,1])p+=`<ellipse cx="${xx+sd*4}" cy="${yy}" rx="3.600" ry="7" transform="rotate(${sd*24} ${xx+sd*4} ${yy})" fill="rgb(${U(185,220)|0},${U(155,180)|0},${U(85,110)|0})"/><path d="M${xx+sd*5} ${yy-5} l${sd*U(5,10)} ${-U(18,32)}" stroke="#c9b06a" stroke-width="1.200"/>`}}
const b=await sharp(Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512">${p}</svg>`)).ensureAlpha().raw().toBuffer();for(let i=0;i<b.length;i+=4)if(b[i+3]<8){b[i]=176;b[i+1]=152;b[i+2]=84}
await sharp(b,{raw:{width:512,height:512,channels:4}}).png().toFile(O+'/trigo.png')
const T=['folha_verde','folha_larga','trigo'];const t=await Promise.all(T.map((n,i)=>sharp(`${O}/${n}.png`).flatten({background:'#8ab'}).resize(400,400,{fit:'contain'}).toBuffer().then(input=>({input,left:i*400,top:0}))));await sharp({create:{width:1200,height:400,channels:3,background:'#000'}}).composite(t).png().toFile(SP+'/raw/c2.png')
