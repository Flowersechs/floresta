// Corta, nivela e emenda as gravacoes CC0 (OpenGameArt). Uso: node sons.mjs PASTA_BRUTA FFMPEG
import { spawnSync } from 'child_process'; import fs from 'fs'; import path from 'path';
const [B, ff] = process.argv.slice(2), SR = 44100, out = path.join(import.meta.dirname, '../assets/som/');
const acha = (dir, re) => { const r = []; const v = d => fs.readdirSync(d, { withFileTypes: true }).forEach(e => e.isDirectory() ? v(path.join(d, e.name)) : re.test(e.name) && r.push(path.join(d, e.name))); v(path.join(B, dir)); return r.sort(); };
const le = (f, filtro = 'anull', ini = 0, dur = 999) => { const b = spawnSync(ff, ['-ss', ini, '-t', dur, '-i', f, '-af', filtro, '-f', 'f32le', '-ac', 1, '-ar', SR, '-'], { maxBuffer: 1e9 }).stdout; return new Float32Array(b.buffer.slice(b.byteOffset, b.byteOffset + (b.length & ~3))); };
const rms = (x, a = 0, b = x.length) => { let s = 0; for (let i = a; i < b; i++) s += x[i] ** 2; return Math.sqrt(s / (b - a) + 1e-12); };
const grava = (n, x, q = 3) => { const r = spawnSync(ff, ['-y', '-f', 'f32le', '-ar', SR, '-ac', 1, '-i', '-', '-c:a', 'libvorbis', '-q:a', q, out + n + '.ogg'], { input: Buffer.from(x.buffer, x.byteOffset, x.byteLength), maxBuffer: 1e8 }); console.log(n.padEnd(18), (x.length / SR).toFixed(2) + 's', 'rms', (20 * Math.log10(rms(x))).toFixed(0), r.status ? r.stderr.toString().slice(-200) : ''); };
// golpe: tira o silencio do comeco, limita a duracao e poe o trecho mais forte no mesmo volume
const golpe = (n, f, filtro, max = 0.6, ini = 0) => { let x = le(f, filtro, ini, 6); const pk = x.reduce((a, v) => Math.max(a, Math.abs(v)), 0); let i = 0; while (Math.abs(x[i]) < pk * 0.04) i++; x = x.slice(Math.max(0, i - 90), i + max * SR | 0); const w = Math.min(x.length, SR * .12 | 0); let m = 0; for (let k = 0; k + w <= x.length; k += w >> 2) m = Math.max(m, rms(x, k, k + w)); const p2 = x.reduce((a, v) => Math.max(a, Math.abs(v)), 0), g = Math.min(0.2 / m, 0.95 / p2), fa = Math.min(2500, x.length >> 2); for (let k = 0; k < x.length; k++) x[k] *= g * Math.min(1, (x.length - k) / fa, (k + 1) / 40); grava(n, x); };
// volta continua: o fim se mistura ao comeco com potencia constante
const volta = (n, x, sob = 2.5, db = -22, q = 3) => { const s = sob * SR | 0, L = x.length - s, y = new Float32Array(L); for (let i = 0; i < L; i++) y[i] = i < s ? x[i] * Math.sin(i / s * Math.PI / 2) + x[L + i] * Math.cos(i / s * Math.PI / 2) : x[i]; const g = 10 ** (db / 20) / rms(y); for (let i = 0; i < L; i++) y[i] = Math.tanh(y[i] * g * 1.0); grava(n, y, q); };
const lista = (base, fs, filtro, max) => fs.forEach((f, i) => golpe(base + (i + 1), f, filtro, max));
lista('passo_terra', acha('Fantozzi-footsteps', /Sand.*ogg$/), 'highpass=f=90,lowpass=f=4200', .42);
lista('passo_pedra', acha('Fantozzi-footsteps', /Stone.*ogg$/), 'highpass=f=70', .4);
lista('passo_neve', acha('corsica_s-walking_in_snow', /gravel_(04|05|06|07|08|09)\.flac$/), 'highpass=f=80', .6);
lista('passo_madeira', acha('100-CC0-wood-metal-SFX', /wood_hit_0[579]/), 'lowpass=f=1400', .3);
lista('machado', acha('100-CC0-wood-metal-SFX', /wood_hit_0[38]|wood_breaking_01/), 'lowpass=f=6000', .45); golpe('machado4', acha('chop-tree-fall', /ogg$/)[0], 'anull', .5);
golpe('queda1', acha('chop-tree-fall', /ogg$/)[0], 'bass=g=4', 2.1, .55);
lista('pedra', acha('100-CC0-wood-metal-SFX', /^(hammer_04|metal_hit_01|hammer_01)/), 'lowpass=f=5000,highpass=f=200', .35);
lista('construir', acha('100-CC0-wood-metal-SFX', /wood_hammer|wood_hit_08/), 'anull', .4);
lista('ferro', acha('100-CC0-wood-metal-SFX', /^(metal_hit_04|hammer_02|hammer_03)/), 'anull', .5);
lista('moeda', acha('100-CC0-wood-metal-SFX', /^keys_0[1-3]/), 'anull', .5);
lista('porta_abre', acha('qubodup-DoorSet', /Open0[13].ogg/), 'anull', 1); lista('porta_fecha', acha('qubodup-DoorSet', /Close0[12].ogg/), 'anull', 1);
lista('splash', acha('water-splash-slime-sfx', /^splash_0[248]/), 'anull', 1.1);
golpe('regar1', acha('water-splash-slime-sfx', /^loop_water_02/)[0], 'anull', 1.2, 1);
lista('passaro', acha('birdsCrickets', /^bird2?\.wav/), 'highpass=f=900', 1.2);
volta('chuva', le(acha('amb_rain_loop_1', /ogg/)[0], 'highpass=f=60', 4, 42)); volta('floresta', le(acha('Forest_Ambience', /mp3/)[0], 'highpass=f=180', 1, 42), 3, -26); volta('grilos', le(acha('crickets-oneloop', /mp3/)[0], 'highpass=f=300', .5, 22), 2, -26); volta('fogo', le(acha('fire', /wav/)[0], 'highpass=f=50', .5, 28), 2, -22);
{ const x = le(acha('VistulaShort', /mp3/)[0], 'highpass=f=120'); const w = 26 * SR; let m = [1e9, 0]; for (let a = 0; a + w < x.length; a += 2 * SR) { let mi = 1, ma = 0; for (let k = 0; k < 26; k++) { const r = rms(x, a + k * SR, a + (k + 1) * SR); mi = Math.min(mi, r); ma = Math.max(ma, r); } if (ma / mi < m[0]) m = [ma / mi, a]; } console.log('agua: trecho em', m[1] / SR, 's, variacao', m[0].toFixed(2)); volta('agua', x.slice(m[1], m[1] + w), 2.5, -26); }
{ const f = acha('rain-thunder', /ogg/)[0], g = le(f, 'lowpass=f=140'), e = []; for (let k = 0; k * SR / 4 + SR / 4 < g.length; k++) e.push(rms(g, k * SR / 4 | 0, (k + 1) * SR / 4 | 0)); console.log('trovao', e.map(v => (v * 99).toFixed(0)).join(' ')); const med = [...e].sort((a, b) => a - b)[e.length >> 1]; let n = 0, ult = -99; [...e.keys()].filter(k => e[k] > med * 2.2).forEach(k => { if (k - ult > 24 && n < 3) { n++; ult = k; golpe('trovao' + n, f, 'lowpass=f=1800', 5.8, Math.max(0, k / 4 - .4)); } }); }
