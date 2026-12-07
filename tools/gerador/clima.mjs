// clima.mjs — clima real do WorldClim 2.1 (médias de 1970 a 2000, grade de
// 10 minutos, em dados_brutos/worldclim/) numa grade reduzida do mapa.
// Guarda tudo "no nível do mar": a temperatura cai QUEDA_TEMP_POR_METRO por
// metro de altitude, e a montanha recebe mais chuva (CHUVA_OROGRAFICA).
// Assim cada célula ganha o clima da sua altitude de verdade.
import path from "node:path";
import { ALTURA, BRUTOS, D_LAT, D_LON, LARGURA, LAT_MAX, LON_MIN } from "./grade.mjs";
import { lerTiff } from "./tiff.mjs";

export const REDUCAO = 18;
export const QUEDA_TEMP_POR_METRO = 0.0065;
export const CHUVA_OROGRAFICA = 0.5, CHUVA_OROGRAFICA_MAX = 2.0;
const fatorChuva = (h) => Math.min(CHUVA_OROGRAFICA_MAX, 1 + Math.max(0, h - 300) / 1000 * CHUVA_OROGRAFICA);

// Camadas lidas: média anual, trimestre mais quente e mais frio (°C), chuva
// anual e do trimestre mais seco (mm) e a altitude média de cada ponto.
const CAMADAS = { media: "bio_1", quente: "bio_10", frio: "bio_11", chuva: "bio_12", seca: "bio_17", alt: "elev" };
const TEMPERATURAS = ["media", "quente", "frio"], CHUVAS = ["chuva", "seca"];

export function calcularClima() {
  const fonte = {};
  for (const [nome, arq] of Object.entries(CAMADAS)) fonte[nome] = preencher(lerTiff(path.join(BRUTOS, "worldclim", `wc2.1_10m_${arq}.tif`)));
  const gw = Math.ceil(LARGURA / REDUCAO) + 1, gh = Math.ceil(ALTURA / REDUCAO) + 1;
  const g = {};
  for (const nome of [...TEMPERATURAS, ...CHUVAS]) g[nome] = new Float32Array(gw * gh);
  for (let gy = 0; gy < gh; gy++) {
    const lat = LAT_MAX - (gy * REDUCAO + 0.5) * D_LAT;
    for (let gx = 0; gx < gw; gx++) {
      const lon = LON_MIN + (gx * REDUCAO + 0.5) * D_LON, k = gy * gw + gx;
      const h = Math.max(0, amostrar(fonte.alt, lon, lat));
      for (const nome of TEMPERATURAS) g[nome][k] = amostrar(fonte[nome], lon, lat) + h * QUEDA_TEMP_POR_METRO;
      for (const nome of CHUVAS) g[nome][k] = Math.max(0, amostrar(fonte[nome], lon, lat)) / fatorChuva(h);
    }
  }
  const { quente, frio, chuva, seca } = g;
  // Pesos da mistura dos 4 pontos da grade em volta de uma célula.
  let k = 0, pa = 0, pb = 0, pc = 0, pd = 0;
  const pesos = (x, y) => {
    const fx = x / REDUCAO, fy = y / REDUCAO, x0 = Math.floor(fx), y0 = Math.floor(fy), tx = fx - x0, ty = fy - y0;
    k = y0 * gw + x0; pa = (1 - tx) * (1 - ty); pb = tx * (1 - ty); pc = (1 - tx) * ty; pd = tx * ty;
  };
  const mistura = (v) => v[k] * pa + v[k + 1] * pb + v[k + gw] * pc + v[k + gw + 1] * pd;
  /** Chuva (mm/ano) numa célula do mapa com altitude h. */
  const chuvaEm = (x, y, h) => { pesos(x, y); return mistura(chuva) * fatorChuva(h); };
  /** Clima completo de uma célula com altitude h, escrito em "s". */
  const amostra = (x, y, h, s) => {
    pesos(x, y);
    const f = fatorChuva(h), queda = h * QUEDA_TEMP_POR_METRO;
    s.chuva = mistura(chuva) * f;
    s.seca = mistura(seca) * f;
    s.quente = mistura(quente) - queda;
    s.frio = mistura(frio) - queda;
    return s;
  };
  return { gw, gh, t: g.media, c: chuva, chuvaEm, amostra };
}

// O WorldClim só tem terra: o mar fica sem dado. Cada ponto sem dado recebe
// a média dos vizinhos já preenchidos, da costa para o mar aberto.
function preencher({ largura, altura, valores, semDado }) {
  const vazio = (v) => v <= -32768 || v === semDado || Number.isNaN(v);
  const feito = new Uint8Array(valores.length), fila = new Int32Array(valores.length);
  let fim = 0;
  for (let i = 0; i < valores.length; i++) feito[i] = vazio(valores[i]) ? 0 : 1;
  const vizinhos = (i, f) => {
    const x = i % largura, y = (i - x) / largura;
    for (let dy = -1; dy <= 1; dy++)
      for (let dx = -1; dx <= 1; dx++) {
        const yy = y + dy, xx = (x + dx + largura) % largura;
        if ((dx || dy) && yy >= 0 && yy < altura) f(yy * largura + xx);
      }
  };
  for (let i = 0; i < valores.length; i++)
    if (feito[i] === 1) vizinhos(i, (v) => { if (!feito[v]) { feito[v] = 2; fila[fim++] = v; } });
  for (let k = 0; k < fim; k++) {
    const i = fila[k];
    let soma = 0, n = 0;
    vizinhos(i, (v) => { if (feito[v] === 1) { soma += valores[v]; n++; } else if (!feito[v]) { feito[v] = 2; fila[fim++] = v; } });
    valores[i] = n ? soma / n : 0;
    feito[i] = 1;
  }
  return { largura, altura, valores };
}

// Valor do WorldClim numa longitude/latitude (mistura dos 4 pontos em volta).
function amostrar({ largura, altura, valores }, lon, lat) {
  const fx = (lon + 180) * largura / 360 - 0.5, fy = (90 - lat) * altura / 180 - 0.5;
  const x0 = Math.floor(fx), y0 = Math.max(0, Math.min(altura - 2, Math.floor(fy))), tx = fx - x0, ty = Math.max(0, Math.min(1, fy - y0));
  const xa = (x0 + largura) % largura, xb = (x0 + 1) % largura;
  const v = (x, y) => valores[y * largura + x];
  return (v(xa, y0) * (1 - tx) + v(xb, y0) * tx) * (1 - ty) + (v(xa, y0 + 1) * (1 - tx) + v(xb, y0 + 1) * tx) * ty;
}
