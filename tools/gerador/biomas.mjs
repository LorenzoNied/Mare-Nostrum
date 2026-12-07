// biomas.mjs — decide o bioma de cada célula, faixa por faixa, com as regras
// de [biomas] do balanco.cfg e o clima real. Montanha só bloqueia onde é
// bem mais alta que o vale ao lado: fundo de vale e planalto continuam
// habitáveis. O frio vem antes da seca (a tundra e a taiga chovem pouco,
// mas não são deserto); os trópicos (sem inverno) viram savana ou selva.
import { B, F, KM_CELULA, LARGURA, classeRio, etapa, lerSecaoCfg } from "./grade.mjs";
import { R_VALE } from "./derivados.mjs";

const NOMES = ["mar", "lago", "planície", "delta", "litoral", "floresta", "colinas", "montanha", "deserto", "deserto profundo",
  "picos", "tundra", "taiga", "estepe", "savana", "selva", "fora do mapa"];

/** { margem, faixa(alt, marcas, area, y0, y1, fora) -> bioma das linhas [y0, y1), resumo() }.
 * fora = máscara das células fora do mapa (ou null): viram VAZIO. */
export function criarBiomas(clima, vale) {
  const c = lerSecaoCfg("biomas"), margemRio = lerSecaoCfg("clima").margem_rio_km;
  const u = (km) => (km / KM_CELULA) * 3; // km -> terços de célula
  const maiorKm = Math.max(c.litoral_dist_costa_km, c.delta_dist_rio_km, c.delta_baixada_dist_rio_km, margemRio);
  const valeEm = fundoDosVales(vale), conta = new Array(NOMES.length).fill(0), s = {};

  function faixa(alt, marcas, area, y0, y1, fora) {
    const W = LARGURA, linhas = area.y1 - area.y0;
    const distMar = distancia(linhas, (i) => !(marcas[i] & (F.TERRA | F.LAGO)));
    const distRio = distancia(linhas, (i) => classeRio(marcas[i]) >= 2);
    const bioma = new Uint8Array((y1 - y0) * W);
    for (let y = y0; y < y1; y++)
      for (let x = 0; x < W; x++) {
        const i = (y - area.y0) * W + x, j = (y - y0) * W + x;
        if (fora && fora[i]) { bioma[j] = B.VAZIO; continue; }
        if (marcas[i] & F.LAGO) { bioma[j] = B.LAGO; continue; }
        if (!(marcas[i] & F.TERRA)) { bioma[j] = B.MAR; if (pertoDeTerra(marcas, x, y - area.y0, linhas)) marcas[i] |= F.COSTA; continue; }
        const a = Math.max(0, alt[i]), dr = distRio[i], noLitoral = distMar[i] <= u(c.litoral_dist_costa_km);
        clima.amostra(x, y, a, s);
        if (noLitoral) marcas[i] |= F.COSTA;
        if (dr <= u(margemRio)) marcas[i] |= F.MARGEM;
        let b;
        if (a >= c.montanha_altitude && a - valeEm(x, y) >= c.montanha_acima_do_vale) b = a >= c.pico_altitude ? B.PICO : B.MONTANHA;
        else if (s.quente < c.tundra_quente_max) b = B.TUNDRA;
        else if ((dr <= u(c.delta_dist_rio_km) && a <= c.delta_altitude_max) ||
                 (dr <= u(c.delta_baixada_dist_rio_km) && a <= c.delta_baixada_altitude_max)) b = B.DELTA;
        else if (noLitoral && a <= c.litoral_altitude_max) b = B.LITORAL;
        else if (s.frio < c.taiga_frio_max && s.quente < c.taiga_quente_max && s.chuva >= c.taiga_chuva_min) b = B.TAIGA;
        else if (s.chuva <= c.deserto_profundo_chuva_max) b = B.DESERTO_PROFUNDO;
        else if (s.chuva <= c.deserto_chuva_max) b = B.DESERTO;
        else if (s.frio >= c.tropical_frio_min)
          b = (s.chuva >= c.selva_chuva_min && s.seca >= c.selva_seca_min) || s.chuva >= c.selva_chuva_moncao ? B.SELVA : B.SAVANA;
        else if (s.chuva <= c.estepe_chuva_max && s.frio < c.estepe_frio_max) b = B.ESTEPE;
        else if (s.chuva >= c.floresta_chuva_min && a >= c.floresta_altitude_min) b = B.FLORESTA;
        else if (a >= c.colinas_altitude_min || s.chuva < c.colinas_chuva_max) b = B.COLINAS;
        else b = B.PLANICIE;
        bioma[j] = b;
        conta[b]++;
      }
    return bioma;
  }

  function resumo() {
    const terra = conta.reduce((soma, n) => soma + n, 0);
    etapa("  " + conta.map((n, k) => (k > 1 && n ? `${NOMES[k]} ${(100 * n / terra).toFixed(1)}%` : "")).filter(Boolean).join(" · "));
  }

  return { margem: Math.ceil(maiorKm / KM_CELULA) + 6, faixa, resumo };
}

// Espuma: mar a até 2 células da terra. y é a linha dentro da faixa.
const ESPUMA_X = [1, -1, 0, 0, 2, -2, 0, 0, 1, -1, 1, -1], ESPUMA_Y = [0, 0, 1, -1, 0, 0, 2, -2, 1, -1, -1, 1];
function pertoDeTerra(marcas, x, y, linhas) {
  for (let k = 0; k < ESPUMA_X.length; k++) {
    const xx = x + ESPUMA_X[k], yy = y + ESPUMA_Y[k];
    if (xx >= 0 && yy >= 0 && xx < LARGURA && yy < linhas && marcas[yy * LARGURA + xx] & F.TERRA) return true;
  }
  return false;
}

// Altitude do fundo do vale mais perto (menor altitude num raio de ~4 km,
// numa grade reduzida e suavizada).
function fundoDosVales({ g: bruto, gw, gh }) {
  const vizinhos = (o, juntar) => {
    const s = new Float32Array(gw * gh);
    for (let y = 0; y < gh; y++)
      for (let x = 0; x < gw; x++) {
        const v = [];
        for (let dy = -1; dy <= 1; dy++)
          for (let dx = -1; dx <= 1; dx++) {
            const xx = x + dx, yy = y + dy;
            if (xx >= 0 && yy >= 0 && xx < gw && yy < gh) v.push(o[yy * gw + xx]);
          }
        s[y * gw + x] = juntar(v);
      }
    return s;
  };
  let g = vizinhos(bruto, (v) => Math.min(...v));
  g = vizinhos(g, (v) => v.reduce((a, b) => a + b, 0) / v.length);
  return (x, y) => {
    const fx = Math.max(0, x / R_VALE - 0.5), fy = Math.max(0, y / R_VALE - 0.5);
    const x0 = Math.min(gw - 2, Math.floor(fx)), y0 = Math.min(gh - 2, Math.floor(fy)), tx = Math.min(1, fx - x0), ty = Math.min(1, fy - y0), k = y0 * gw + x0;
    return (g[k] * (1 - tx) + g[k + 1] * tx) * (1 - ty) + (g[k + gw] * (1 - tx) + g[k + gw + 1] * tx) * ty;
  };
}

// Distância até um conjunto de células da faixa, em terços de célula (3 = 1 célula).
function distancia(linhas, ehOrigem) {
  const W = LARGURA, n = linhas * W, d = new Uint16Array(n).fill(60000);
  for (let i = 0; i < n; i++) if (ehOrigem(i)) d[i] = 0;
  const passada = (y0, y1, passoY, x0, x1, passoX) => {
    for (let y = y0; y !== y1; y += passoY)
      for (let x = x0; x !== x1; x += passoX) {
        const i = y * W + x, yAntes = y - passoY, linhaOk = yAntes >= 0 && yAntes < linhas;
        let v = d[i];
        if (v === 0) continue;
        const xAntes = x - passoX, xDepois = x + passoX;
        if (xAntes >= 0 && xAntes < W) v = Math.min(v, d[i - passoX] + 3);
        if (linhaOk) {
          v = Math.min(v, d[i - passoY * W] + 3);
          if (xAntes >= 0 && xAntes < W) v = Math.min(v, d[i - passoY * W - passoX] + 4);
          if (xDepois >= 0 && xDepois < W) v = Math.min(v, d[i - passoY * W + passoX] + 4);
        }
        d[i] = v;
      }
  };
  passada(0, linhas, 1, 0, W, 1);
  passada(linhas - 1, -1, -1, W - 1, -1, -1);
  return d;
}
