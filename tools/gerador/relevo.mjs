// relevo.mjs — lê a altitude real (pedaços "terrarium" em Mercator) e
// encaixa na grade do mapa. O resultado fica num arquivo em dados_brutos/
// (2 bytes por célula, linha após linha; ~12 GB no mapa do mundo), que o
// gerador lê aos pedaços. Só é refeito se o arquivo não existir. Se o
// relevo do "mundo" já existir e esta grade couber nele, é só recortado.
import fs from "node:fs";
import path from "node:path";
import zlib from "node:zlib";
import { ALTURA, BRUTOS, D_LAT, D_LON, LARGURA, LAT_MAX, LON_MAX, LON_MIN, N, NOME_RECORTE, RECORTES, etapa, latDeY, lonDeX } from "./grade.mjs";
import { PASTA_RELEVO, ZOOM, lonParaX } from "../baixar_relevo.mjs";

const GUARDADO = path.join(BRUTOS, `relevo_${LARGURA}x${ALTURA}.bin`);
const BYTES_LINHA = LARGURA * 2;
const VOLTAR_LINHAS = 2048;
let leitura = null;

/** Cria o arquivo de altitudes, se ainda não existir. Se uma geração
 * anterior parou no meio (arquivo ".parcial"), continua de onde parou —
 * voltando VOLTAR_LINHAS, porque as últimas linhas escritas antes de o
 * processo morrer podem não ter chegado ao disco. */
export function garantirRelevo() {
  if (fs.existsSync(GUARDADO) && fs.statSync(GUARDADO).size === N * 2) return;
  if (recortarDoMundo()) return;
  const parcial = GUARDADO + ".parcial", existe = fs.existsSync(parcial);
  const inicio = existe ? Math.max(0, Math.floor(fs.statSync(parcial).size / BYTES_LINHA) - VOLTAR_LINHAS) : 0;
  if (inicio) etapa(`  relevo: continuando da linha ${inicio}`);
  const fd = fs.openSync(parcial, existe ? "r+" : "w");
  reprojetar(inicio, (y, linha) => {
    fs.writeSync(fd, linha, 0, BYTES_LINHA, y * BYTES_LINHA);
    if (y % VOLTAR_LINHAS === 0) fs.fsyncSync(fd);   // garante no disco o que já foi feito
  });
  fs.closeSync(fd);
  fs.renameSync(parcial, GUARDADO);
}

// Copia a janela desta grade de dentro do relevo do mundo (mesmos graus por
// célula). Devolve false se não houver o arquivo ou a grade não encaixar.
function recortarDoMundo() {
  const m = RECORTES.mundo, W = Math.round((m.lonMax - m.lonMin) / D_LON), H = Math.round((m.latMax - m.latMin) / D_LAT);
  const arq = path.join(BRUTOS, `relevo_${W}x${H}.bin`);
  const ox = (LON_MIN - m.lonMin) / D_LON, oy = (m.latMax - LAT_MAX) / D_LAT;
  const encaixa = Math.abs(ox - Math.round(ox)) < 1e-6 && Math.abs(oy - Math.round(oy)) < 1e-6 &&
    ox >= 0 && oy >= 0 && Math.round(ox) + LARGURA <= W && Math.round(oy) + ALTURA <= H;
  if (NOME_RECORTE === "mundo" || !encaixa || !fs.existsSync(arq) || fs.statSync(arq).size !== W * H * 2) return false;
  etapa(`  relevo: recortando do relevo do mundo`);
  const de = fs.openSync(arq, "r"), parcial = GUARDADO + ".parcial", para = fs.openSync(parcial, "w");
  const linha = Buffer.allocUnsafeSlow(BYTES_LINHA);
  for (let y = 0; y < ALTURA; y++) {
    fs.readSync(de, linha, 0, BYTES_LINHA, ((Math.round(oy) + y) * W + Math.round(ox)) * 2);
    fs.writeSync(para, linha, 0, BYTES_LINHA, y * BYTES_LINHA);
  }
  fs.closeSync(de); fs.closeSync(para);
  fs.renameSync(parcial, GUARDADO);
  return true;
}

/** Altitudes (m; negativa no fundo do mar) das linhas [y0, y1), linha após linha. */
export function lerLinhas(y0, y1) {
  leitura ??= fs.openSync(GUARDADO, "r");
  const b = Buffer.allocUnsafeSlow((y1 - y0) * BYTES_LINHA);
  for (let lido = 0; lido < b.length;) lido += fs.readSync(leitura, b, lido, b.length - lido, y0 * BYTES_LINHA + lido);
  return new Int16Array(b.buffer, b.byteOffset, b.length / 2);
}

function reprojetar(inicio, gravarLinha) {
  const alt = new Int16Array(LARGURA), bytes = Buffer.from(alt.buffer);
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
  for (let y = inicio; y < ALTURA; y++) {
    const r = latDeY(y) * Math.PI / 180;
    const Y = (1 - Math.log(Math.tan(r) + 1 / Math.cos(r)) / Math.PI) / 2 * total - 0.5;
    const y0 = Math.floor(Y), ty = Y - y0;
    const fa = faixa(Math.floor(y0 / 256)), fb = faixa(Math.floor((y0 + 1) / 256));
    const la = (y0 % 256) * largFaixa, lb = ((y0 + 1) % 256) * largFaixa;
    for (let x = 0; x < LARGURA; x++) {
      const x0 = Math.floor(colX[x]), tx = colX[x] - x0;
      const v = (fa[la + x0] * (1 - tx) + fa[la + x0 + 1] * tx) * (1 - ty) + (fb[lb + x0] * (1 - tx) + fb[lb + x0 + 1] * tx) * ty;
      alt[x] = Math.round(v);
    }
    gravarLinha(y, bytes);
    if (y % 4000 === 0) etapa(`  relevo: linha ${y} de ${ALTURA}`);
  }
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
