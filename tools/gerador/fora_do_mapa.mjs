// fora_do_mapa.mjs — regiões que ficam de fora do jogo (como a borda do mapa
// no Crusader Kings 3): cobertas por nuvens, sem terra nem mar. O relevo, os
// rios e o clima continuam calculados por baixo (o rio que nasce lá ainda
// chega ao mapa); só o bioma vira VAZIO, e o jogo nem carrega os blocos que
// ficam inteiros aqui dentro. Cada região é um polígono em [longitude,
// latitude]; a borda de verdade ondula em volta dele (ruído), para não
// ficar reta. As quatro bordas do mapa também ficam de fora, numa faixa de
// [biomas] nuvem_borda_mapa_km (ondulada), para o mapa não acabar num corte
// reto. As contas são feitas numa grade REDUCAO vezes menor.
import { ALTURA, KM_CELULA, LARGURA, lerSecaoCfg } from "./grade.mjs";
import { poligono } from "./desenho.mjs";
import { ruido } from "./ruido.mjs";

const REGIOES = {
  // Norte da Rússia, Sibéria, Ásia Central e Tibete (até a crista do Himalaia).
  "Ásia": [[40.5, 64.1], [86.6, 64.1], [86.6, 29.5], [81.4, 32.75], [75.8, 35.25], [72.0, 37.75], [68.2, 39.25],
    [63.2, 39.75], [60.1, 41.75], [59.4, 45.25], [58.8, 49.25], [56.3, 52.25], [53.1, 54.75], [48.7, 56.75],
    [45.0, 59.25], [38.4, 63.25], [40.5, 64.1]],
  // Sul do Saara (até o Nilo), costa do Saara Ocidental e a beira do Atlântico.
  "Saara": [[-26.1, 38.75], [-23.5, 38.75], [-23.5, 25.0], [-19.0, 24.25], [-14.0, 22.5], [-11.0, 23.75],
    [12.0, 23.75], [14.0, 22.0], [32.0, 22.0], [32.0, 18.9], [-26.1, 18.9], [-26.1, 38.75]],
};
export const REDUCAO = 16;
export const LARG_CAMPO = Math.ceil(LARGURA / REDUCAO), ALT_CAMPO = Math.ceil(ALTURA / REDUCAO);
// Escalas do ruído da borda, em pontos da grade reduzida (16 = ~46 km).
const OITAVAS = [[64, 0.55], [32, 0.27], [16, 0.13], [8, 0.05]];
let campo = null;

/** Distância (pontos da grade reduzida) até a borda das regiões, já ondulada:
 * negativa dentro, positiva fora. Calculada uma vez. */
export function campoFora() {
  if (campo) return campo;
  const w = LARG_CAMPO, h = ALT_CAMPO, dentro = new Uint8Array(w * h);
  for (const pontos of Object.values(REGIOES))
    poligono([pontos], { largura: w, y0: 0, y1: h }, (x, y) => { dentro[y * w + x] = 1; }, REDUCAO);
  const ateDentro = distancia(w, h, (i) => dentro[i] === 1), ateFora = distancia(w, h, (i) => dentro[i] === 0);
  const cfg = lerSecaoCfg("biomas"), km = KM_CELULA * REDUCAO;
  const onda = cfg.nuvem_ondulacao_km / km, faixa = cfg.nuvem_borda_mapa_km / km;
  campo = new Float32Array(w * h);
  for (let y = 0; y < h; y++)
    for (let x = 0; x < w; x++) {
      const i = y * w + x, r = ruido(x, y, OITAVAS);
      // Na faixa da borda o ruído é metade da faixa: a beira do mapa fica sempre coberta.
      const borda = Math.min(x + 0.5, y + 0.5, w - x - 0.5, h - y - 0.5) - faixa + 0.5 * faixa * r;
      campo[i] = Math.min((dentro[i] ? -ateFora[i] : ateDentro[i]) + onda * r, borda);
    }
  return campo;
}

/** 1 nas células de fora do mapa dentro das linhas da área; null se não houver nenhuma. */
export function mascaraDaFaixa(area) {
  const c = campoFora();
  let mascara = null;
  for (let y = area.y0; y < area.y1; y++) {
    const fy = Math.min(ALT_CAMPO - 1, Math.max(0, (y + 0.5) / REDUCAO - 0.5)), y0 = Math.min(ALT_CAMPO - 2, Math.floor(fy)), ty = fy - y0;
    for (let x = 0; x < LARGURA; x++) {
      const fx = Math.min(LARG_CAMPO - 1, Math.max(0, (x + 0.5) / REDUCAO - 0.5)), x0 = Math.min(LARG_CAMPO - 2, Math.floor(fx)), tx = fx - x0;
      const k = y0 * LARG_CAMPO + x0;
      const v = (c[k] * (1 - tx) + c[k + 1] * tx) * (1 - ty) + (c[k + LARG_CAMPO] * (1 - tx) + c[k + LARG_CAMPO + 1] * tx) * ty;
      if (v < 0) {
        mascara ??= new Uint8Array((area.y1 - area.y0) * LARGURA);
        mascara[(y - area.y0) * LARGURA + x] = 1;
      }
    }
  }
  return mascara;
}

// Distância até as células em que ehOrigem(i), ida e volta pela grade.
function distancia(w, h, ehOrigem) {
  const d = new Float32Array(w * h);
  for (let i = 0; i < w * h; i++) d[i] = ehOrigem(i) ? 0 : 1e9;
  const passada = (inicio, fim, passo) => {
    for (let y = inicio; y !== fim; y += passo)
      for (let x = passo > 0 ? 0 : w - 1; x >= 0 && x < w; x += passo) {
        const i = y * w + x, ya = y - passo, xa = x - passo, xd = x + passo;
        let v = d[i];
        if (xa >= 0 && xa < w) v = Math.min(v, d[i - passo] + 1);
        if (ya >= 0 && ya < h) {
          v = Math.min(v, d[i - passo * w] + 1);
          if (xa >= 0 && xa < w) v = Math.min(v, d[i - passo * w - passo] + Math.SQRT2);
          if (xd >= 0 && xd < w) v = Math.min(v, d[i - passo * w + passo] + Math.SQRT2);
        }
        d[i] = v;
      }
  };
  passada(0, h, 1);
  passada(h - 1, -1, -1);
  return d;
}

