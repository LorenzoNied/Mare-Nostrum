// =====================================================================
// gerar_mapa.mjs — prepara os dados do mapa gigante do Mediterrâneo.
//
// Lê o relevo (tools/dados_brutos/terrarium), rios/lagos/ilhas do Natural
// Earth, o clima das cidades-âncora e as regras [biomas] do balanco.cfg.
// Grava em assets/mapa/:
//   mapa_info.json            tamanho do mapa e como ler os arquivos
//   blocos/b_X_Y.bin.gz       o mapa em blocos de 1024x1024 células (4 bytes/célula)
//                             (cada célula junta N x N pixels do relevo: [mapa] no cfg)
//   visao_geral.bin.gz        o mapa inteiro reduzido 4x (para o zoom longe)
//   clima.bin.gz              temperatura e chuva numa grade reduzida
//
// Cada pixel tem 4 bytes:  R = bioma   G = altitude/profundidade
//                          B = marcas (terra, rio, lago, costa...)  A = inclinação
// Rode de novo sempre que mudar as seções [mapa], [biomas] ou [rios] do balanco.cfg.
// Uso:  node --max-old-space-size=8192 tools/gerar_mapa.mjs
// =====================================================================
import fs from "node:fs";
import path from "node:path";
import zlib from "node:zlib";
import { fileURLToPath } from "node:url";
import { ANCORAS_CLIMA } from "./ancoras_clima.mjs";
import { ZOOM, PASTA_RELEVO, lonParaX } from "./baixar_relevo.mjs";

const AQUI = path.dirname(fileURLToPath(import.meta.url));
const BRUTOS = path.join(AQUI, "dados_brutos");
const SAIDA = path.join(AQUI, "..", "assets", "mapa");
const CFG = path.join(AQUI, "..", "config", "balanco.cfg");

// ---------------- Tamanho e recorte do mapa -----------------------------
const LON_MIN = -10, LON_MAX = 42;
const LAT_MIN = 27, LAT_MAX = 48;
const LARGURA = 25600;
const LAT_MEDIA = (LAT_MIN + LAT_MAX) / 2;
const D_LON = (LON_MAX - LON_MIN) / LARGURA;
const ALTURA = Math.round((LAT_MAX - LAT_MIN) / (D_LON * Math.cos(LAT_MEDIA * Math.PI / 180)));
const D_LAT = (LAT_MAX - LAT_MIN) / ALTURA;
const KM_CELULA = D_LAT * 111.2;
const METROS_CELULA = KM_CELULA * 1000;
const BLOCO = 1024;            // lado de cada bloco salvo
// O relevo é lido em pixels finos, mas o jogo usa CÉLULAS de N x N pixels
// (os "quadradinhos" que aparecem na tela, como no Crownage).
const CEL = lerSecaoCfg("mapa").pixels_por_celula || 6;
const VISAO = 4;               // a visão geral é 4x menor (em células)
const CLIMA_R = CEL * 3;       // clima calculado a cada 3 células

// ---------------- Clima (geografia, não equilíbrio) ---------------------
const QUEDA_TEMP_POR_METRO = 0.0065;
const CHUVA_OROGRAFICA = 0.5;
const CHUVA_OROGRAFICA_MAX = 2.0;
const IDW_POTENCIA = 2.5;

// ---------------- Rios: espessura (raio em pixels) e classe -------------
// "scalerank" do Natural Earth: 1 = rio enorme ... 12 = riacho.
function raioDoRio(sr) {
  if (sr <= 2) return 3.5;
  if (sr <= 4) return 2.6;
  if (sr <= 6) return 2.0;
  if (sr <= 8) return 1.5;
  return 1.0;
}
// Classe: 3 = grande, 2 = médio, 1 = pequeno (usada no custo de atravessar).
const classeDoRio = (sr) => (sr <= 4 ? 3 : sr <= 8 ? 2 : 1);

// Estreitos: dentro de cada caixa [lon mín, lat mín, lon máx, lat máx], a
// água que já existe é alargada em ESTREITO_ALARGAR pixels de cada lado.
const ESTREITOS = {
  "Bósforo": [28.95, 40.98, 29.18, 41.25],
  "Dardanelos": [26.15, 39.98, 26.8, 40.47],
  "Messina": [15.55, 38.1, 15.7, 38.3],
  "Kerch": [36.45, 45.1, 36.7, 45.45],
  "Euripo": [23.55, 38.42, 23.65, 38.52],
};
const ESTREITO_ALARGAR = 2;

// Pontos no mar para "inundar" mares fechados (Mar Negro, Mármara, Azov).
const SEMENTES_MAR = [[34.0, 43.5], [28.0, 40.75], [36.5, 45.5], [36.0, 46.3]];

// ---------------- Marcas do byte B (iguais às de scripts/DadosMapa.gd) ---
const F_TERRA = 1, F_RIO = 2, F_LAGO = 4, F_COSTA = 8, F_MARGEM = 64;
const B = { MAR: 0, LAGO: 1, PLANICIE: 2, DELTA: 3, LITORAL: 4, FLORESTA: 5, COLINAS: 6, MONTANHA: 7, DESERTO: 8,
  DESERTO_PROFUNDO: 9, PICO: 10 };
const NOMES_BIOMA = ["mar", "lago", "planície", "delta", "litoral", "floresta", "colinas", "montanha", "deserto",
  "deserto profundo", "picos"];

const N = LARGURA * ALTURA;
const lonDeX = (x) => LON_MIN + (x + 0.5) * D_LON;
const latDeY = (y) => LAT_MAX - (y + 0.5) * D_LAT;
const xDeLon = (lon) => (lon - LON_MIN) / D_LON - 0.5;
const yDeLat = (lat) => (LAT_MAX - lat) / D_LAT - 0.5;
const tempo = (t0) => `${((Date.now() - t0) / 1000).toFixed(0)} s`;

function lerJson(nome) {
  return JSON.parse(fs.readFileSync(path.join(BRUTOS, nome), "utf8"));
}

function lerSecaoCfg(secao) {
  const valores = {};
  let atual = "";
  for (const linha of fs.readFileSync(CFG, "utf8").split(/\r?\n/)) {
    const l = linha.trim();
    if (!l || l.startsWith(";")) continue;
    const m = l.match(/^\[(.+)\]$/);
    if (m) { atual = m[1]; continue; }
    if (atual !== secao) continue;
    const [k, v] = l.split("=").map((s) => s.trim());
    valores[k] = Number(v.replace(/"/g, ""));
  }
  return valores;
}

// ---------------- Leitor de PNG (só o necessário para o relevo) ----------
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

// ---------------- 1. Relevo: reprojeta os pedaços (Mercator) -------------
function lerRelevo() {
  const t0 = Date.now();
  console.log("1/9 Lendo e reprojetando o relevo...");
  const alt = new Int16Array(N);
  const X0 = lonParaX(LON_MIN), X1 = lonParaX(LON_MAX), NT = X1 - X0 + 1;
  const LARG_FAIXA = NT * 256, total = 256 * 2 ** ZOOM;
  const cache = new Map();
  const faixa = (ty) => {
    if (cache.has(ty)) return cache.get(ty);
    const f = new Float32Array(LARG_FAIXA * 256);
    for (let k = 0; k < NT; k++) {
      const arq = path.join(PASTA_RELEVO, String(X0 + k), `${ty}.png`);
      if (!fs.existsSync(arq)) continue;
      const { w, bpp, px } = lerPng(fs.readFileSync(arq));
      for (let y = 0; y < 256; y++)
        for (let x = 0; x < w; x++) {
          const o = (y * w + x) * bpp;
          f[y * LARG_FAIXA + k * 256 + x] = px[o] * 256 + px[o + 1] + px[o + 2] / 256 - 32768;
        }
    }
    cache.set(ty, f);
    for (const k of cache.keys()) if (k < ty - 1) cache.delete(k);
    return f;
  };
  const colX = new Float64Array(LARGURA);
  for (let x = 0; x < LARGURA; x++) colX[x] = (lonDeX(x) + 180) / 360 * total - 0.5 - X0 * 256;
  for (let y = 0; y < ALTURA; y++) {
    const r = latDeY(y) * Math.PI / 180;
    const Y = (1 - Math.log(Math.tan(r) + 1 / Math.cos(r)) / Math.PI) / 2 * total - 0.5;
    const y0 = Math.floor(Y), ty = Y - y0;
    const fa = faixa(Math.floor(y0 / 256)), fb = faixa(Math.floor((y0 + 1) / 256));
    const la = (y0 % 256) * LARG_FAIXA, lb = ((y0 + 1) % 256) * LARG_FAIXA;
    for (let x = 0; x < LARGURA; x++) {
      const X = colX[x], x0 = Math.floor(X), tx = X - x0;
      const v = (fa[la + x0] * (1 - tx) + fa[la + x0 + 1] * tx) * (1 - ty) + (fb[lb + x0] * (1 - tx) + fb[lb + x0 + 1] * tx) * ty;
      alt[y * LARGURA + x] = Math.max(-32000, Math.min(32000, Math.round(v)));
    }
    if (y % 2000 === 0) console.log(`    linha ${y}/${ALTURA} (${tempo(t0)})`);
  }
  return alt;
}

// ---------------- 2. Desenho de linhas e polígonos -----------------------
function carimbo(cx, cy, raio, marca) {
  const r = Math.ceil(raio), r2 = raio * raio;
  for (let dy = -r; dy <= r; dy++)
    for (let dx = -r; dx <= r; dx++) {
      if (dx * dx + dy * dy > r2) continue;
      const x = cx + dx, y = cy + dy;
      if (x >= 0 && x < LARGURA && y >= 0 && y < ALTURA) marca(y * LARGURA + x);
    }
}

// Linha grossa: carimba um disco a cada passo, sem furos na diagonal.
function linhaGrossa(coords, raio, marca) {
  for (let k = 0; k < coords.length - 1; k++) {
    let x0 = Math.round(xDeLon(coords[k][0])), y0 = Math.round(yDeLat(coords[k][1]));
    const x1 = Math.round(xDeLon(coords[k + 1][0])), y1 = Math.round(yDeLat(coords[k + 1][1]));
    const dx = Math.abs(x1 - x0), dy = -Math.abs(y1 - y0), sx = x0 < x1 ? 1 : -1, sy = y0 < y1 ? 1 : -1;
    let err = dx + dy;
    for (;;) {
      carimbo(x0, y0, raio, marca);
      if (x0 === x1 && y0 === y1) break;
      const e2 = 2 * err;
      if (e2 >= dy && e2 <= dx) carimbo(x0 + sx, y0, raio, marca);
      if (e2 >= dy) { err += dy; x0 += sx; }
      if (e2 <= dx) { err += dx; y0 += sy; }
    }
  }
}

function preencherPoligono(aneis, marca) {
  let yMin = Infinity, yMax = -Infinity;
  const pts = aneis.map((a) => a.map(([lon, lat]) => [xDeLon(lon), yDeLat(lat)]));
  for (const a of pts) for (const [, y] of a) { yMin = Math.min(yMin, y); yMax = Math.max(yMax, y); }
  for (let y = Math.max(0, Math.ceil(yMin)); y <= Math.min(ALTURA - 1, Math.floor(yMax)); y++) {
    const cruz = [];
    for (const a of pts)
      for (let k = 0; k < a.length - 1; k++) {
        const [x1, y1] = a[k], [x2, y2] = a[k + 1];
        if ((y1 <= y && y2 > y) || (y2 <= y && y1 > y)) cruz.push(x1 + (y - y1) / (y2 - y1) * (x2 - x1));
      }
    cruz.sort((p, q) => p - q);
    for (let k = 0; k + 1 < cruz.length; k += 2)
      for (let x = Math.max(0, Math.ceil(cruz[k])); x <= Math.min(LARGURA - 1, Math.floor(cruz[k + 1])); x++) marca(y * LARGURA + x);
  }
}

function geometrias(feature) {
  const g = feature.geometry;
  if (!g) return [];
  if (g.type === "Polygon" || g.type === "LineString") return [g.coordinates];
  if (g.type === "MultiPolygon" || g.type === "MultiLineString") return g.coordinates;
  return [];
}

// ---------------- 3. Mar: inundação por faixas a partir das bordas ------
function inundarMar(alt) {
  const mar = new Uint8Array(N);
  const pilha = [];
  const pode = (i) => !mar[i] && alt[i] <= 0;
  const semear = (x, y) => { if (x >= 0 && y >= 0 && x < LARGURA && y < ALTURA && pode(y * LARGURA + x)) pilha.push(x, y); };
  for (let x = 0; x < LARGURA; x++) { semear(x, 0); semear(x, ALTURA - 1); }
  for (let y = 0; y < ALTURA; y++) { semear(0, y); semear(LARGURA - 1, y); }
  for (const [lon, lat] of SEMENTES_MAR) semear(Math.round(xDeLon(lon)), Math.round(yDeLat(lat)));
  while (pilha.length) {
    const y = pilha.pop(), x = pilha.pop(), base = y * LARGURA;
    if (!pode(base + x)) continue;
    let xe = x, xd = x;
    while (xe > 0 && pode(base + xe - 1)) xe--;
    while (xd < LARGURA - 1 && pode(base + xd + 1)) xd++;
    for (let k = xe; k <= xd; k++) mar[base + k] = 1;
    for (const ny of [y - 1, y + 1]) {
      if (ny < 0 || ny >= ALTURA) continue;
      const nb = ny * LARGURA;
      let dentro = false;
      for (let k = xe; k <= xd; k++) {
        if (pode(nb + k)) { if (!dentro) { pilha.push(k, ny); dentro = true; } }
        else dentro = false;
      }
    }
  }
  return mar;
}

// ---------------- 4. Distância (chanfro 3-4) até um conjunto ------------
// Resultado em "terços de pixel" (3 = 1 pixel), até 60000.
function distancia(ehOrigem) {
  const INF = 60000, d = new Uint16Array(N).fill(INF);
  for (let i = 0; i < N; i++) if (ehOrigem(i)) d[i] = 0;
  const W = LARGURA;
  for (let y = 0; y < ALTURA; y++)
    for (let x = 0; x < W; x++) {
      const i = y * W + x;
      let v = d[i];
      if (v === 0) continue;
      if (x > 0 && d[i - 1] + 3 < v) v = d[i - 1] + 3;
      if (y > 0) {
        if (d[i - W] + 3 < v) v = d[i - W] + 3;
        if (x > 0 && d[i - W - 1] + 4 < v) v = d[i - W - 1] + 4;
        if (x < W - 1 && d[i - W + 1] + 4 < v) v = d[i - W + 1] + 4;
      }
      d[i] = v > INF ? INF : v;
    }
  for (let y = ALTURA - 1; y >= 0; y--)
    for (let x = W - 1; x >= 0; x--) {
      const i = y * W + x;
      let v = d[i];
      if (v === 0) continue;
      if (x < W - 1 && d[i + 1] + 3 < v) v = d[i + 1] + 3;
      if (y < ALTURA - 1) {
        if (d[i + W] + 3 < v) v = d[i + W] + 3;
        if (x < W - 1 && d[i + W + 1] + 4 < v) v = d[i + W + 1] + 4;
        if (x > 0 && d[i + W - 1] + 4 < v) v = d[i + W - 1] + 4;
      }
      d[i] = v > INF ? INF : v;
    }
  return d;
}

// ---------------- 5. Clima numa grade reduzida -------------------------
function gradeClima() {
  const anc = ANCORAS_CLIMA.map(([, lat, lon, temp, chuva, altCidade]) => ({
    lat, lon, t0: temp + altCidade * QUEDA_TEMP_POR_METRO, logChuva: Math.log(Math.max(1, chuva)),
  }));
  const gw = Math.ceil(LARGURA / CLIMA_R) + 1, gh = Math.ceil(ALTURA / CLIMA_R) + 1;
  const t = new Float32Array(gw * gh), c = new Float32Array(gw * gh);
  for (let gy = 0; gy < gh; gy++) {
    const lat = LAT_MAX - (gy * CLIMA_R + 0.5) * D_LAT, cosLat = Math.cos(lat * Math.PI / 180);
    for (let gx = 0; gx < gw; gx++) {
      const lon = LON_MIN + (gx * CLIMA_R + 0.5) * D_LON;
      let sp = 0, st = 0, sc = 0;
      for (const a of anc) {
        const dl = (a.lon - lon) * cosLat, dp = a.lat - lat;
        const w = 1 / Math.pow(dl * dl + dp * dp + 0.01, IDW_POTENCIA / 2);
        sp += w; st += w * a.t0; sc += w * a.logChuva;
      }
      t[gy * gw + gx] = st / sp;
      c[gy * gw + gx] = Math.exp(sc / sp);
    }
  }
  return { gw, gh, t, c };
}

// ---------------- Principal ---------------------------------------------
function principal() {
  const t0 = Date.now();
  console.log(`Mapa: ${LARGURA} x ${ALTURA} pixels (~${KM_CELULA.toFixed(3)} km cada, ${(N / 1e6).toFixed(0)} milhões)`);
  const alt = lerRelevo();

  console.log(`2/9 Abrindo os estreitos e inundando o mar... (${tempo(t0)})`);
  for (const [lon0, lat0, lon1, lat1] of Object.values(ESTREITOS)) {
    const x0 = Math.max(1, Math.round(xDeLon(lon0))), x1 = Math.min(LARGURA - 2, Math.round(xDeLon(lon1)));
    const y0 = Math.max(1, Math.round(yDeLat(lat1))), y1 = Math.min(ALTURA - 2, Math.round(yDeLat(lat0)));
    for (let passada = 0; passada < ESTREITO_ALARGAR; passada++) {
      const virar = [];
      for (let y = y0; y <= y1; y++)
        for (let x = x0; x <= x1; x++) {
          const i = y * LARGURA + x;
          if (alt[i] > 0 && (alt[i - 1] <= 0 || alt[i + 1] <= 0 || alt[i - LARGURA] <= 0 || alt[i + LARGURA] <= 0)) virar.push(i);
        }
      for (const i of virar) alt[i] = -5;
    }
  }
  const mar = inundarMar(alt);
  // Limpa "pontinhos" de água/terra perto do nível do mar (ruído do relevo).
  let limpos = 0;
  for (let passada = 0; passada < 2; passada++) {
    const antes = mar.slice();
    for (let y = 1; y < ALTURA - 1; y++)
      for (let x = 1; x < LARGURA - 1; x++) {
        const i = y * LARGURA + x;
        if (alt[i] < -4 || alt[i] > 4) continue;
        let n = 0;
        for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) n += antes[i + dy * LARGURA + dx];
        const novo = n >= 5 ? 1 : 0;
        if (novo !== antes[i]) { mar[i] = novo; if (!novo && alt[i] < 1) alt[i] = 1; limpos++; }
      }
  }
  console.log(`    ${limpos} pixels de ruído limpos na costa`);

  console.log(`3/9 Ilhas pequenas, lagos e rios... (${tempo(t0)})`);
  let ilhasNovas = 0;
  for (const f of lerJson("ne_10m_minor_islands.geojson").features)
    for (const aneis of geometrias(f)) {
      const cel = [];
      preencherPoligono(aneis, (i) => cel.push(i));
      if (cel.length === 0) {
        const [lon, lat] = aneis[0][0];
        const x = Math.round(xDeLon(lon)), y = Math.round(yDeLat(lat));
        if (x >= 0 && y >= 0 && x < LARGURA && y < ALTURA) cel.push(y * LARGURA + x);
      }
      if (cel.length && cel.every((i) => mar[i])) {
        for (const i of cel) { mar[i] = 0; if (alt[i] < 3) alt[i] = 3; }
        ilhasNovas++;
      }
    }
  console.log(`    ${ilhasNovas} ilhas pequenas acrescentadas`);

  const flags = new Uint8Array(N);
  for (let i = 0; i < N; i++) if (!mar[i]) flags[i] = F_TERRA;
  for (const arq of ["ne_10m_lakes.geojson", "ne_10m_lakes_europe.geojson"])
    for (const f of lerJson(arq).features)
      for (const aneis of geometrias(f))
        preencherPoligono(aneis, (i) => { if (flags[i] & F_TERRA) flags[i] = F_LAGO; });

  // Rios: classe guardada nos bits 16/32 do byte de marcas.
  let nRios = 0;
  for (const arq of ["ne_10m_rivers_lake_centerlines.geojson", "ne_10m_rivers_europe.geojson"])
    for (const f of lerJson(arq).features) {
      const p = f.properties || {};
      if (!/river/i.test(p.featurecla || "")) continue;
      if (/canal/i.test(`${p.name || ""} ${p.name_en || ""}`)) continue; // sem canais modernos (Suez etc.)
      const sr = Number(p.scalerank) || 10, raio = raioDoRio(sr), classe = classeDoRio(sr);
      let tocou = false;
      for (const linha of geometrias(f))
        linhaGrossa(linha, raio, (i) => {
          if (!(flags[i] & F_TERRA)) return;
          tocou = true;
          const atual = (flags[i] >> 4) & 3;
          flags[i] = (flags[i] & ~48) | F_RIO | (Math.max(atual, classe) << 4);
        });
      if (tocou) nRios++;
    }
  console.log(`    ${nRios} trechos de rio desenhados`);

  console.log(`4/9 Distâncias até o mar, a terra e os rios... (${tempo(t0)})`);
  const distMar = distancia((i) => mar[i] === 1);
  const distTerra = distancia((i) => (flags[i] & F_TERRA) !== 0);
  const distRio = distancia((i) => ((flags[i] >> 4) & 3) >= 2);

  console.log(`5/9 Clima... (${tempo(t0)})`);
  const clima = gradeClima();
  const chuvaEm = (x, y, h) => {
    const fx = x / CLIMA_R, fy = y / CLIMA_R, x0 = Math.floor(fx), y0 = Math.floor(fy), tx = fx - x0, ty = fy - y0, k = y0 * clima.gw + x0, g = clima.c;
    const base = (g[k] * (1 - tx) + g[k + 1] * tx) * (1 - ty) + (g[k + clima.gw] * (1 - tx) + g[k + clima.gw + 1] * tx) * ty;
    return base * Math.min(CHUVA_OROGRAFICA_MAX, 1 + Math.max(0, h - 300) / 1000 * CHUVA_OROGRAFICA);
  };

  console.log(`6/9 Biomas com as regras de [biomas] do balanco.cfg... (${tempo(t0)})`);
  const cb = lerSecaoCfg("biomas"), cc = lerSecaoCfg("clima");
  const u = (km) => (km / KM_CELULA) * 3; // km -> unidades de distância (terços de pixel)
  const bioma = new Uint8Array(N), conta = new Array(NOMES_BIOMA.length).fill(0);
  const litoral = u(cb.litoral_dist_costa_km), margem = u(cc.margem_rio_km);
  for (let y = 0; y < ALTURA; y++)
    for (let x = 0; x < LARGURA; x++) {
      const i = y * LARGURA + x, f = flags[i];
      let b;
      if (f & F_LAGO) b = B.LAGO;
      else if (!(f & F_TERRA)) {
        b = B.MAR;
        if (distTerra[i] <= 6) flags[i] |= F_COSTA; // espuma junto à costa
      } else {
        const a = Math.max(0, alt[i]), ch = chuvaEm(x, y, a), dr = distRio[i];
        if (distMar[i] <= litoral) flags[i] |= F_COSTA;
        if (dr <= margem) flags[i] |= F_MARGEM;
        if (a >= cb.pico_altitude) b = B.PICO;                       // inabitável
        else if (a >= cb.montanha_altitude) b = B.MONTANHA;
        else if ((dr <= u(cb.delta_dist_rio_km) && a <= cb.delta_altitude_max) ||
                 (dr <= u(cb.delta_baixada_dist_rio_km) && a <= cb.delta_baixada_altitude_max)) b = B.DELTA;
        else if (distMar[i] <= litoral && a <= cb.litoral_altitude_max) b = B.LITORAL;
        else if (ch <= cb.deserto_profundo_chuva_max) b = B.DESERTO_PROFUNDO; // inabitável
        else if (ch <= cb.deserto_chuva_max) b = B.DESERTO;
        else if (ch >= cb.floresta_chuva_min && a >= cb.floresta_altitude_min) b = B.FLORESTA;
        else if (a >= cb.colinas_altitude_min || ch < cb.colinas_chuva_max) b = B.COLINAS;
        else b = B.PLANICIE;
      }
      bioma[i] = b;
      conta[b]++;
    }
  const nTerra = N - conta[B.MAR] - conta[B.LAGO];
  console.log("    " + conta.map((n, k) => k > 1 ? `${NOMES_BIOMA[k]} ${(100 * n / nTerra).toFixed(1)}%` : "").filter(Boolean).join(" · "));

  // ================= Células (N x N pixels) ==============================
  console.log(`7/9 Juntando os pixels em células de ${CEL}x${CEL}... (${tempo(t0)})`);
  const CW = Math.ceil(LARGURA / CEL), CH = Math.ceil(ALTURA / CEL), NC = CW * CH;
  const KM_CEL = KM_CELULA * CEL, M_CEL = METROS_CELULA * CEL;
  const cBioma = new Uint8Array(NC), cFlags = new Uint8Array(NC), cAlt = new Float32Array(NC);
  const cRioPx = new Uint8Array(NC);
  // Células dentro das caixas dos estreitos: se tiver água, fica água (o estreito não fecha).
  const estreitoCel = new Uint8Array(NC);
  for (const [lon0, lat0, lon1, lat1] of Object.values(ESTREITOS)) {
    const x0 = Math.floor(xDeLon(lon0) / CEL), x1 = Math.floor(xDeLon(lon1) / CEL);
    const y0 = Math.floor(yDeLat(lat1) / CEL), y1 = Math.floor(yDeLat(lat0) / CEL);
    for (let y = Math.max(0, y0); y <= Math.min(CH - 1, y1); y++)
      for (let x = Math.max(0, x0); x <= Math.min(CW - 1, x1); x++) estreitoCel[y * CW + x] = 1;
  }
  const histo = new Int32Array(NOMES_BIOMA.length);
  for (let cy = 0; cy < CH; cy++)
    for (let cx = 0; cx < CW; cx++) {
      let terra = 0, lago = 0, marN = 0, somaT = 0, somaA = 0, costa = 0, margemN = 0, rioPx = 0, classe = 0;
      histo.fill(0);
      for (let y = cy * CEL; y < Math.min(ALTURA, cy * CEL + CEL); y++)
        for (let x = cx * CEL; x < Math.min(LARGURA, cx * CEL + CEL); x++) {
          const i = y * LARGURA + x, f = flags[i];
          if (f & F_TERRA) {
            terra++; somaT += Math.max(0, alt[i]); histo[bioma[i]]++;
            if (f & F_COSTA) costa++;
            if (f & F_MARGEM) margemN++;
            if (f & F_RIO) { rioPx++; classe = Math.max(classe, (f >> 4) & 3); }
          } else {
            if (f & F_LAGO) lago++; else marN++;
            somaA += Math.min(0, alt[i]);
          }
        }
      const c = cy * CW + cx, tot = terra + lago + marN;
      const virarAgua = estreitoCel[c] && marN > 0;
      if (!virarAgua && terra >= tot * 0.4) {
        let b = 2;
        for (let k = 2; k < histo.length; k++) if (histo[k] > histo[b]) b = k;
        let f = F_TERRA;
        if (costa * 2 >= terra) f |= F_COSTA;
        if (margemN * 2 >= terra) f |= F_MARGEM;
        if (rioPx >= CEL) f |= F_RIO | (classe << 4);
        cBioma[c] = b; cFlags[c] = f; cAlt[c] = somaT / terra; cRioPx[c] = Math.min(255, rioPx);
      } else {
        cBioma[c] = lago > marN ? B.LAGO : B.MAR;
        cFlags[c] = lago > marN ? F_LAGO : 0;
        cAlt[c] = (lago + marN) ? somaA / (lago + marN) : -5;
      }
    }

  // ---- Rios pequenos: a água da chuva "desce" pelo relevo das células ----
  console.log(`8/9 Rios pequenos pelo relevo (por onde a chuva escorre)... (${tempo(t0)})`);
  const cr = lerSecaoCfg("rios");
  const ehTerraC = (c) => (cFlags[c] & F_TERRA) !== 0;
  // Perto dos rios grandes (Natural Earth) não desenha outro rio paralelo.
  const pertoRio = new Uint8Array(NC);
  for (let y = 0; y < CH; y++)
    for (let x = 0; x < CW; x++)
      if (cFlags[y * CW + x] & F_RIO)
        for (let dy = -2; dy <= 2; dy++)
          for (let dx = -2; dx <= 2; dx++) {
            const xx = x + dx, yy = y + dy;
            if (xx >= 0 && yy >= 0 && xx < CW && yy < CH) pertoRio[yy * CW + xx] = 1;
          }
  // Fila de prioridade (heap) pelo nível da água.
  const hp = new Float64Array(NC), hi = new Int32Array(NC);
  let hn = 0;
  const push = (p, i) => {
    let k = hn++;
    while (k > 0) { const pai = (k - 1) >> 1; if (hp[pai] <= p) break; hp[k] = hp[pai]; hi[k] = hi[pai]; k = pai; }
    hp[k] = p; hi[k] = i;
  };
  const pop = () => {
    const topo = hi[0], p = hp[--hn], i = hi[hn];
    let k = 0;
    for (;;) {
      let e = 2 * k + 1;
      if (e >= hn) break;
      if (e + 1 < hn && hp[e + 1] < hp[e]) e++;
      if (hp[e] >= p) break;
      hp[k] = hp[e]; hi[k] = hi[e]; k = e;
    }
    hp[k] = p; hi[k] = i;
    return topo;
  };
  const nivel = new Float64Array(NC), pai = new Int32Array(NC).fill(-1), visto = new Uint8Array(NC);
  const ordem = new Int32Array(NC);
  let no = 0;
  const VX = [1, -1, 0, 0, 1, 1, -1, -1], VY = [0, 0, 1, -1, 1, -1, 1, -1];
  // Começa pela terra que encosta no mar, num lago ou na borda do mapa.
  for (let y = 0; y < CH; y++)
    for (let x = 0; x < CW; x++) {
      const c = y * CW + x;
      if (!ehTerraC(c)) continue;
      let saida = -2;
      if (x === 0 || y === 0 || x === CW - 1 || y === CH - 1) saida = -1;
      for (let k = 0; k < 8 && saida === -2; k++) {
        const xx = x + VX[k], yy = y + VY[k];
        if (xx >= 0 && yy >= 0 && xx < CW && yy < CH && !ehTerraC(yy * CW + xx)) saida = yy * CW + xx;
      }
      if (saida === -2) continue;
      visto[c] = 1; pai[c] = saida; nivel[c] = cAlt[c]; push(nivel[c], c);
    }
  while (hn > 0) {
    const c = pop(), x = c % CW, y = (c - x) / CW;
    ordem[no++] = c;
    for (let k = 0; k < 8; k++) {
      const xx = x + VX[k], yy = y + VY[k];
      if (xx < 0 || yy < 0 || xx >= CW || yy >= CH) continue;
      const n = yy * CW + xx;
      if (visto[n] || !ehTerraC(n)) continue;
      visto[n] = 1;
      pai[n] = c;                                        // a água de n escorre para c
      nivel[n] = Math.max(cAlt[n], nivel[c] + 0.001);    // buracos são "enchidos"
      push(nivel[n], n);
    }
  }
  // Soma a chuva que sobra (chuva - perda) de tudo que escorre para cada célula.
  const vazao = new Float32Array(NC), km2 = KM_CEL * KM_CEL;
  for (let k = no - 1; k >= 0; k--) {
    const c = ordem[k], x = c % CW, y = (c - x) / CW;
    vazao[c] += km2 * Math.max(0, chuvaEm(x * CEL + CEL / 2, y * CEL + CEL / 2, cAlt[c]) - cr.chuva_perdida_mm) / 1000;
    if (pai[c] >= 0 && ehTerraC(pai[c])) vazao[pai[c]] += vazao[c];
  }
  let nPequenos = 0, nTerraC = 0;
  for (let c = 0; c < NC; c++) {
    if (!ehTerraC(c)) continue;
    nTerraC++;
    if ((cFlags[c] & F_RIO) || pertoRio[c] || vazao[c] < cr.vazao_minima) continue;
    cFlags[c] |= F_RIO | (1 << 4);
    nPequenos++;
  }
  // Rios só com ligação "de lado" (sem pular na diagonal), como no Crownage.
  let ligados = 0;
  for (let y = 0; y < CH - 1; y++)
    for (let x = 0; x < CW; x++) {
      const c = y * CW + x;
      if (!(cFlags[c] & F_RIO)) continue;
      for (const dx of [-1, 1]) {
        const xx = x + dx;
        if (xx < 0 || xx >= CW) continue;
        const d = (y + 1) * CW + xx;
        if (!(cFlags[d] & F_RIO)) continue;
        const a = y * CW + xx, b = (y + 1) * CW + x;
        if ((cFlags[a] & F_RIO) || (cFlags[b] & F_RIO)) continue;
        const escolha = ehTerraC(a) ? a : ehTerraC(b) ? b : -1;
        if (escolha < 0) continue;
        const cl = Math.min((cFlags[c] >> 4) & 3, (cFlags[d] >> 4) & 3) || 1;
        cFlags[escolha] = (cFlags[escolha] & ~48) | F_RIO | (cl << 4);
        ligados++;
      }
    }
  console.log(`    ${nPequenos} células de rio pequeno (${(100 * nPequenos / nTerraC).toFixed(1)}% da terra), ${ligados} emendas`);
  {
    const v = [];
    for (let c = 0; c < NC; c += 7) if (ehTerraC(c)) v.push(vazao[c]);
    v.sort((p, q) => p - q);
    console.log(`    vazão: 97% = ${v[Math.floor(v.length * 0.97)].toFixed(0)} · 98% = ${v[Math.floor(v.length * 0.98)].toFixed(0)} · 99% = ${v[Math.floor(v.length * 0.99)].toFixed(0)}`);
  }
  // Espuma: mar encostado na terra.
  for (let y = 0; y < CH; y++)
    for (let x = 0; x < CW; x++) {
      const c = y * CW + x;
      if (cFlags[c] & (F_TERRA | F_LAGO)) continue;
      for (let k = 0; k < 8; k++) {
        const xx = x + VX[k], yy = y + VY[k];
        if (xx >= 0 && yy >= 0 && xx < CW && yy < CH && ehTerraC(yy * CW + xx)) { cFlags[c] |= F_COSTA; break; }
      }
    }

  // Célula em 4 bytes. "passo" = distância (em células) usada para a inclinação.
  const byteAlt = (c) => (cFlags[c] & F_TERRA ? Math.min(255, Math.round(Math.max(0, cAlt[c]) / 20)) : Math.min(255, Math.round(Math.max(0, -cAlt[c]) / 25)));
  const inclinacao = (x, y, passo) => {
    const c = y * CW + x;
    if (!(cFlags[c] & F_TERRA)) return 128;
    const xa = Math.max(0, x - passo), ya = Math.max(0, y - passo), xb = Math.min(CW - 1, x + passo), yb = Math.min(CH - 1, y + passo);
    const s = (Math.max(0, cAlt[ya * CW + xa]) - Math.max(0, cAlt[yb * CW + xb])) / (2 * passo * M_CEL);
    return Math.round(128 + Math.max(-1, Math.min(1, s)) * 127);
  };

  console.log(`9/9 Gravando blocos, visão geral e clima... (${tempo(t0)})`);
  const pastaBlocos = path.join(SAIDA, "blocos");
  fs.rmSync(pastaBlocos, { recursive: true, force: true });
  fs.mkdirSync(pastaBlocos, { recursive: true });
  const nbx = Math.ceil(CW / BLOCO), nby = Math.ceil(CH / BLOCO);
  let bytesTotal = 0;
  for (let by = 0; by < nby; by++)
    for (let bx = 0; bx < nbx; bx++) {
      const x0 = bx * BLOCO, y0 = by * BLOCO;
      const w = Math.min(BLOCO, CW - x0), h = Math.min(BLOCO, CH - y0);
      const px = Buffer.alloc(w * h * 4);
      for (let y = 0; y < h; y++)
        for (let x = 0; x < w; x++) {
          const c = (y0 + y) * CW + x0 + x, o = (y * w + x) * 4;
          px[o] = cBioma[c]; px[o + 1] = byteAlt(c); px[o + 2] = cFlags[c]; px[o + 3] = inclinacao(x0 + x, y0 + y, 1);
        }
      const gz = zlib.gzipSync(px, { level: 6 });
      bytesTotal += gz.length;
      fs.writeFileSync(path.join(pastaBlocos, `b_${bx}_${by}.bin.gz`), gz);
    }

  const vw = Math.ceil(CW / VISAO), vh = Math.ceil(CH / VISAO);
  const vis = Buffer.alloc(vw * vh * 4);
  for (let oy = 0; oy < vh; oy++)
    for (let ox = 0; ox < vw; ox++) {
      const x = Math.min(CW - 1, ox * VISAO + VISAO / 2), y = Math.min(CH - 1, oy * VISAO + VISAO / 2);
      const c = y * CW + x, o = (oy * vw + ox) * 4;
      let f = cFlags[c];
      // Rios médios e grandes continuam visíveis de longe.
      if (f & F_TERRA)
        for (let dy = 0; dy < VISAO; dy++)
          for (let dx = 0; dx < VISAO; dx++) {
            const yy = oy * VISAO + dy, xx = ox * VISAO + dx;
            if (yy >= CH || xx >= CW) continue;
            const fj = cFlags[yy * CW + xx];
            if ((fj & F_TERRA) && ((fj >> 4) & 3) >= 2) f = (f & ~48) | F_RIO | (Math.max((f >> 4) & 3, (fj >> 4) & 3) << 4);
          }
      vis[o] = cBioma[c]; vis[o + 1] = byteAlt(c); vis[o + 2] = f; vis[o + 3] = inclinacao(x, y, VISAO);
    }
  fs.writeFileSync(path.join(SAIDA, "visao_geral.bin.gz"), zlib.gzipSync(vis, { level: 6 }));
  const cl = Buffer.alloc(clima.gw * clima.gh * 2);
  for (let k = 0; k < clima.gw * clima.gh; k++) {
    cl[k] = Math.max(0, Math.min(255, Math.round((clima.t[k] + 20) * 5)));
    cl[clima.gw * clima.gh + k] = Math.max(0, Math.min(255, Math.round(clima.c[k] / 20)));
  }
  fs.writeFileSync(path.join(SAIDA, "clima.bin.gz"), zlib.gzipSync(cl));
  for (const velho of ["dados.bin.gz"]) fs.rmSync(path.join(SAIDA, velho), { force: true });

  const info = {
    largura: CW, altura: CH, bloco: BLOCO, blocos_x: nbx, blocos_y: nby, pixels_por_celula: CEL,
    visao_reducao: VISAO, visao_largura: vw, visao_altura: vh,
    lon_min: LON_MIN, lon_max: LON_MIN + CW * CEL * D_LON, lat_min: LAT_MAX - CH * CEL * D_LAT, lat_max: LAT_MAX,
    km_por_celula: Number(KM_CEL.toFixed(4)), metros_por_celula: Number(M_CEL.toFixed(1)),
    clima: { largura: clima.gw, altura: clima.gh, reducao: CLIMA_R / CEL, queda_temp_por_metro: QUEDA_TEMP_POR_METRO,
      chuva_orografica: CHUVA_OROGRAFICA, chuva_orografica_max: CHUVA_OROGRAFICA_MAX },
    pixel: {
      R: "bioma (ver scripts/Biomas.gd)",
      G: "terra: metros = valor*20 | mar: profundidade = valor*25",
      B: "marcas: 1 terra, 2 rio, 4 lago, 8 costa, 16+32 classe do rio (1-3), 64 margem de rio",
      A: "inclinacao: (valor-128)/127",
    },
  };
  fs.writeFileSync(path.join(SAIDA, "mapa_info.json"), JSON.stringify(info, null, 2));
  console.log(`Pronto em ${tempo(t0)}! Mapa de ${CW} x ${CH} células, ${nbx * nby} blocos, ${(bytesTotal / 1e6).toFixed(0)} MB.`);
}

principal();
