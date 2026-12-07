// grade.mjs — o tamanho do mapa, as pastas e as contas de posição que
// todas as partes do gerador usam.
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const AQUI = path.dirname(fileURLToPath(import.meta.url));
export const BRUTOS = path.join(AQUI, "..", "dados_brutos");
export const SAIDA = path.join(AQUI, "..", "..", "assets", "mapa");
const CFG = path.join(AQUI, "..", "..", "config", "balanco.cfg");

// ---------------- Recorte e tamanho ------------------------------------
// "jogo" (padrão): do Atlântico ao Himalaia, do sul do Saara ao meio da
// Escandinávia. "mundo": de Cabo Verde ao Japão (o relevo do jogo é
// recortado do dele, se existir). "mediterraneo": o mapa antigo, para
// testar o gerador depressa.
// Uso:  RECORTE=mediterraneo node tools/gerar_mapa.mjs
// A célula tem sempre o mesmo tamanho (~179 m): graus por célula fixos,
// quadrada na latitude PARALELO (grade retangular, como nos mapas de jogo).
const PARALELO = 37.5;
export const D_LON = 52 / 25600;
export const D_LAT = D_LON * Math.cos(PARALELO * Math.PI / 180);
// Latitude que cai numa linha exata da grade do "mundo".
const naGradeDoMundo = (lat) => 78 - Math.round((78 - lat) / D_LAT) * D_LAT;
export const RECORTES = {
  jogo: { lonMin: -26, lonMax: 86.5, latMin: naGradeDoMundo(19), latMax: naGradeDoMundo(64) },
  mundo: { lonMin: -26, lonMax: 146, latMin: -35.5, latMax: 78 },
  mediterraneo: { lonMin: -10, lonMax: 42, latMin: 27, latMax: 48 },
};
export const NOME_RECORTE = process.env.RECORTE || "jogo";
const R = RECORTES[NOME_RECORTE];
if (!R) throw new Error(`RECORTE desconhecido: ${NOME_RECORTE} (use ${Object.keys(RECORTES).join(" ou ")})`);
export const LON_MIN = R.lonMin, LON_MAX = R.lonMax, LAT_MIN = R.latMin, LAT_MAX = R.latMax;
export const LARGURA = Math.round((LON_MAX - LON_MIN) / D_LON);
export const ALTURA = Math.round((LAT_MAX - LAT_MIN) / D_LAT);
export const N = LARGURA * ALTURA;
export const KM_CELULA = D_LAT * 111.2;

export const lonDeX = (x) => LON_MIN + (x + 0.5) * D_LON;
export const latDeY = (y) => LAT_MAX - (y + 0.5) * D_LAT;
export const xDeLon = (lon) => (lon - LON_MIN) / D_LON - 0.5;
export const yDeLat = (lat) => (LAT_MAX - lat) / D_LAT - 0.5;

// ---------------- Marcas e biomas (iguais aos do jogo) -----------------
// scripts/mundo/dados_mapa.gd e scripts/mundo/biomas.gd usam os mesmos números.
// EIXO = linha do meio do rio: é ela que aparece, fininha, no zoom distante.
export const F = { TERRA: 1, RIO: 2, LAGO: 4, COSTA: 8, MARGEM: 64, EIXO: 128 };
export const classeRio = (f) => (f >> 4) & 3;
export const B = { MAR: 0, LAGO: 1, PLANICIE: 2, DELTA: 3, LITORAL: 4, FLORESTA: 5, COLINAS: 6, MONTANHA: 7,
  DESERTO: 8, DESERTO_PROFUNDO: 9, PICO: 10, TUNDRA: 11, TAIGA: 12, ESTEPE: 13, SAVANA: 14, SELVA: 15, VAZIO: 16 };

// ---------------- Arquivos ---------------------------------------------
export function lerJson(nome) {
  return JSON.parse(fs.readFileSync(path.join(BRUTOS, nome), "utf8"));
}

/** Lê os números de uma seção do balanco.cfg (reclama se faltar algum). */
export function lerSecaoCfg(secao) {
  const valores = {};
  let atual = "";
  for (const linha of fs.readFileSync(CFG, "utf8").split(/\r?\n/)) {
    const l = linha.trim();
    if (!l || l.startsWith(";")) continue;
    const m = l.match(/^\[(.+)\]$/);
    if (m) { atual = m[1]; continue; }
    if (atual !== secao) continue;
    const [k, v] = l.split("=").map((s) => s.trim());
    valores[k] = Number(v.replace(/"/g, ""));
  }
  return new Proxy(valores, { get(v, k) { if (!(k in v)) throw new Error(`balanco.cfg: falta ${String(k)} em [${secao}]`); return v[k]; } });
}

const inicio = Date.now();
/** Mostra uma etapa do gerador com o tempo desde o começo. */
export function etapa(texto) {
  console.log(`[${((Date.now() - inicio) / 1000).toFixed(0).padStart(3)} s] ${texto}`);
}
