// agua.mjs — separa água de terra: mar (inundado a partir das bordas),
// estreitos alargados, ilhotas e lagos.
import { ALTURA, F, LARGURA, N, lerJson, xDeLon, yDeLat } from "./grade.mjs";
import { partes, poligono } from "./desenho.mjs";

// Dentro de cada caixa [lon mín, lat mín, lon máx, lat máx], a água que já
// existe é alargada em ESTREITO_ALARGAR células de cada lado.
const ESTREITOS = {
  "Bósforo": [28.95, 40.98, 29.18, 41.25],
  "Dardanelos": [26.15, 39.98, 26.8, 40.47],
  "Messina": [15.55, 38.1, 15.7, 38.3],
  "Kerch": [36.45, 45.1, 36.7, 45.45],
  "Euripo": [23.55, 38.42, 23.65, 38.52],
};
const ESTREITO_ALARGAR = 2;
// Pontos no mar para inundar mares fechados (Negro, Mármara, Azov).
const SEMENTES_MAR = [[34.0, 43.5], [28.0, 40.75], [36.5, 45.5], [36.0, 46.3]];

/** Devolve as marcas de cada célula (terra, lago ou 0 = mar). Ajusta "alt". */
export function separarAgua(alt) {
  alargarEstreitos(alt);
  const mar = inundarMar(alt);
  limparCosta(alt, mar);
  ilhotas(alt, mar);
  const marcas = new Uint8Array(N);
  for (let i = 0; i < N; i++) if (!mar[i]) marcas[i] = F.TERRA;
  for (const arq of ["ne_10m_lakes.geojson", "ne_10m_lakes_europe.geojson"])
    for (const f of lerJson(arq).features)
      for (const aneis of partes(f)) poligono(aneis, (i) => { if (marcas[i] & F.TERRA) marcas[i] = F.LAGO; });
  return marcas;
}

function alargarEstreitos(alt) {
  for (const [lon0, lat0, lon1, lat1] of Object.values(ESTREITOS)) {
    const x0 = Math.round(xDeLon(lon0)), x1 = Math.round(xDeLon(lon1));
    const y0 = Math.round(yDeLat(lat1)), y1 = Math.round(yDeLat(lat0));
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
}

function inundarMar(alt) {
  const mar = new Uint8Array(N), pilha = [];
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
        if (pode(nb + k)) { if (!dentro) { pilha.push(k, ny); dentro = true; } } else dentro = false;
      }
    }
  }
  return mar;
}

// Tira pontinhos soltos de água/terra perto do nível do mar (ruído do relevo).
function limparCosta(alt, mar) {
  for (let passada = 0; passada < 2; passada++) {
    const antes = mar.slice();
    for (let y = 1; y < ALTURA - 1; y++)
      for (let x = 1; x < LARGURA - 1; x++) {
        const i = y * LARGURA + x;
        if (alt[i] < -4 || alt[i] > 4) continue;
        let n = 0;
        for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) n += antes[i + dy * LARGURA + dx];
        const novo = n >= 5 ? 1 : 0;
        if (novo !== antes[i]) { mar[i] = novo; if (!novo && alt[i] < 1) alt[i] = 1; }
      }
  }
}

// Ilhas pequenas do Natural Earth que o relevo não mostrou.
function ilhotas(alt, mar) {
  for (const f of lerJson("ne_10m_minor_islands.geojson").features)
    for (const aneis of partes(f)) {
      const cel = [];
      poligono(aneis, (i) => cel.push(i));
      if (cel.length && cel.every((i) => mar[i])) for (const i of cel) { mar[i] = 0; if (alt[i] < 3) alt[i] = 3; }
    }
}
