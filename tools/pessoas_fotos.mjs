// Encolhe as fotos do pacote CC0 do MakeHuman. Uso: node pessoas_fotos.mjs PASTA_PACOTE PASTA_NODE_MODULES
import { createRequire } from 'module'; import fs from 'fs'; import path from 'path';
const [pac, nm] = process.argv.slice(2); const sharp = createRequire(path.resolve(nm) + '/')('sharp');
const P = JSON.parse(fs.readFileSync(path.join(import.meta.dirname, 'pessoas.json'))); const out = path.join(import.meta.dirname, '../assets/pessoas/');
const acha = (d, re) => path.join(d, fs.readdirSync(d).find(f => re.test(f)));
const T = new Map();
for (const p of Object.values(P)) {
  T.set(path.basename(p.pele) + '.jpg', [`${pac}/skins/${p.pele}.png`, 1024]); T.set(p.olho + '.jpg', [`${pac}/eyes/materials/${p.olho}.png`, 256]);
  T.set(p.roupa + '.jpg', [acha(`${pac}/clothes/${p.roupa}`, /diffuse\.png$/), 1024]); T.set(p.sapato + '.jpg', [acha(`${pac}/clothes/${p.sapato}`, /diffuse\.png$/), 512]);
  T.set(p.cabelo + '.png', [acha(`${pac}/hair/${p.cabelo}`, /diffuse\.png$/), 512]);
  if (p.chapeu) T.set('fedora.jpg', [acha(`${pac}/clothes/${p.chapeu}`, /diffuse\.png$/), 512]);
}
T.set('sobrancelha.png', [`${pac}/eyebrows/eyebrow001/eyebrow001.png`, 256]);
await Promise.all([...T].map(async ([n, [de, tam]]) => { const s = sharp(de).resize(tam, tam, { fit: 'fill' }); await (n.endsWith('jpg') ? s.flatten({ background: '#777' }).jpeg({ quality: 88 }) : s.png()).toFile(out + n); }));
console.log(T.size, 'fotos');
