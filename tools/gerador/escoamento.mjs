// escoamento.mjs — calcula, na grade reduzida, para onde a chuva escorre e
// quanta água passa em cada célula (vazão). A vazão serve para achar os rios
// pequenos e para dar a largura de todos os rios, da nascente à foz.
import { KM_CELULA } from "./grade.mjs";
import { FATOR, MA, ML, MN, TERRA, VX, VY, paraCheia } from "./grade_reduzida.mjs";

const KM2 = (FATOR * KM_CELULA) ** 2;

/**
 * Vazão de cada célula da grade reduzida (km² x metros de chuva por ano).
 * As saídas da água são o mar, os lagos, os rios já marcados e a borda.
 */
export function calcularVazao(tipo, altR, chuvaEm, chuvaPerdidaMm) {
  const { ordem, total, desce } = escorrer(tipo, altR);
  const abaixo = (c) => { const k = desce[c]; return k === 255 ? -1 : c + VX[k] + VY[k] * ML; };

  // Soma a água que sobra da chuva, de cima para baixo.
  const vazao = new Float32Array(MN);
  for (let k = total - 1; k >= 0; k--) {
    const c = ordem[k], x = c % ML, y = (c - x) / ML;
    vazao[c] += KM2 * Math.max(0, chuvaEm(paraCheia(x), paraCheia(y), altR[c]) - chuvaPerdidaMm) / 1000;
    const p = abaixo(c);
    if (p >= 0) vazao[p] += vazao[c];
  }
  return { ordem, total, desce, abaixo, vazao };
}

// Para onde a água de cada célula desce. Enche os buracos do relevo a partir
// das saídas, por altitude (fila por baldes: um balde para cada metro).
function escorrer(tipo, altR) {
  const BASE = 600, NIVEIS = 9500;
  const primeiro = new Int32Array(NIVEIS).fill(-1), ultimo = new Int32Array(NIVEIS).fill(-1);
  const proximo = new Int32Array(MN), ordem = new Int32Array(MN);
  const desce = new Uint8Array(MN).fill(255), visto = new Uint8Array(MN);
  let total = 0;
  const por = (c, minimo) => {
    const n = Math.min(NIVEIS - 1, Math.max(0, altR[c] + BASE, minimo));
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
