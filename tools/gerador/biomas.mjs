// biomas.mjs — decide o bioma de cada célula com as regras de [biomas] do
// balanco.cfg. Montanha só bloqueia onde é bem mais alta que o vale ao lado:
// fundo de vale e planalto alto continuam habitáveis.
import { ALTURA, B, F, KM_CELULA, LARGURA, N, classeRio, etapa, lerSecaoCfg } from "./grade.mjs";

const NOMES = ["mar", "lago", "planície", "delta", "litoral", "floresta", "colinas", "montanha", "deserto", "deserto profundo", "picos"];

export function calcularBiomas(alt, marcas, chuvaEm) {
  const c = lerSecaoCfg("biomas"), margemRio = lerSecaoCfg("clima").margem_rio_km;
  const u = (km) => (km / KM_CELULA) * 3; // km -> terços de célula
  const distMar = distancia((i) => !(marcas[i] & (F.TERRA | F.LAGO)));
  const distRio = distancia((i) => classeRio(marcas[i]) >= 2);
  const valeEm = fundoDosVales(alt, marcas);
  const bioma = new Uint8Array(N), conta = new Array(NOMES.length).fill(0);
  for (let y = 0; y < ALTURA; y++)
    for (let x = 0; x < LARGURA; x++) {
      const i = y * LARGURA + x;
      if (marcas[i] & F.LAGO) { bioma[i] = B.LAGO; continue; }
      if (!(marcas[i] & F.TERRA)) { bioma[i] = B.MAR; if (pertoDeTerra(marcas, x, y)) marcas[i] |= F.COSTA; continue; }
      const a = Math.max(0, alt[i]), chuva = chuvaEm(x, y, a), dr = distRio[i], noLitoral = distMar[i] <= u(c.litoral_dist_costa_km);
      if (noLitoral) marcas[i] |= F.COSTA;
      if (dr <= u(margemRio)) marcas[i] |= F.MARGEM;
      let b;
      if (a >= c.montanha_altitude && a - valeEm(x, y) >= c.montanha_acima_do_vale) b = a >= c.pico_altitude ? B.PICO : B.MONTANHA;
      else if ((dr <= u(c.delta_dist_rio_km) && a <= c.delta_altitude_max) ||
               (dr <= u(c.delta_baixada_dist_rio_km) && a <= c.delta_baixada_altitude_max)) b = B.DELTA;
      else if (noLitoral && a <= c.litoral_altitude_max) b = B.LITORAL;
      else if (chuva <= c.deserto_profundo_chuva_max) b = B.DESERTO_PROFUNDO;
      else if (chuva <= c.deserto_chuva_max) b = B.DESERTO;
      else if (chuva >= c.floresta_chuva_min && a >= c.floresta_altitude_min) b = B.FLORESTA;
      else if (a >= c.colinas_altitude_min || chuva < c.colinas_chuva_max) b = B.COLINAS;
      else b = B.PLANICIE;
      bioma[i] = b;
      conta[b]++;
    }
  const terra = conta.reduce((s, n) => s + n, 0);
  etapa("  " + conta.map((n, k) => (k > 1 ? `${NOMES[k]} ${(100 * n / terra).toFixed(1)}%` : "")).filter(Boolean).join(" · "));
  return bioma;
}

// Espuma: mar a até 2 células da terra.
function pertoDeTerra(marcas, x, y) {
  for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1], [2, 0], [-2, 0], [0, 2], [0, -2], [1, 1], [-1, -1], [1, -1], [-1, 1]]) {
    const xx = x + dx, yy = y + dy;
    if (xx >= 0 && yy >= 0 && xx < LARGURA && yy < ALTURA && marcas[yy * LARGURA + xx] & F.TERRA) return true;
  }
  return false;
}

// Altitude do fundo do vale mais perto (menor altitude num raio de ~4 km,
// numa grade reduzida e suavizada).
function fundoDosVales(alt, marcas) {
  const R = 16, gw = Math.ceil(LARGURA / R), gh = Math.ceil(ALTURA / R);
  let g = new Float32Array(gw * gh).fill(1e9);
  for (let y = 0; y < ALTURA; y++)
    for (let x = 0; x < LARGURA; x++) {
      const i = y * LARGURA + x, k = Math.floor(y / R) * gw + Math.floor(x / R);
      const a = marcas[i] & F.TERRA ? alt[i] : Math.max(0, alt[i]);
      if (a < g[k]) g[k] = a;
    }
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
  g = vizinhos(g, (v) => Math.min(...v));
  g = vizinhos(g, (v) => v.reduce((a, b) => a + b, 0) / v.length);
  return (x, y) => {
    const fx = Math.max(0, x / R - 0.5), fy = Math.max(0, y / R - 0.5);
    const x0 = Math.min(gw - 2, Math.floor(fx)), y0 = Math.min(gh - 2, Math.floor(fy)), tx = Math.min(1, fx - x0), ty = Math.min(1, fy - y0), k = y0 * gw + x0;
    return (g[k] * (1 - tx) + g[k + 1] * tx) * (1 - ty) + (g[k + gw] * (1 - tx) + g[k + gw + 1] * tx) * ty;
  };
}

// Distância até um conjunto de células, em terços de célula (3 = 1 célula).
function distancia(ehOrigem) {
  const W = LARGURA, d = new Uint16Array(N).fill(60000);
  for (let i = 0; i < N; i++) if (ehOrigem(i)) d[i] = 0;
  const passada = (y0, y1, passoY, x0, x1, passoX) => {
    for (let y = y0; y !== y1; y += passoY)
      for (let x = x0; x !== x1; x += passoX) {
        const i = y * W + x, yAntes = y - passoY, linhaOk = yAntes >= 0 && yAntes < ALTURA;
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
  passada(0, ALTURA, 1, 0, W, 1);
  passada(ALTURA - 1, -1, -1, W - 1, -1, -1);
  return d;
}
