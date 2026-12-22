import sharp from 'sharp'
const [SP,O]=process.argv.slice(2)
let s=7;const R=()=>(s=(s*16807)%2147483647)/2147483647, U=(a,b)=>a+R()*(b-a)
async function load(d,a){const A=await sharp(a).resize(1024,1024).removeAlpha().greyscale().raw().toBuffer();const C=await sharp(d).resize(1024,1024).removeAlpha().raw().toBuffer()
 return sharp(await sharp(C,{raw:{width:1024,height:1024,channels:3}}).joinChannel(A,{raw:{width:1024,height:1024,channels:1}}).png().toBuffer())}
const cut=(img,[x,y,w,h])=>img.clone().extract({left:x,top:y,width:w,height:h}).png().toBuffer()
// cola um recorte com a base (meio de baixo) em (x,y), apontando para ang graus (0 = cima)
async function put(list,buf,x,y,H,ang,W,Ht){
 const m=await sharp(buf).metadata();const w=Math.max(2,Math.round(m.width*H/m.height)),h=Math.round(H),D=2*Math.ceil(Math.hypot(w/2,h))+4
 const pad=await sharp({create:{width:D,height:D,channels:4,background:'#0000'}}).composite([{input:await sharp(buf).resize(w,h).toBuffer(),left:Math.round(D/2-w/2),top:Math.round(D/2-h)}]).png().toBuffer()
 const rot=await sharp(pad).rotate(ang,{background:'#0000'}).png().toBuffer({resolveWithObject:true});const E=rot.info.width
 let l=Math.round(x-E/2),t=Math.round(y-E/2);const cl=Math.max(0,-l),ct=Math.max(0,-t),cw=Math.min(E-cl,W-Math.max(l,0)),ch=Math.min(E-ct,Ht-Math.max(t,0));if(cw<=0||ch<=0)return
 list.push({input:await sharp(rot.data).extract({left:cl,top:ct,width:cw,height:ch}).toBuffer(),left:Math.max(l,0),top:Math.max(t,0)})}
async function out(W,H,list,name,mean){
 const {data}=await sharp({create:{width:W,height:H,channels:4,background:'#0000'}}).composite(list).raw().toBuffer({resolveWithObject:true})
 for(let i=0;i<data.length;i+=4){const a=data[i+3];if(a<8){data[i]=mean[0];data[i+1]=mean[1];data[i+2]=mean[2]}}
 await sharp(data,{raw:{width:W,height:H,channels:4}}).png().toFile(`${O}/${name}.png`)}
const fir=await load(SP+'/raw/fir_d.png',SP+'/raw/fir_a.png'),lf=await load(SP+'/leaf/shrub_01-d.png',SP+'/leaf/shrub_01-a.png'),gr=await load(SP+'/leaf/grass_bermuda_01-d.png',SP+'/leaf/grass_bermuda_01-a.png'),fe=await load(SP+'/raw/fern_d.png',SP+'/raw/fern_a.png')
const svg=(W,H,p)=>({input:Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}">${p}</svg>`),left:0,top:0})
async function firCard(){const k=2.048,tw=await Promise.all([[155,202,166,186],[318,228,158,188],[328,20,142,166],[94,22,120,136]].map(b=>cut(fir,b.map(v=>Math.round(v*k)))))
 const L=[svg(1024,512,'<path d="M0 256 Q500 246 990 256" stroke="#4a3a28" stroke-width="9" fill="none"/>')]
 for(let i=0;i<15;i++){const f=i/15,x=40+f*880,h=(1-f*.62)*U(255,300);for(const sd of[-1,1])await put(L,tw[Math.floor(R()*4)],x+U(-14,14),256,h,90+sd*U(42,62),1024,512)}
 await put(L,tw[0],800,256,220,90,1024,512);await out(1024,512,L,'galho_abeto',[46,58,30])}
async function leafCard(){const b=[[202,8,122,195],[95,196,135,195],[338,190,112,185],[348,60,75,108]].map(b=>b.map(v=>Math.round(v*1024/480)));const im=await Promise.all(b.map(q=>cut(lf,q)))
 const st=[[0,256,980,250]];let p='<path d="M0 256 L980 250" stroke="#5b4a35" stroke-width="8"/>'
 for(let i=0;i<14;i++){const x=70+i*62,sd=i%2?1:-1,l=(1-i/20)*U(180,235),a=U(.7,1);const q=[x,256,x+Math.cos(a)*l,256+sd*Math.sin(a)*l];st.push(q);p+=`<path d="M${q[0]} ${q[1]} L${q[2]} ${q[3]}" stroke="#5b4a35" stroke-width="4"/>`}
 const L=[svg(1024,512,p)];for(const [x0,y0,x1,y1] of st){const len=Math.hypot(x1-x0,y1-y0),n=Math.round(len/19),base=Math.atan2(y1-y0,x1-x0)*180/Math.PI+90
  for(let i=1;i<=n;i++){const f=i/n;await put(L,im[Math.floor(R()*4)],x0+(x1-x0)*f,y0+(y1-y0)*f,U(46,80),base+(i===n?0:(i%2?1:-1)*U(35,70)),1024,512)}}
 await out(1024,512,L,'galho_folhas',[84,110,48])}
async function grassCard(){const b=[[165,10,65,140],[255,170,92,95],[20,198,72,64],[136,190,86,70],[330,315,90,160],[108,300,75,175],[203,325,92,150],[376,150,76,115]].map(b=>b.map(v=>Math.round(v*1024/480)));const im=await Promise.all(b.map(async q=>{const c=await cut(gr,q);return sharp(c).resize(Math.round(q[2]*.5),q[3],{fit:'fill'}).png().toBuffer()}))
 const L=[];for(let i=0;i<64;i++){const q=(R()+R()-1);await put(L,im[i%8],512+q*430,512,U(190,500)*(1-Math.abs(q)*.65)*(i%8==2||i%8==3?.6:1),q*24+U(-10,10),1024,512)};await out(1024,512,L,'capim',[70,84,36])}
async function fernCard(){const im=await cut(fe,[92,112,148,872]);const L=[];await put(L,im,64,512,508,0,128,512);await out(128,512,L,'samambaia',[60,84,34])}
await Promise.all([firCard(),leafCard(),grassCard(),fernCard()])
const T=await Promise.all(['galho_abeto','galho_folhas','capim'].map((n,i)=>sharp(`${O}/${n}.png`).flatten({background:'#a9c4d8'}).toBuffer().then(input=>({input,left:0,top:i*512}))))
await sharp(await sharp({create:{width:1024,height:1536,channels:3,background:'#000'}}).composite(T).png().toBuffer()).resize(700).png().toFile(SP+'/raw/cards.png')
