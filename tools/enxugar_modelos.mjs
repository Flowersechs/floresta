// Reduz texturas a 512 px e a malha com gltfpack. Uso: node enxugar_modelos.mjs PASTA_BRUTA PASTA_NODE_MODULES nome:triangulos...
import { createRequire } from 'module'; import fs from 'fs'; import path from 'path'; import { execFileSync } from 'child_process';
const [bruta, nm, ...itens] = process.argv.slice(2);
const sharp = createRequire(path.resolve(nm) + '/')('sharp');
const saida = path.join(import.meta.dirname, '..', 'assets', 'models');
await Promise.all(itens.map(async it => {
  const [n, alvo] = it.split(':'); const d = path.join(bruta, n); const g = JSON.parse(fs.readFileSync(`${d}/${n}.gltf`));
  let tri = 0; for (const m of g.meshes) for (const p of m.primitives) tri += g.accessors[p.indices].count / 3;
  for (const i of g.images) { const f = path.join(d, i.uri); fs.writeFileSync(f, await sharp(fs.readFileSync(f)).resize(512, 512).jpeg({ quality: 88 }).toBuffer()); }
  execFileSync(path.join(nm, '.bin', 'gltfpack'), ['-i', `${d}/${n}.gltf`, '-o', `${saida}/${n}.glb`, '-noq', '-si', String(Math.min(1, alvo / tri))]);
  console.log(n, tri, '->', alvo, fs.statSync(`${saida}/${n}.glb`).size);
}));
