// derivados.mjs — uma passada pelo arquivo de relevo tira dele o que o
// resto do gerador precisa do mapa inteiro, sem guardar as altitudes:
// - agua: células no nível do mar ou abaixo (candidatas a mar);
// - altR: altitude na grade reduzida (a menor de cada quadrado);
// - vale: a menor altitude de cada quadrado de R_VALE células (fundo dos vales).
import { ALTURA, LARGURA, etapa } from "./grade.mjs";
import { BYTES_LINHA, Bits } from "./bits.mjs";
import { FATOR, ML, MN } from "./grade_reduzida.mjs";
import { lerLinhas } from "./relevo.mjs";

export const R_VALE = 16;
const LINHAS_POR_LEITURA = 512;

export function lerDerivados() {
  const agua = new Bits(), altR = new Int16Array(MN).fill(32000);
  const gw = Math.ceil(LARGURA / R_VALE), gh = Math.ceil(ALTURA / R_VALE), vale = new Float32Array(gw * gh).fill(1e9);
  const colR = new Int32Array(LARGURA), colV = new Int32Array(LARGURA);
  for (let x = 0; x < LARGURA; x++) { colR[x] = Math.floor(x / FATOR); colV[x] = Math.floor(x / R_VALE); }
  for (let y0 = 0; y0 < ALTURA; y0 += LINHAS_POR_LEITURA) {
    const y1 = Math.min(ALTURA, y0 + LINHAS_POR_LEITURA), alt = lerLinhas(y0, y1);
    for (let y = y0; y < y1; y++) {
      const o = (y - y0) * LARGURA, linhaB = y * BYTES_LINHA;
      const linhaR = Math.floor(y / FATOR) * ML, linhaV = Math.floor(y / R_VALE) * gw;
      for (let x = 0; x < LARGURA; x++) {
        const a = alt[o + x];
        if (a <= 0) agua.b[linhaB + (x >> 3)] |= 1 << (x & 7);
        const r = linhaR + colR[x];
        if (a < altR[r]) altR[r] = a;
        const v = linhaV + colV[x], positiva = a > 0 ? a : 0;
        if (positiva < vale[v]) vale[v] = positiva;
      }
    }
    if (y0 % 8192 === 0) etapa(`  relevo lido até a linha ${y1} de ${ALTURA}`);
  }
  return { agua, altR, vale: { g: vale, gw, gh } };
}
