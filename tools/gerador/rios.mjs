// rios.mjs — acha os rios do mapa e os guarda como traços (tracos.mjs),
// pintados depois faixa por faixa.
// 1. Grandes e médios: nomes e importância do Natural Earth, encaixados no
//    fundo dos vales do relevo.
// 2. Pequenos: por onde a água da chuva escorre morro abaixo e se junta.
// Como nos rios de verdade, a largura cresce com a raiz da água que o rio
// carrega (geometria hidráulica, Leopold & Maddock 1953): a nascente é fina
// e o rio engrossa a cada afluente. Cada rio tem um EIXO de 1 célula.
import { F, KM_CELULA, LAT_MAX, LAT_MIN, LON_MAX, LON_MIN, etapa, lerJson, lerSecaoCfg } from "./grade.mjs";
import { carimbo, partes } from "./desenho.mjs";
import { suavizar } from "./caminho.mjs";
import { AREA_REDUZIDA, FATOR, LAGO, MA, ML, MN, RIO, TERRA, VX, VY, paraCheia } from "./grade_reduzida.mjs";
import { calcularVazao } from "./escoamento.mjs";

const cfg = lerSecaoCfg("rios");

// Mistura dois valores; t vai de 0 a 1.
const entre = (a, b, t) => a + (b - a) * Math.max(0, Math.min(1, t));

/** Largura máxima (células) de um rio do Natural Earth: 1 = o mais importante. */
const tetoPorImportancia = (sr) => Math.round(entre(cfg.largura_maior, cfg.largura_media, (sr - 1) / (cfg.importancia_maxima - 1)));

/** Largura (células) pela vazão: fina na nascente, cresce com a raiz da água. */
function larguraPorVazao(v, teto) {
  const raiz0 = Math.sqrt(cfg.vazao_minima), raiz1 = Math.sqrt(cfg.vazao_media);
  const t = Math.max(0, (Math.sqrt(v) - raiz0) / (raiz1 - raiz0));
  return Math.min(teto, Math.round(cfg.largura_nascente + (cfg.largura_media - cfg.largura_nascente) * t));
}

// Guarda o rio trecho a trecho (largura(k) = largura do trecho k) e o eixo.
function tracar(tracos, pontos, classe, largura) {
  for (let k = 0; k + 1 < pontos.length; k++) {
    tracos.juntar(...pontos[k], ...pontos[k + 1], largura(k), F.RIO, classe);
    tracos.juntar(...pontos[k], ...pontos[k + 1], 1, F.RIO | F.EIXO, classe);
  }
}

/** Rios grandes (classe 3) e médios (classe 2) do Natural Earth. Marca-os
 * também na grade reduzida (tipo RIO), como saída para os rios pequenos. */
export function riosPrincipais(tracos, tipo, altR, caminho, chuvaEm) {
  const { vazao } = calcularVazao(tipo, altR, chuvaEm, cfg.chuva_perdida_mm);
  const raio = Math.max(1, Math.round(cfg.encaixe_km / (FATOR * KM_CELULA)));
  // Dificuldade = quanto a célula está acima do fundo do vale ali perto.
  const peso = (_, n) => {
    const x = n % ML, y = (n - x) / ML;
    let fundo = altR[n];
    for (let dy = -2; dy <= 2; dy++)
      for (let dx = -2; dx <= 2; dx++) {
        const xx = x + dx, yy = y + dy;
        if (xx >= 0 && yy >= 0 && xx < ML && yy < MA && altR[yy * ML + xx] < fundo) fundo = altR[yy * ML + xx];
      }
    return 1 + Math.min(40, altR[n] - fundo) / 4;
  };
  const marcarRio = (x, y) => { const i = y * ML + x; if (tipo[i] === TERRA) tipo[i] = RIO; };
  let trechos = 0;
  for (const arq of ["ne_10m_rivers_lake_centerlines.geojson", "ne_10m_rivers_europe.geojson"])
    for (const f of lerJson(arq).features) {
      const p = f.properties || {}, sr = Number(p.scalerank) || 10;
      if (!/river/i.test(p.featurecla || "") || sr > cfg.importancia_maxima) continue;
      if (/canal/i.test(`${p.name || ""} ${p.name_en || ""}`)) continue; // sem canais modernos (Suez etc.)
      for (const coords of partes(f)) {
        for (const pedaco of dentroDoMapa(coords)) {
          const c = caminho(pedaco, raio, peso);
          if (!c) continue;
          const larguras = larguraAoLongo(c, vazao, altR, tipo, tetoPorImportancia(sr));
          c.forEach(([x, y], k) => carimbo(x, y, Math.max(1, Math.round(larguras[k] / FATOR)), AREA_REDUZIDA, marcarRio));
          tracar(tracos, suavizar(c), sr <= cfg.importancia_grande ? 3 : 2, (k) => larguras[k]);
          trechos++;
        }
      }
    }
  etapa(`  ${trechos} trechos de rio grande ou médio`);
}

// Largura de cada trecho de um rio do Natural Earth. Lê a vazão perto de
// cada ponto, acha a nascente (o lado com menos água, ou o mais alto) e não
// deixa o rio afinar rio abaixo. Rio que vem de fora do mapa ou sai de um
// lago já começa largo.
function larguraAoLongo(c, vazao, altR, tipo, teto) {
  const agua = c.map(([x, y]) => {
    let v = 0;
    for (let dy = -2; dy <= 2; dy++)
      for (let dx = -2; dx <= 2; dx++) {
        const xx = x + dx, yy = y + dy;
        if (xx >= 0 && yy >= 0 && xx < ML && yy < MA) v = Math.max(v, vazao[yy * ML + xx]);
      }
    return v;
  });
  const n = c.length, a0 = agua[0], a1 = agua[n - 1];
  const [x0, y0] = c[0], [x1, y1] = c[n - 1];
  const invertido = a0 > a1 * 1.2 || (a1 <= a0 * 1.2 && altR[y0 * ML + x0] < altR[y1 * ML + x1]);
  const ordem = invertido ? [...Array(n).keys()].reverse() : [...Array(n).keys()];
  const [nx, ny] = c[ordem[0]];
  const larguras = new Array(n);
  let atual = vemDeFora(nx, ny, tipo) ? teto : 0;
  for (const k of ordem) {
    atual = Math.max(atual, larguraPorVazao(agua[k], teto));
    larguras[k] = atual;
  }
  // larguras[k] vale para o trecho entre os pontos k e k+1: usa o mais largo.
  return larguras.map((w, k) => Math.max(w, larguras[k + 1] ?? w));
}

// A nascente fica na borda do mapa ou encostada num lago (~6 células)?
function vemDeFora(x, y, tipo) {
  if (x <= 2 || y <= 2 || x >= ML - 3 || y >= MA - 3) return true;
  const r = Math.ceil(6 / FATOR);
  for (let dy = -r; dy <= r; dy++)
    for (let dx = -r; dx <= r; dx++)
      if (tipo[(y + dy) * ML + x + dx] === LAGO) return true;
  return false;
}

// Corta o traçado nos pedaços que ficam dentro do mapa.
function dentroDoMapa(coords) {
  const pedacos = [];
  let atual = [];
  for (const c of coords) {
    if (c[0] > LON_MIN && c[0] < LON_MAX && c[1] > LAT_MIN && c[1] < LAT_MAX) atual.push(c);
    else { if (atual.length > 1) pedacos.push(atual); atual = []; }
  }
  if (atual.length > 1) pedacos.push(atual);
  return pedacos;
}

/** Rios pequenos, calculados pelo escoamento da chuva. */
export function riosPequenos(tracos, tipo, altR, chuvaEm) {
  const { ordem, total, desce, abaixo, vazao } = calcularVazao(tipo, altR, chuvaEm, cfg.chuva_perdida_mm);

  // Comprimento de cada rio e qual afluente é a continuação principal.
  // Abaixo de vazao_minima (até vazao_riacho) o rio é um riacho: 1 célula.
  const eh = (c) => c >= 0 && tipo[c] === TERRA && vazao[c] >= cfg.vazao_riacho;
  const comp = new Uint16Array(MN), principal = new Uint8Array(MN).fill(255);
  for (let k = total - 1; k >= 0; k--) {
    const c = ordem[k];
    if (!eh(c)) continue;
    comp[c]++;
    const p = abaixo(c);
    if (eh(p) && comp[c] > comp[p]) { comp[p] = comp[c]; principal[p] = desce[c]; }
  }
  // Fica só quem é comprido o bastante (os curtinhos são cortados na raiz).
  const minimo = cfg.comprimento_minimo_km / (FATOR * KM_CELULA);
  const fica = new Uint8Array(MN);
  let celulas = 0;
  for (let k = 0; k < total; k++) {
    const c = ordem[k];
    if (!eh(c)) continue;
    const p = abaixo(c);
    const continua = eh(p) && principal[p] === desce[c];
    if ((eh(p) ? fica[p] : 1) && (continua || comp[c] >= minimo)) { fica[c] = 1; celulas++; }
  }

  // Posição suavizada: média com os vizinhos rio acima e rio abaixo.
  const posicao = (c) => {
    let sx = c % ML, sy = (c - sx) / ML, n = 1;
    for (let k = 0, p = abaixo(c); k < 3 && p >= 0 && fica[p]; k++, p = abaixo(p)) { sx += p % ML; sy += Math.floor(p / ML); n++; }
    for (let k = 0, q = c; k < 3 && principal[q] !== 255; k++) {
      const d = principal[q];
      q = q - VX[d] - VY[d] * ML;
      sx += q % ML; sy += Math.floor(q / ML); n++;
    }
    return [Math.round(paraCheia(sx / n)), Math.round(paraCheia(sy / n))];
  };
  for (let k = 0; k < total; k++) {
    const c = ordem[k];
    if (!fica[c]) continue;
    const p = abaixo(c);
    if (p < 0) continue;
    const destino = fica[p] ? posicao(p) : [(p % ML) * FATOR, Math.floor(p / ML) * FATOR];
    const w = vazao[c] < cfg.vazao_minima ? 1 : larguraPorVazao(vazao[c], cfg.largura_media);
    tracar(tracos, [posicao(c), destino], vazao[c] >= cfg.vazao_media ? 2 : 1, () => w);
  }
  etapa(`  rios pequenos: ${(celulas * FATOR * KM_CELULA / 1000).toFixed(0)} mil km`);
}
