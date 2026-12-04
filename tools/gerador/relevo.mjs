// relevo.mjs — lê a altitude real (pedaços "terrarium" em Mercator) e
// encaixa na grade do mapa. O resultado fica guardado em dados_brutos/
// para as próximas gerações não repetirem este trabalho (~1 minuto).
import fs from "node:fs";
import path from "node:path";
import zlib from "node:zlib";
import { ALTURA, BRUTOS, LARGURA, LON_MAX, LON_MIN, N, etapa, latDeY, lonDeX } from "./grade.mjs";
import { PASTA_RELEVO, ZOOM, lonParaX } from "../baixar_relevo.mjs";

const GUARDADO = path.join(BRUTOS, `relevo_${LARGURA}x${ALTURA}.bin`);

/** Altitude (m) de cada célula do mapa; negativa no fundo do mar. */
export function lerRelevo() {
  if (fs.existsSync(GUARDADO) && fs.statSync(GUARDADO).size === N * 2) {
    const b = fs.readFileSync(GUARDADO);
    return new Int16Array(b.buffer, b.byteOffset, N);
  }
  const alt = reprojetar();
  fs.writeFileSync(GUARDADO, new Uint8Array(alt.buffer));
  return alt;
}

function reprojetar() {
  const alt = new Int16Array(N);
  const X0 = lonParaX(LON_MIN), nx = lonParaX(LON_MAX) - X0 + 1;
  const largFaixa = nx * 256, total = 256 * 2 ** ZOOM;
  const faixas = new Map();
  const faixa = (ty) => {
    if (!faixas.has(ty)) {
      faixas.set(ty, lerFaixa(ty, X0, nx, largFaixa));
      for (const k of faixas.keys()) if (k < ty - 1) faixas.delete(k);
    }
    return faixas.get(ty);
  };
  const colX = new Float64Array(LARGURA);
  for (let x = 0; x < LARGURA; x++) colX[x] = (lonDeX(x) + 180) / 360 * total - 0.5 - X0 * 256;
  for (let y = 0; y < ALTURA; y++) {
    const r = latDeY(y) * Math.PI / 180;
    const Y = (1 - Math.log(Math.tan(r) + 1 / Math.cos(r)) / Math.PI) / 2 * total - 0.5;
    const y0 = Math.floor(Y), ty = Y - y0;
    const fa = faixa(Math.floor(y0 / 256)), fb = faixa(Math.floor((y0 + 1) / 256));
    const la = (y0 % 256) * largFaixa, lb = ((y0 + 1) % 256) * largFaixa;
    for (let x = 0; x < LARGURA; x++) {
      const x0 = Math.floor(colX[x]), tx = colX[x] - x0;
      const v = (fa[la + x0] * (1 - tx) + fa[la + x0 + 1] * tx) * (1 - ty) + (fb[lb + x0] * (1 - tx) + fb[lb + x0 + 1] * tx) * ty;
      alt[y * LARGURA + x] = Math.round(v);
    }
    if (y % 4000 === 0) etapa(`  relevo: linha ${y} de ${ALTURA}`);
  }
  return alt;
}

// Uma faixa horizontal de pedaços de relevo, já em metros.
function lerFaixa(ty, X0, nx, largFaixa) {
  const f = new Float32Array(largFaixa * 256);
  for (let k = 0; k < nx; k++) {
    const arq = path.join(PASTA_RELEVO, String(X0 + k), `${ty}.png`);
    if (!fs.existsSync(arq)) continue;
    const { w, bpp, px } = lerPng(fs.readFileSync(arq));
    for (let y = 0; y < 256; y++)
      for (let x = 0; x < w; x++) {
        const o = (y * w + x) * bpp;
        f[y * largFaixa + k * 256 + x] = px[o] * 256 + px[o + 1] + px[o + 2] / 256 - 32768;
      }
  }
  return f;
}

// Leitor de PNG (só o necessário para estes arquivos).
function lerPng(buf) {
  let p = 8, w = 0, h = 0, tipo = 0;
  const idat = [];
  while (p < buf.length) {
    const tam = buf.readUInt32BE(p), nome = buf.toString("latin1", p + 4, p + 8);
    if (nome === "IHDR") { w = buf.readUInt32BE(p + 8); h = buf.readUInt32BE(p + 12); tipo = buf[p + 17]; }
    else if (nome === "IDAT") idat.push(buf.subarray(p + 8, p + 8 + tam));
    else if (nome === "IEND") break;
    p += 12 + tam;
  }
  const bpp = { 0: 1, 2: 3, 4: 2, 6: 4 }[tipo];
  if (!bpp) throw new Error("PNG com tipo de cor não suportado: " + tipo);
  const bruto = zlib.inflateSync(Buffer.concat(idat));
  const linha = w * bpp, px = new Uint8Array(w * h * bpp);
  for (let y = 0; y < h; y++) {
    const f = bruto[y * (linha + 1)], o = y * (linha + 1) + 1, d = y * linha;
    for (let i = 0; i < linha; i++) {
      const x = bruto[o + i];
      const a = i >= bpp ? px[d + i - bpp] : 0;
      const b = y > 0 ? px[d - linha + i] : 0;
      const c = i >= bpp && y > 0 ? px[d - linha + i - bpp] : 0;
      let v;
      if (f === 0) v = x;
      else if (f === 1) v = x + a;
      else if (f === 2) v = x + b;
      else if (f === 3) v = x + ((a + b) >> 1);
      else { const pp = a + b - c, pa = Math.abs(pp - a), pb = Math.abs(pp - b), pc = Math.abs(pp - c); v = x + (pa <= pb && pa <= pc ? a : pb <= pc ? b : c); }
      px[d + i] = v & 255;
    }
  }
  return { w, h, bpp, px };
}
