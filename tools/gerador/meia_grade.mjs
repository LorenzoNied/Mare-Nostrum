// meia_grade.mjs — uma cópia do mapa com metade da largura e da altura.
// Cálculos pesados (rios e passagens) rodam nela para caber na memória.
// Guarda a MENOR altitude de cada 2x2, para não fechar gargantas estreitas.
import { ALTURA, F, LARGURA, xDeLon, yDeLat } from "./grade.mjs";

export const ML = LARGURA / 2, MA = Math.ceil(ALTURA / 2), MN = ML * MA;
export const VX = [1, -1, 0, 0, 1, 1, -1, -1], VY = [0, 0, 1, -1, 1, -1, 1, -1];
export const AGUA = 0, TERRA = 1, RIO = 2;

export const meiaDeLonLat = ([lon, lat]) => [Math.round(xDeLon(lon) / 2), Math.round(yDeLat(lat) / 2)];

export function reduzirAltitude(alt) {
  const m = new Int16Array(MN).fill(32000);
  for (let y = 0; y < ALTURA; y++)
    for (let x = 0; x < LARGURA; x++) {
      const i = (y >> 1) * ML + (x >> 1), a = alt[y * LARGURA + x];
      if (a < m[i]) m[i] = a;
    }
  return m;
}

/** Tipo de cada célula: água parada, terra ou rio. */
export function reduzirTipo(marcas) {
  const t = new Uint8Array(MN), terra = new Uint8Array(MN);
  for (let y = 0; y < ALTURA; y++)
    for (let x = 0; x < LARGURA; x++) {
      const i = (y >> 1) * ML + (x >> 1), f = marcas[y * LARGURA + x];
      if (f & F.RIO) t[i] = RIO;
      if (f & F.TERRA) terra[i]++;
    }
  for (let i = 0; i < MN; i++) if (t[i] !== RIO) t[i] = terra[i] >= 2 ? TERRA : AGUA;
  return t;
}
