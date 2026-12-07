// agua.mjs — separa água de terra: o mar (inundado a partir das bordas,
// com estreitos alargados e ilhotas) para o mapa inteiro, em bits; e, por
// faixa, as marcas de terra e lago com a costa limpa.
import { ALTURA, F, LARGURA, lerJson, xDeLon, yDeLat } from "./grade.mjs";
import { Bits } from "./bits.mjs";
import { linha, linhasDoPoligono, partes, poligono } from "./desenho.mjs";
import { lerLinhas } from "./relevo.mjs";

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
// Estreitos que de longe parecem fechados: viram água ao longo da linha
// [lon, lat], com CANAL_LARGURA células.
const CANAIS = {
  "Dardanelos (Kilitbahir-Çanakkale)": [[26.385, 40.18], [26.4, 40.2], [26.425, 40.215], [26.445, 40.225]],
};
const CANAL_LARGURA = 10;
// Pontos no mar para inundar mares fechados (Negro, Mármara, Azov).
const SEMENTES_MAR = [[34.0, 43.5], [28.0, 40.75], [36.5, 45.5], [36.0, 46.3]];
// Mares fechados abaixo do nível do oceano: inundados a partir de um ponto,
// só até a altitude da sua superfície (a margem baixa em volta é terra).
// caixa = [lon mín, lat mín, lon máx, lat máx].
const MARES_FECHADOS = [{ nome: "Cáspio", semente: [51.0, 42.0], nivel: -28.5, caixa: [46.5, 36.5, 55.5, 47.3] }];
const MAPA_INTEIRO = { largura: LARGURA, y0: 0, y1: ALTURA };
const MAPA_INTEIRO_CAIXA = { x0: 0, y0: 0, x1: LARGURA - 1, y1: ALTURA - 1 };

/** O mar do mapa inteiro (bits), a partir das células baixas ("agua"). */
export function separarMar(agua) {
  abrirCanais(agua);
  alargarEstreitos(agua);
  const mar = inundarMar(agua);
  inundarFechados(mar);
  ilhotas(mar);
  return mar;
}

/** Lagos do Natural Earth: [{ aneis, y0, y1 }] (linhas que ocupam). */
export function lerLagos() {
  const lagos = [];
  for (const arq of ["ne_10m_lakes.geojson", "ne_10m_lakes_europe.geojson"])
    for (const f of lerJson(arq).features)
      for (const aneis of partes(f)) {
        const [y0, y1] = linhasDoPoligono(aneis);
        if (y1 >= 0 && y0 < ALTURA) lagos.push({ aneis, y0, y1 });
      }
  return lagos;
}

/** Marcas (terra ou lago; 0 = mar) das linhas da área. "alt" cobre as mesmas linhas. */
export function marcasDaFaixa(mar, alt, area, lagos) {
  const W = LARGURA, linhas = area.y1 - area.y0, m = new Uint8Array(linhas * W);
  for (let y = area.y0; y < area.y1; y++)
    for (let x = 0, o = (y - area.y0) * W; x < W; x++) m[o + x] = mar.tem(x, y);
  limparCosta(m, alt, area);
  const marcas = new Uint8Array(linhas * W);
  for (let i = 0; i < m.length; i++) if (!m[i]) marcas[i] = F.TERRA;
  for (const { aneis, y0, y1 } of lagos) {
    if (y1 < area.y0 || y0 >= area.y1) continue;
    poligono(aneis, area, (x, y) => { const i = (y - area.y0) * W + x; if (marcas[i] & F.TERRA) marcas[i] = F.LAGO; });
  }
  return marcas;
}

function abrirCanais(agua) {
  for (const pontos of Object.values(CANAIS))
    for (let k = 0; k + 1 < pontos.length; k++) {
      const [lon0, lat0] = pontos[k], [lon1, lat1] = pontos[k + 1];
      linha(Math.round(xDeLon(lon0)), Math.round(yDeLat(lat0)), Math.round(xDeLon(lon1)), Math.round(yDeLat(lat1)),
        CANAL_LARGURA, MAPA_INTEIRO, (x, y) => agua.por(x, y));
    }
}

function alargarEstreitos(agua) {
  for (const [lon0, lat0, lon1, lat1] of Object.values(ESTREITOS)) {
    const x0 = Math.max(1, Math.round(xDeLon(lon0))), x1 = Math.min(LARGURA - 2, Math.round(xDeLon(lon1)));
    const y0 = Math.max(1, Math.round(yDeLat(lat1))), y1 = Math.min(ALTURA - 2, Math.round(yDeLat(lat0)));
    for (let passada = 0; passada < ESTREITO_ALARGAR; passada++) {
      const virar = [];
      for (let y = y0; y <= y1; y++)
        for (let x = x0; x <= x1; x++)
          if (!agua.tem(x, y) && (agua.tem(x - 1, y) || agua.tem(x + 1, y) || agua.tem(x, y - 1) || agua.tem(x, y + 1))) virar.push(x, y);
      for (let k = 0; k < virar.length; k += 2) agua.por(virar[k], virar[k + 1]);
    }
  }
}

function inundarMar(agua) {
  const mar = new Bits(), sementes = [];
  for (let x = 0; x < LARGURA; x++) sementes.push(x, 0, x, ALTURA - 1);
  for (let y = 0; y < ALTURA; y++) sementes.push(0, y, LARGURA - 1, y);
  for (const [lon, lat] of SEMENTES_MAR) sementes.push(Math.round(xDeLon(lon)), Math.round(yDeLat(lat)));
  inundar((x, y) => agua.tem(x, y) && !mar.tem(x, y), (x, y) => mar.por(x, y), sementes, MAPA_INTEIRO_CAIXA);
  return mar;
}

function inundarFechados(mar) {
  for (const { semente: [lon, lat], nivel, caixa: [lon0, lat0, lon1, lat1] } of MARES_FECHADOS) {
    const c = { x0: Math.max(0, Math.floor(xDeLon(lon0))), x1: Math.min(LARGURA - 1, Math.ceil(xDeLon(lon1))),
      y0: Math.max(0, Math.floor(yDeLat(lat1))), y1: Math.min(ALTURA - 1, Math.ceil(yDeLat(lat0))) };
    const sx = Math.round(xDeLon(lon)), sy = Math.round(yDeLat(lat));
    if (sx < c.x0 || sx > c.x1 || sy < c.y0 || sy > c.y1) continue;   // fora deste recorte
    const alt = lerLinhas(c.y0, c.y1 + 1);
    inundar((x, y) => alt[(y - c.y0) * LARGURA + x] <= nivel && !mar.tem(x, y), (x, y) => mar.por(x, y), [sx, sy], c);
  }
}

// Inundação por linhas: a partir das sementes [x, y, ...], marca toda célula
// ligada (para os lados) em que pode(x, y), sem sair da caixa.
function inundar(pode, marcar, sementes, c) {
  const pilha = [];
  for (let k = 0; k < sementes.length; k += 2) {
    const x = sementes[k], y = sementes[k + 1];
    if (x >= c.x0 && y >= c.y0 && x <= c.x1 && y <= c.y1 && pode(x, y)) pilha.push(x, y);
  }
  while (pilha.length) {
    const y = pilha.pop(), x = pilha.pop();
    if (!pode(x, y)) continue;
    let xe = x, xd = x;
    while (xe > c.x0 && pode(xe - 1, y)) xe--;
    while (xd < c.x1 && pode(xd + 1, y)) xd++;
    for (let k = xe; k <= xd; k++) marcar(k, y);
    for (const ny of [y - 1, y + 1]) {
      if (ny < c.y0 || ny > c.y1) continue;
      let dentro = false;
      for (let k = xe; k <= xd; k++) {
        if (pode(k, ny)) { if (!dentro) { pilha.push(k, ny); dentro = true; } } else dentro = false;
      }
    }
  }
}

// Tira pontinhos soltos de água/terra perto do nível do mar (ruído do
// relevo). m: 1 = mar. As duas linhas da borda da área ficam como estão.
function limparCosta(m, alt, area) {
  const W = LARGURA, linhas = area.y1 - area.y0;
  for (let passada = 0; passada < 2; passada++) {
    const antes = m.slice();
    for (let l = 1; l < linhas - 1; l++) {
      const y = area.y0 + l;
      if (y < 1 || y > ALTURA - 2) continue;
      for (let x = 1; x < W - 1; x++) {
        const i = l * W + x;
        if (alt[i] < -4 || alt[i] > 4) continue;
        const n = antes[i - W - 1] + antes[i - W] + antes[i - W + 1] + antes[i - 1] + antes[i] + antes[i + 1] +
          antes[i + W - 1] + antes[i + W] + antes[i + W + 1];
        m[i] = n >= 5 ? 1 : 0;
      }
    }
  }
}

// Ilhas pequenas do Natural Earth que o relevo não mostrou.
function ilhotas(mar) {
  for (const f of lerJson("ne_10m_minor_islands.geojson").features)
    for (const aneis of partes(f)) {
      const [y0, y1] = linhasDoPoligono(aneis);
      if (y1 < 0 || y0 >= ALTURA) continue;
      const cel = [];
      poligono(aneis, MAPA_INTEIRO, (x, y) => cel.push(x, y));
      let todas = cel.length > 0;
      for (let k = 0; k < cel.length && todas; k += 2) todas = mar.tem(cel[k], cel[k + 1]) === 1;
      if (todas) for (let k = 0; k < cel.length; k += 2) mar.tirar(cel[k], cel[k + 1]);
    }
}
