// clima.mjs — temperatura e chuva numa grade reduzida, misturando as
// cidades de ancoras_clima.mjs. Montanha recebe mais chuva.
import { ALTURA, D_LAT, D_LON, LARGURA, LAT_MAX, LON_MIN } from "./grade.mjs";
import { ANCORAS_CLIMA } from "./ancoras_clima.mjs";

export const REDUCAO = 18;
export const QUEDA_TEMP_POR_METRO = 0.0065;
export const CHUVA_OROGRAFICA = 0.5, CHUVA_OROGRAFICA_MAX = 2.0;
const POTENCIA = 2.5;

export function calcularClima() {
  const anc = ANCORAS_CLIMA.map(([, lat, lon, temp, chuva, alt]) => ({
    lat, lon, t0: temp + alt * QUEDA_TEMP_POR_METRO, logChuva: Math.log(Math.max(1, chuva)),
  }));
  const gw = Math.ceil(LARGURA / REDUCAO) + 1, gh = Math.ceil(ALTURA / REDUCAO) + 1;
  const t = new Float32Array(gw * gh), c = new Float32Array(gw * gh);
  for (let gy = 0; gy < gh; gy++) {
    const lat = LAT_MAX - (gy * REDUCAO + 0.5) * D_LAT, cosLat = Math.cos(lat * Math.PI / 180);
    for (let gx = 0; gx < gw; gx++) {
      const lon = LON_MIN + (gx * REDUCAO + 0.5) * D_LON;
      let sp = 0, st = 0, sc = 0;
      for (const a of anc) {
        const dl = (a.lon - lon) * cosLat, dp = a.lat - lat;
        const w = 1 / Math.pow(dl * dl + dp * dp + 0.01, POTENCIA / 2);
        sp += w; st += w * a.t0; sc += w * a.logChuva;
      }
      t[gy * gw + gx] = st / sp;
      c[gy * gw + gx] = Math.exp(sc / sp);
    }
  }
  /** Chuva (mm/ano) numa célula do mapa com altitude h. */
  const chuvaEm = (x, y, h) => {
    const fx = x / REDUCAO, fy = y / REDUCAO, x0 = Math.floor(fx), y0 = Math.floor(fy), tx = fx - x0, ty = fy - y0, k = y0 * gw + x0;
    const base = (c[k] * (1 - tx) + c[k + 1] * tx) * (1 - ty) + (c[k + gw] * (1 - tx) + c[k + gw + 1] * tx) * ty;
    return base * Math.min(CHUVA_OROGRAFICA_MAX, 1 + Math.max(0, h - 300) / 1000 * CHUVA_OROGRAFICA);
  };
  return { gw, gh, t, c, chuvaEm };
}
