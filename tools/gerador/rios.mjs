// rios.mjs — desenha os rios no mapa.
// 1. Grandes e médios: nomes e importância do Natural Earth, encaixados no
//    fundo dos vales do relevo.
// 2. Pequenos: por onde a água da chuva escorre morro abaixo e se junta.
// Cada rio tem largura conforme a importância e um EIXO de 1 célula.
import { F, KM_CELULA, LARGURA, classeRio, etapa, lerJson, lerSecaoCfg } from "./grade.mjs";
import { linha, partes } from "./desenho.mjs";
import { suavizar } from "./caminho.mjs";
import { MA, ML, MN, TERRA, VX, VY, reduzirTipo } from "./meia_grade.mjs";

const cfg = lerSecaoCfg("rios");
const KM2 = (2 * KM_CELULA) ** 2;

// Mistura dois valores; t vai de 0 a 1.
const entre = (a, b, t) => a + (b - a) * Math.max(0, Math.min(1, t));

/** Largura (células) de um rio do Natural Earth: 1 = o mais importante. */
const larguraPorImportancia = (sr) => Math.round(entre(cfg.largura_maior, cfg.largura_media, (sr - 1) / (cfg.importancia_maxima - 1)));

/** Largura (células) de um rio pequeno: cresce conforme junta água. */
const larguraPorVazao = (v) => Math.round(entre(cfg.largura_menor, cfg.largura_media,
  (Math.sqrt(v) - Math.sqrt(cfg.vazao_minima)) / (Math.sqrt(cfg.vazao_media) - Math.sqrt(cfg.vazao_minima))));

function tracar(marcas, pontos, classe, largura) {
  const pintar = (espessura, bits) => {
    for (let k = 0; k + 1 < pontos.length; k++)
      linha(...pontos[k], ...pontos[k + 1], espessura, (i) => {
        if (!(marcas[i] & F.TERRA)) return;
        marcas[i] = (marcas[i] & ~48) | bits | (Math.max(classeRio(marcas[i]), classe) << 4);
      });
  };
  pintar(largura, F.RIO);
  pintar(1, F.RIO | F.EIXO);
}

/** Rios grandes (classe 3) e médios (classe 2) do Natural Earth. */
export function riosPrincipais(marcas, altM, caminho) {
  const raio = Math.round(cfg.encaixe_km / (2 * KM_CELULA));
  // Dificuldade = quanto a célula está acima do fundo do vale ali perto.
  const peso = (_, n) => {
    const x = n % ML, y = (n - x) / ML;
    let fundo = altM[n];
    for (let dy = -2; dy <= 2; dy++)
      for (let dx = -2; dx <= 2; dx++) {
        const xx = x + dx, yy = y + dy;
        if (xx >= 0 && yy >= 0 && xx < ML && yy < MA && altM[yy * ML + xx] < fundo) fundo = altM[yy * ML + xx];
      }
    return 1 + Math.min(40, altM[n] - fundo) / 4;
  };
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
          tracar(marcas, suavizar(c), sr <= cfg.importancia_grande ? 3 : 2, larguraPorImportancia(sr));
          trechos++;
        }
      }
    }
  etapa(`  ${trechos} trechos de rio grande ou médio`);
}

// Corta o traçado nos pedaços que ficam dentro do mapa.
function dentroDoMapa(coords) {
  const pedacos = [];
  let atual = [];
  for (const c of coords) {
    if (c[0] > -10 && c[0] < 42 && c[1] > 27 && c[1] < 48) atual.push(c);
    else { if (atual.length > 1) pedacos.push(atual); atual = []; }
  }
  if (atual.length > 1) pedacos.push(atual);
  return pedacos;
}

/** Rios pequenos, calculados pelo escoamento da chuva. */
export function riosPequenos(marcas, altM, chuvaEm) {
  const tipo = reduzirTipo(marcas);
  const { ordem, total, desce } = escoamento(tipo, altM);
  const abaixo = (c) => { const k = desce[c]; return k === 255 ? -1 : c + VX[k] + VY[k] * ML; };

  // Soma a água que sobra da chuva, de cima para baixo.
  const vazao = new Float32Array(MN);
  for (let k = total - 1; k >= 0; k--) {
    const c = ordem[k], x = c % ML, y = (c - x) / ML;
    vazao[c] += KM2 * Math.max(0, chuvaEm(2 * x, 2 * y, altM[c]) - cfg.chuva_perdida_mm) / 1000;
    const p = abaixo(c);
    if (p >= 0) vazao[p] += vazao[c];
  }

  // Comprimento de cada rio e qual afluente é a continuação principal.
  const eh = (c) => c >= 0 && tipo[c] === TERRA && vazao[c] >= cfg.vazao_minima;
  const comp = new Uint16Array(MN), principal = new Uint8Array(MN).fill(255);
  for (let k = total - 1; k >= 0; k--) {
    const c = ordem[k];
    if (!eh(c)) continue;
    comp[c]++;
    const p = abaixo(c);
    if (eh(p) && comp[c] > comp[p]) { comp[p] = comp[c]; principal[p] = desce[c]; }
  }
  // Fica só quem é comprido o bastante (os curtinhos são cortados na raiz).
  const minimo = cfg.comprimento_minimo_km / (2 * KM_CELULA);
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
    return [Math.round(sx / n * 2 + 0.5), Math.round(sy / n * 2 + 0.5)];
  };
  for (let k = 0; k < total; k++) {
    const c = ordem[k];
    if (!fica[c]) continue;
    const p = abaixo(c);
    if (p < 0) continue;
    const destino = fica[p] ? posicao(p) : [(p % ML) * 2, Math.floor(p / ML) * 2];
    tracar(marcas, [posicao(c), destino], vazao[c] >= cfg.vazao_media ? 2 : 1, larguraPorVazao(vazao[c]));
  }
  etapa(`  rios pequenos: ${(celulas * 2 * KM_CELULA / 1000).toFixed(0)} mil km`);
}

// Para onde a água de cada célula desce. Enche os buracos do relevo a partir
// das saídas (mar, lagos, rios já desenhados e borda do mapa), por altitude.
function escoamento(tipo, altM) {
  const BASE = 600, NIVEIS = 6000;
  const primeiro = new Int32Array(NIVEIS).fill(-1), ultimo = new Int32Array(NIVEIS).fill(-1);
  const proximo = new Int32Array(MN), ordem = new Int32Array(MN);
  const desce = new Uint8Array(MN).fill(255), visto = new Uint8Array(MN);
  let total = 0;
  const por = (c, minimo) => {
    const n = Math.min(NIVEIS - 1, Math.max(0, altM[c] + BASE, minimo));
    visto[c] = 1; proximo[c] = -1;
    if (primeiro[n] < 0) primeiro[n] = c; else proximo[ultimo[n]] = c;
    ultimo[n] = c;
  };
  for (let y = 0; y < MA; y++)
    for (let x = 0; x < ML; x++) {
      const c = y * ML + x;
      if (tipo[c] !== TERRA) continue;
      if (x === 0 || y === 0 || x === ML - 1 || y === MA - 1) { por(c, 0); continue; }
      for (let k = 0; k < 8; k++)
        if (tipo[c + VX[k] + VY[k] * ML] !== TERRA) { desce[c] = k; por(c, 0); break; }
    }
  for (let n = 0; n < NIVEIS; n++)
    while (primeiro[n] >= 0) {
      const c = primeiro[n], x = c % ML, y = (c - x) / ML;
      primeiro[n] = proximo[c];
      ordem[total++] = c;
      for (let k = 0; k < 8; k++) {
        const xx = x + VX[k], yy = y + VY[k];
        if (xx < 0 || yy < 0 || xx >= ML || yy >= MA) continue;
        const v = yy * ML + xx;
        if (visto[v] || tipo[v] !== TERRA) continue;
        desce[v] = k ^ (k < 4 ? 1 : 3);   // direção contrária: de v para c
        por(v, n);
      }
    }
  return { ordem, total, desce };
}
