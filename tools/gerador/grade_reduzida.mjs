// grade_reduzida.mjs — uma cópia do mapa com cada FATOR x FATOR células
// juntas em uma. Cálculos pesados (rios e passagens) rodam nela para caber
// na memória: FATOR 2 no Mediterrâneo, 4 no mapa do mundo (~720 m).
// Guarda a MENOR altitude de cada quadrado, para não fechar gargantas.
import { ALTURA, LARGURA, N, xDeLon, yDeLat } from "./grade.mjs";
import { BYTES_LINHA } from "./bits.mjs";
import { poligono } from "./desenho.mjs";

export const FATOR = Number(process.env.FATOR_RIOS) || (N > 2e9 ? 4 : 2);
export const ML = Math.ceil(LARGURA / FATOR), MA = Math.ceil(ALTURA / FATOR), MN = ML * MA;
export const VX = [1, -1, 0, 0, 1, 1, -1, -1], VY = [0, 0, 1, -1, 1, -1, 1, -1];
export const AGUA = 0, TERRA = 1, RIO = 2, LAGO = 3;
export const AREA_REDUZIDA = { largura: ML, y0: 0, y1: MA };

export const reduzidaDeLonLat = ([lon, lat]) => [Math.round(xDeLon(lon) / FATOR), Math.round(yDeLat(lat) / FATOR)];

/** Posição na grade cheia do centro de uma célula reduzida (aceita frações). */
export const paraCheia = (v) => v * FATOR + (FATOR - 1) / 2;

/** Tipo de cada célula reduzida: mar, terra ou lago (os rios entram depois). */
export function reduzirTipo(mar, lagos) {
  const terra = new Uint8Array(MN);
  for (let y = 0; y < ALTURA; y++) {
    const linha = y * BYTES_LINHA, r = Math.floor(y / FATOR) * ML;
    for (let x = 0; x < LARGURA; x++)
      if (!((mar.b[linha + (x >> 3)] >> (x & 7)) & 1)) terra[r + Math.floor(x / FATOR)]++;
  }
  const tipo = new Uint8Array(MN), metade = FATOR * FATOR / 2;
  for (let i = 0; i < MN; i++) tipo[i] = terra[i] >= metade ? TERRA : AGUA;
  for (const { aneis } of lagos)
    poligono(aneis, AREA_REDUZIDA, (x, y) => { const i = y * ML + x; if (tipo[i] === TERRA) tipo[i] = LAGO; }, FATOR);
  return tipo;
}
