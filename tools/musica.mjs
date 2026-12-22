// Compoe e sintetiza as musicas do jogo (violao, piano, flauta e cordas). Uso: node musica.mjs FFMPEG [faixa...]
import { spawnSync } from 'child_process'; import path from 'path'; import { Worker, isMainThread, workerData } from 'worker_threads';
const SR = 44100, saida = path.join(import.meta.dirname, '../assets/som/');
let seed = 7; const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
const hz = m => 440 * 2 ** ((m - 69) / 12);
class Faixa {
  constructor(seg) { this.n = Math.ceil(seg * SR); this.L = new Float32Array(this.n); this.R = new Float32Array(this.n); this.eL = new Float32Array(this.n); this.eR = new Float32Array(this.n); }
  poe(t, buf, vol, pan = 0, eco = 0.3) {
    const i0 = Math.round(t * SR), a = Math.cos((pan + 1) * Math.PI / 4) * vol, b = Math.sin((pan + 1) * Math.PI / 4) * vol;
    for (let i = 0; i < buf.length && i0 + i < this.n; i++) { if (i0 + i < 0) continue; const s = buf[i], k = i0 + i; this.L[k] += s * a; this.R[k] += s * b; this.eL[k] += s * a * eco; this.eR[k] += s * b * eco; }
  }
  eco(rt) { // rede de atrasos com amortecimento: sala de madeira, macia
    const ds = [1423, 1777, 2137, 2521, 2903, 3331, 3697, 4177], N = 8, li = ds.map(d => new Float32Array(d)), p = new Int32Array(N), lp = new Float32Array(N), g = ds.map(d => 10 ** (-3 * d / SR / rt)), o = new Float32Array(N);
    const pre = Math.round(0.022 * SR);
    for (let i = 0; i < this.n; i++) {
      let s = 0; for (let k = 0; k < N; k++) { const v = li[k][p[k]]; lp[k] += (v - lp[k]) * 0.42; o[k] = lp[k] * g[k]; s += o[k]; }
      s *= 2 / N; const a = i >= pre ? this.eL[i - pre] : 0, b = i >= pre ? this.eR[i - pre] : 0;
      for (let k = 0; k < N; k++) { li[k][p[k]] = o[k] - s + (k & 1 ? b : a); if (++p[k] >= ds[k]) p[k] = 0; }
      this.L[i] += (o[0] + o[2] - o[4] + o[6]) * 0.62; this.R[i] += (o[1] + o[3] - o[5] + o[7]) * 0.62;
    }
  }
  grava(nome, ff) {
    let pico = 0, fim = this.n; for (let i = 0; i < this.n; i++) pico = Math.max(pico, Math.abs(this.L[i]), Math.abs(this.R[i]));
    const b = Buffer.alloc(this.n * 4), g = 0.8 / pico, f = 3 * SR; let rms = 0;
    for (let i = 0; i < this.n; i++) { const e = Math.min(1, (this.n - i) / f), l = Math.tanh(this.L[i] * g * 1.2) * e * 0.85, r = Math.tanh(this.R[i] * g * 1.2) * e * 0.85; rms += l * l + r * r; b.writeInt16LE(l * 32000 | 0, i * 4); b.writeInt16LE(r * 32000 | 0, i * 4 + 2); }
    const r = spawnSync(ff, ['-y', '-f', 's16le', '-ar', SR, '-ac', 2, '-i', '-', '-af', 'highpass=f=35,loudnorm=I=-20:TP=-2:LRA=9', '-ar', SR, '-c:a', 'libvorbis', '-q:a', 4, saida + 'musica_' + nome + '.ogg'], { input: b, maxBuffer: 1e8 });
    console.log(nome, (this.n / SR).toFixed(0) + 's', 'pico', pico.toFixed(2), r.status === 0 ? 'ok' : r.stderr.toString().slice(-300));
  }
}
// mesma energia para qualquer nota: o grave nao cobre a melodia
const nivela = (y, vel, db) => { let s = 0; const n = Math.min(y.length, SR * .6 | 0); for (let i = 0; i < n; i++) s += y[i] ** 2; const g = 10 ** (db / 20) * vel / Math.sqrt(s / n + 1e-12); for (let i = 0; i < y.length; i++) y[i] *= g; return y; };
function violao(m, vel, dur) { // corda pincada (Karplus-Strong) com corpo de madeira
  const f = hz(m), P = SR / f - 0.38, D = Math.floor(P), fr = P - D, n = Math.floor(dur * SR), y = new Float32Array(n), l = new Float32Array(D + 1); let lp = 0;
  for (let i = 0; i < D; i++) { lp += ((rnd() * 2 - 1) - lp) * (0.22 + vel * 0.4); l[i] = lp; }
  const pp = Math.max(1, Math.floor(D * 0.17)), c = l.slice(); for (let i = 0; i < D; i++) l[i] = c[i] - c[(i + D - pp) % D] * 0.9;
  let p = 0, ant = 0, ap = 0, apx = 0; const C = (1 - fr) / (1 + fr), dec = 10 ** (-3 / f / (3.4 * (220 / f) ** 0.45));
  let b1 = 0, b2 = 0, b3 = 0, b4 = 0; const w = 2 * Math.PI * 105 / SR, w2 = 2 * Math.PI * 215 / SR, r1 = 0.994, r2 = 0.99;
  for (let i = 0; i < n; i++) {
    const s = l[p], v = (s * 0.62 + ant * 0.38) * dec; ant = s; const q = C * v + apx - C * ap; apx = v; ap = q; l[p] = q; if (++p >= D) p = 0;
    const c1 = 2 * r1 * Math.cos(w) * b1 - r1 * r1 * b2 + s * 0.012; b2 = b1; b1 = c1; const c2 = 2 * r2 * Math.cos(w2) * b3 - r2 * r2 * b4 + s * 0.012; b4 = b3; b3 = c2;
    y[i] = (s + c1 * 0.22 + c2 * 0.18) * Math.min(1, (n - i) / 2500);
  }
  return nivela(y, vel, -12);
}
function piano(m, vel, dur) {
  const f = hz(m), n = Math.floor((dur + 1.4) * SR), y = new Float32Array(n), solta = dur * SR;
  const K = Math.min(12, Math.floor(7000 / f));
  for (let k = 1; k <= K; k++) for (const det of [-0.35, 0.4]) {
    const fk = f * k * Math.sqrt(1 + 0.0004 * k * k) * 2 ** (det / 1200), a = 0.5 / k ** (2.3 - vel * 0.7) * (k === 1 ? 1 : 0.85), tau = 2.6 * (262 / f) ** 0.5 / (1 + 0.45 * (k - 1)) * SR;
    const w = 2 * Math.PI * fk / SR, cr = 2 * Math.cos(w); let s1 = Math.sin(-w + k), s2 = Math.sin(-2 * w + k), e = a; const d = Math.exp(-1 / tau);
    for (let i = 0; i < n; i++) { const s = cr * s1 - s2; s2 = s1; s1 = s; e *= d; y[i] += s * e; }
  }
  let lp = 0; for (let i = 0; i < n; i++) { let g = Math.min(1, i / 190); if (i > solta) g *= Math.exp(-(i - solta) / (0.28 * SR)); lp += ((rnd() - 0.5) - lp) * 0.08; y[i] = (y[i] + lp * 0.5 * Math.exp(-i / 700)) * g; }
  return nivela(y, vel, -8);
}
function flauta(m, vel, dur) {
  const f = hz(m), n = Math.floor((dur + 0.18) * SR), y = new Float32Array(n); let ph = rnd() * 6, lp = 0, bp = 0;
  for (let i = 0; i < n; i++) { const t = i / SR, v = Math.sin(2 * Math.PI * 4.9 * t) * Math.min(1, Math.max(0, t - 0.25) * 2) * 0.0045; ph += 2 * Math.PI * f * (1 + v - 0.012 * Math.exp(-t * 30)) / SR;
    const e = Math.min(1, t / 0.07) ** 1.5 * Math.min(1, Math.max(0, (n - i) / SR / 0.16)); lp += ((rnd() * 2 - 1) - lp) * 0.25; bp += (lp - bp) * 0.05;
    y[i] = (Math.sin(ph) + 0.22 * Math.sin(2 * ph + 0.4) + 0.09 * Math.sin(3 * ph) + 0.02 * Math.sin(4 * ph) + (lp - bp) * 0.1) * e * (0.9 + v * 18); }
  return nivela(y, vel, -9);
}
function cordas(m, vel, dur) {
  const f = hz(m), n = Math.floor((dur + 1.6) * SR), y = new Float32Array(n);
  for (const d of [-6, -2, 3, 7]) { let p = rnd(); const df = f * 2 ** (d / 1200) / SR, fv = 0.12 + rnd() * 0.2, pv = rnd() * 6; for (let i = 0; i < n; i++) { p += df * (1 + 0.0015 * Math.sin(2 * Math.PI * fv * 20 * i / SR + pv)); if (p > 1) p -= 1; y[i] += p * 2 - 1; } }
  let a = 0, b = 0, c = 0; const k = 1 - Math.exp(-2 * Math.PI * Math.min(1500, f * 2.6) / SR);
  for (let i = 0; i < n; i++) { a += (y[i] - a) * k; b += (a - b) * k; c += (b - c) * k; y[i] = c * Math.min(1, i / SR / 1.1) * Math.min(1, (n - i) / SR / 1.6); }
  return nivela(y, vel, -20);
}
const N = { C: 0, D: 2, E: 4, F: 5, G: 7, A: 9, B: 11 };
const nota = s => { const m = s.match(/^([A-G])([#b]?)(\d)$/); return N[m[1]] + (m[2] === '#' ? 1 : m[2] === 'b' ? -1 : 0) + (+m[3] + 1) * 12; };
const ac = s => s.split(' ').map(nota);
// melodia: "nota:tempos" com "-" para pausa
const mel = s => s.trim().split(/\s+/).map(x => { const [a, d] = x.split(':'); return [a === '-' ? null : nota(a), +d]; });
function toca(fx, bpm, t0, m, inst, vol, pan, eco, leg = 1, tr = 0) { let b = 0; for (const [n, d] of m) { if (n !== null) { const forte = b % 1 === 0 ? 1 : 0.86; fx.poe(t0 + b * 60 / bpm + (rnd() - 0.5) * 0.018, inst(n + tr, (0.62 + rnd() * 0.12) * forte, d * 60 / bpm * leg), vol, pan, eco); } b += d; } return b; }
function dedilha(fx, bpm, t0, acordes, padrao, tempos, inst, vol, pan, eco, dur) { acordes.forEach((a, c) => padrao.forEach(([b, i, v]) => fx.poe(t0 + (c * tempos + b) * 60 / bpm + (rnd() - 0.5) * 0.014, inst(a[Math.min(i, a.length - 1)], v * (0.92 + rnd() * 0.16), dur), vol, pan, eco))); }
const M = {
  manha(ff) { // sol maior, violao dedilhado e flauta
    const bpm = 80, c = 4 * 60 / bpm, fx = new Faixa(32 * c + 7), V = { G: ac('G2 D3 G3 B3 D4'), Df: ac('F#2 D3 A3 D4 F#4'), Em: ac('E2 B2 G3 B3 E4'), C: ac('C3 G3 C4 E4 G4'), Am: ac('A2 E3 A3 C4 E4'), D: ac('D3 A3 D4 F#4 A4'), Bm: ac('B2 F#3 B3 D4 F#4'), Cd: ac('C3 G3 D4 E4 G4') };
    const p = [[0, 0, .8], [.5, 2, .45], [1, 3, .55], [1.5, 4, .5], [2, 1, .6], [2.5, 3, .45], [3, 4, .55], [3.5, 2, .4]];
    const A = ['G', 'Df', 'Em', 'Cd', 'G', 'Df', 'C', 'D'], B = ['Em', 'C', 'G', 'Df', 'Em', 'C', 'Am', 'D'], seq = [...A, ...A, ...B, ...A].map(k => V[k]); seq[31] = V.G;
    dedilha(fx, bpm, 0.3, seq, p, 4, violao, .5, -.25, .28, 3);
    const a = mel('D5:1.5 B4:.5 G4:1 A4:1 F#4:3 -:1 G4:1.5 A4:.5 B4:1 D5:1 E5:3 D5:1 B4:1.5 D5:.5 G5:1 F#5:1 D5:2 A4:2 E5:1 D5:1 C5:1 B4:1 A4:3 -:1');
    const b = mel('G4:2 B4:1 E5:1 D5:1.5 C5:.5 G4:2 B4:2 D5:1 G5:1 F#5:3 -:1 E5:1.5 F#5:.5 G5:1 B5:1 A5:1.5 G5:.5 E5:2 C5:1 E5:1 D5:1 C5:1 A4:3 -:1');
    const f = mel('D5:1.5 B4:.5 G4:1 A4:1 F#4:3 -:1 G4:1.5 A4:.5 B4:1 D5:1 E5:3 D5:1 B4:1.5 D5:.5 G5:1 F#5:1 D5:2 A4:2 C5:1 B4:1 A4:1 F#4:1 G4:4');
    toca(fx, bpm, .3 + 8 * c, a, flauta, .34, .2, .55, .96); toca(fx, bpm, .3 + 16 * c, b, piano, .4, .15, .5, 1.3); toca(fx, bpm, .3 + 24 * c, f, flauta, .34, .2, .55, .96);
    seq.forEach((x, i) => { if (i >= 16) for (const n of [x[0] + 12, x[2], x[3]]) fx.poe(.3 + i * c, cordas(n, .5, c), .34, 0, .5); });
    fx.eco(1.9); fx.grava('manha', ff);
  },
  tarde(ff) { // re maior, valsa de violao e piano
    const bpm = 96, c = 3 * 60 / bpm, fx = new Faixa(56 * c + 7), V = { D: ac('D3 A3 D4 F#4'), A: ac('A2 E3 A3 C#4 E4'), Bm: ac('B2 F#3 B3 D4'), G: ac('G2 D3 G3 B3 D4'), Em: ac('E2 B2 G3 B3 E4'), Fm: ac('F#2 C#3 A3 C#4'), As: ac('A2 E3 A3 D4 E4') };
    const p = [[0, 0, .8], [1, 2, .5], [1.5, 3, .45], [2, 1, .45], [2.5, 3, .4]];
    const A = 'D A Bm G D G Em As'.split(' '), B = 'Bm Fm G D Em G As A'.split(' '), seq = [...A, ...A, ...B, ...A, ...B, ...A, ...A].map(k => V[k]); seq[55] = V.D;
    dedilha(fx, bpm, .3, seq, p, 3, violao, .5, .22, .3, 2.6);
    const a = mel('F#4:1 A4:1 D5:1 C#5:2 A4:1 B4:1 D5:1 F#5:1 E5:1.5 D5:.5 B4:1 A4:1 D5:1 F#5:1 G5:2 F#5:1 E5:1 D5:1 B4:1 A4:3'), b = mel('D5:1 F#5:1 B5:1 A5:2 F#5:1 G5:1 F#5:1 D5:1 F#5:3 G5:1 F#5:1 E5:1 D5:1 B4:1 G4:1 A4:1 B4:1 D5:1 E5:3'), z = mel('F#4:1 A4:1 D5:1 C#5:2 A4:1 B4:1 D5:1 F#5:1 E5:1.5 D5:.5 B4:1 A4:1 D5:1 F#5:1 E5:2 D5:1 B4:1 C#5:1 E5:1 D5:3');
    toca(fx, bpm, .3 + 8 * c, a, piano, .42, -.2, .5, 1.4); toca(fx, bpm, .3 + 16 * c, b, piano, .42, -.2, .5, 1.4); toca(fx, bpm, .3 + 24 * c, a, flauta, .3, -.2, .6); toca(fx, bpm, .3 + 32 * c, b, flauta, .3, -.2, .6);
    toca(fx, bpm, .3 + 40 * c, z, flauta, .3, -.2, .6); toca(fx, bpm, .3 + 40 * c, z, piano, .22, .1, .5, 1.4, -12); toca(fx, bpm, .3 + 48 * c, z, piano, .4, -.2, .5, 1.5);
    seq.forEach((x, i) => { if (i >= 24 && i < 48) for (const n of [x[0] + 12, x[2]]) fx.poe(.3 + i * c, cordas(n, .5, c), .34, 0, .5); });
    fx.eco(1.8); fx.grava('tarde', ff);
  },
  noite(ff) { // la menor, piano espacado e cordas
    const bpm = 58, c = 4 * 60 / bpm, fx = new Faixa(24 * c + 9), V = { Am: ac('A2 E3 B3 C4 E4'), F: ac('F2 C3 G3 A3 C4'), C: ac('C3 G3 B3 D4 E4'), G: ac('G2 D3 A3 B3 D4'), Dm: ac('D3 A3 C4 E4 F4'), Em: ac('E2 B2 G3 B3 D4') };
    const seq = 'Am F C G Am F Dm Em F C Dm Am F G Em Am Am F C G F Em Am Am'.split(' ').map(k => V[k]);
    dedilha(fx, bpm, .5, seq, [[0, 0, .6], [.5, 1, .4], [1, 2, .42], [1.5, 3, .38], [2.5, 4, .36]], 4, piano, .42, -.12, .6, 3.6);
    toca(fx, bpm, .5 + 4 * c, mel('E5:3 D5:1 C5:3 A4:1 B4:2 C5:1 E5:1 D5:4 C5:2 A4:2 G4:1 A4:1 C5:2 A4:2 F4:1 E4:1 A4:4 C5:3 E5:1 G5:2 D5:2 B4:2 D5:1 B4:1 A4:4'), piano, .4, .22, .75, 1.6);
    toca(fx, bpm, .5 + 16 * c, mel('E5:3 D5:1 C5:3 A4:1 B4:2 C5:1 E5:1 D5:4 C5:2 A4:2 G4:2 B4:2 A4:8'), flauta, .2, .2, .9);
    seq.forEach((x, i) => { for (const n of [x[0] + 12, x[1] + 12, x[3]]) fx.poe(.5 + i * c, cordas(n, .5, c), i < 4 ? .3 : .42, 0, .6); });
    fx.eco(3); fx.grava('noite', ff);
  },
  chuva(ff) { // fa maior com setimas, piano so
    const bpm = 66, c = 4 * 60 / bpm, fx = new Faixa(28 * c + 8), V = { F: ac('F2 C3 E3 A3 C4'), Dm: ac('D3 A3 C4 F4 A4'), Bb: ac('Bb2 F3 A3 D4 F4'), C: ac('C3 G3 Bb3 D4 E4'), Gm: ac('G2 D3 F3 Bb3 D4'), Am: ac('A2 E3 G3 C4 E4') };
    const A = 'F Dm Bb C F Am Bb C'.split(' '), B = 'Gm Am Bb F Gm Am Bb C'.split(' '), seq = [...A.slice(0, 4), ...A, ...B, ...A].map(k => V[k]); seq[27] = V.F;
    dedilha(fx, bpm, .4, seq, [[0, 0, .62], [.5, 1, .4], [1, 3, .45], [1.5, 2, .36], [2, 4, .45], [2.5, 3, .38], [3, 1, .4], [3.5, 2, .34]], 4, piano, .4, -.15, .45, 2.2);
    const a = 'C5:1.5 A4:.5 E5:2 F5:1.5 E5:.5 C5:2 D5:1 F5:1 A5:1 G5:1 E5:3 -:1 C5:1.5 A4:.5 E5:2 G5:1.5 E5:.5 C5:2 D5:1 C5:1 Bb4:1 A4:1 ';
    toca(fx, bpm, .4 + 4 * c, mel(a + 'G4:3 -:1'), piano, .42, .2, .55, 1.4); toca(fx, bpm, .4 + 12 * c, mel('Bb4:2 D5:1 F5:1 E5:2 C5:2 D5:1 F5:1 A5:2 A5:1 G5:1 F5:2 Bb5:2 A5:1 F5:1 G5:2 E5:2 F5:1 D5:1 Bb4:2 C5:3 -:1'), piano, .44, .2, .55, 1.4); toca(fx, bpm, .4 + 20 * c, mel(a + 'F4:4'), piano, .4, .2, .6, 1.5);
    seq.forEach((x, i) => { if (i >= 12) for (const n of [x[0] + 12, x[2] + 12]) fx.poe(.4 + i * c, cordas(n, .5, c), .28, 0, .6); });
    fx.eco(2.3); fx.grava('chuva', ff);
  },
  vila(ff) { // danca em 6/8, violao batido e flauta
    const bpm = 108, c = 2 * 60 / bpm, fx = new Faixa(80 * c + 6), V = { D: ac('D3 A3 D4 F#4 A4'), G: ac('G2 D3 G3 B3 D4 G4'), A: ac('A2 E3 A3 C#4 E4'), Bm: ac('B2 F#3 B3 D4 F#4'), C: ac('C3 G3 C4 E4 G4'), Em: ac('E2 B2 E3 G3 B3 E4') };
    const A = 'D D G A D Bm G A D D G A Bm G A D'.split(' '), B = 'Bm Bm G G D D A A Em Em G G D A D D'.split(' '), seq = [...A, ...A, ...B, ...A, ...A], T = 1 / 3;
    seq.forEach((k, i) => { const x = V[k], t = .3 + i * c, s = 60 / bpm; fx.poe(t, violao(x[0], .8, 1.4), .55, -.2, .2); fx.poe(t + s, violao(x[1], .65, 1), .45, -.2, .2);
      for (const [b, v] of [[2 * T, .34], [1 + T, .3], [1 + 2 * T, .42]]) x.slice(2).forEach((n, j) => fx.poe(t + b * s + j * .009, violao(n, v, .6), .34, -.3, .2)); });
    const m = s => mel(s).map(([n, d]) => [n, d * T]);
    const a = m('F#5:2 A5:1 F#5:1 E5:1 D5:1 F#5:2 D5:1 A4:3 B4:2 D5:1 G5:1 F#5:1 E5:1 C#5:3 E5:3 F#5:2 A5:1 F#5:1 E5:1 D5:1 B4:2 D5:1 F#5:3 G5:1 F#5:1 E5:1 D5:1 E5:1 B4:1 C#5:3 A4:3 F#5:2 A5:1 F#5:1 E5:1 D5:1 F#5:2 D5:1 A4:3 B4:2 D5:1 G5:1 F#5:1 E5:1 E5:3 A5:3 B5:2 A5:1 F#5:1 E5:1 D5:1 G5:2 F#5:1 E5:1 D5:1 B4:1 C#5:2 E5:1 A4:2 C#5:1 D5:6');
    const b = m('D5:3 F#5:3 B5:3 A5:2 F#5:1 G5:3 B5:3 A5:2 G5:1 D5:3 F#5:3 A5:3 F#5:2 E5:1 D5:3 E5:3 C#5:3 A4:6 G5:3 E5:3 B4:3 E5:3 D5:2 E5:1 G5:2 A5:1 B5:6 A5:2 F#5:1 D5:2 F#5:1 E5:2 C#5:1 A4:2 C#5:1 D5:6 -:6');
    toca(fx, bpm, .3 + 16 * c, a, flauta, .34, .22, .4, .88); toca(fx, bpm, .3 + 32 * c, b, flauta, .32, .22, .45, .95); toca(fx, bpm, .3 + 48 * c, a, piano, .3, .2, .4, 1); toca(fx, bpm, .3 + 64 * c, a, flauta, .34, .22, .4, .88); toca(fx, bpm, .3 + 64 * c, a, violao, .3, .4, .3, 2, -12);
    for (let i = 16; i < 80; i++) for (const [b, v] of [[0, .5], [1, .3]]) { const n = Math.floor(.12 * SR), y = new Float32Array(n); let p = 0; for (let j = 0; j < n; j++) { p += 2 * Math.PI * (70 + 60 * Math.exp(-j / 500)) / SR; y[j] = Math.sin(p) * Math.exp(-j / 1300) * v; } fx.poe(.3 + i * c + b * 60 / bpm, y, .5, 0, .15); }
    fx.eco(1.3); fx.grava('vila', ff);
  } };
if (isMainThread) { const [ff, ...q] = process.argv.slice(2); for (const n of q.length ? q : Object.keys(M)) new Worker(new URL(import.meta.url), { workerData: { n, ff } }); }
else M[workerData.n](workerData.ff);
