// regioes.mjs — divide o mapa em regiões grandes (Gália, Pérsis...) e estados
// pequenos, como no Crusader Kings 3. Cada estado cresce do seu centro
// (listas em regioes_ocidente.mjs e regioes_oriente.mjs) pelo terreno, ao
// mesmo tempo que os vizinhos: quem chega primeiro fica com a terra. Rio
// grande, montanha e mar custam caro, então as divisas os seguem; um ruído
// deixa as divisas tortas. Trabalha no nível 4 do mapa (16 x 16 células por
// ponto) e grava assets/mapa/regioes.bin.gz (3 bytes por ponto: estado+1 em
// 16 bits e região+1; 0 = mar ou fora do mapa) e assets/mapa/regioes.json
// (nomes e onde escrever cada nome, em células).
import fs from "node:fs";
import path from "node:path";
import zlib from "node:zlib";
import { B, F, SAIDA, classeRio, etapa, lerSecaoCfg, xDeLon, yDeLat } from "./grade.mjs";
import { ruido } from "./ruido.mjs";
import { REGIOES_OCIDENTE } from "./regioes_ocidente.mjs";
import { REGIOES_ORIENTE } from "./regioes_oriente.mjs";

const NIVEL = 4, REDUCAO = 1 << NIVEL;
// Bioma -> chave de custo em [territorio] ("" = custo vem de [regioes] ou não importa).
const CHAVES = ["", "", "planicie", "delta", "litoral", "floresta", "colinas", "", "deserto", "", "",
  "tundra", "taiga", "estepe", "savana", "selva", ""];
const OITAVAS = [[48, 0.6], [16, 0.3], [6, 0.1]];
const BUSCA_TERRA = 25;   // pontos em volta do centro para achar terra
const VIZINHOS = [[1, 0, 1], [-1, 0, 1], [0, 1, 1], [0, -1, 1], [1, 1, Math.SQRT2], [-1, 1, Math.SQRT2], [1, -1, Math.SQRT2], [-1, -1, Math.SQRT2]];

export function gerarRegioes() {
  const info = JSON.parse(fs.readFileSync(path.join(SAIDA, "mapa_info.json"), "utf8"));
  const w = Math.ceil(info.largura / REDUCAO), h = Math.ceil(info.altura / REDUCAO);
  const { bioma, marcas } = lerNivel(info, w, h);
  const custo = custos(bioma, marcas, w, h);
  const regioes = [...REGIOES_OCIDENTE, ...REGIOES_ORIENTE], estados = [];
  regioes.forEach((r, k) => { for (const [nome, lon, lat] of r.estados) estados.push({ nome, regiao: k, lon, lat }); });
  const dono = crescer(estados, custo, w, h);
  const saida = Buffer.alloc(w * h * 3);
  for (let i = 0; i < w * h; i++) {
    if (dono[i] < 0 || !(marcas[i] & (F.TERRA | F.LAGO))) continue;
    saida[i * 3] = (dono[i] + 1) & 255; saida[i * 3 + 1] = (dono[i] + 1) >> 8; saida[i * 3 + 2] = estados[dono[i]].regiao + 1;
  }
  fs.writeFileSync(path.join(SAIDA, "regioes.bin.gz"), zlib.gzipSync(saida));
  const meio = meios(saida, regioes.length, w, h), celula = (p) => p * REDUCAO + REDUCAO / 2;
  fs.writeFileSync(path.join(SAIDA, "regioes.json"), JSON.stringify({
    reducao: REDUCAO, largura: w, altura: h,
    regioes: regioes.map((r, k) => ({ nome: r.nome, x: celula(meio[k] % w), y: celula(Math.floor(meio[k] / w)) })),
    estados: estados.map((e) => ({ nome: e.nome, regiao: e.regiao, x: celula(e.x), y: celula(e.y) })),
  }, null, 1));
  etapa(`  regiões: ${regioes.length} regiões, ${estados.length} estados`);
}

// Ponto de cada região mais perto do seu centro (média dos pontos), para o nome.
function meios(saida, quantas, w, h) {
  const sx = new Float64Array(quantas), sy = new Float64Array(quantas), n = new Float64Array(quantas);
  for (let i = 0; i < w * h; i++) {
    const r = saida[i * 3 + 2] - 1;
    if (r >= 0) { sx[r] += i % w; sy[r] += Math.floor(i / w); n[r]++; }
  }
  const melhor = new Int32Array(quantas), dist = new Float64Array(quantas).fill(Infinity);
  for (let i = 0; i < w * h; i++) {
    const r = saida[i * 3 + 2] - 1;
    if (r < 0) continue;
    const d = (i % w - sx[r] / n[r]) ** 2 + (Math.floor(i / w) - sy[r] / n[r]) ** 2;
    if (d < dist[r]) { dist[r] = d; melhor[r] = i; }
  }
  return melhor;
}

// Bioma e marcas do nível 4 inteiro (blocos inteiros fora do mapa não existem no disco).
function lerNivel(info, w, h) {
  const bioma = new Uint8Array(w * h).fill(B.VAZIO), marcas = new Uint8Array(w * h), lado = info.bloco;
  for (let by = 0; by * lado < h; by++)
    for (let bx = 0; bx * lado < w; bx++) {
      const arq = path.join(SAIDA, "blocos", `n${NIVEL}_${bx}_${by}.bin.gz`);
      if (!fs.existsSync(arq)) continue;
      const d = zlib.gunzipSync(fs.readFileSync(arq)), bw = Math.min(lado, w - bx * lado), bh = Math.min(lado, h - by * lado);
      for (let y = 0; y < bh; y++)
        for (let x = 0; x < bw; x++) {
          const o = (y * bw + x) * 4, i = (by * lado + y) * w + bx * lado + x;
          bioma[i] = d[o]; marcas[i] = d[o + 2];
        }
    }
  return { bioma, marcas };
}

// Custo de atravessar cada ponto (Infinity = fora do mapa).
function custos(bioma, marcas, w, h) {
  const t = lerSecaoCfg("territorio"), r = lerSecaoCfg("regioes"), custo = new Float32Array(w * h);
  const porBioma = CHAVES.map((k) => (k ? t["custo_" + k] : 1));
  porBioma[B.MONTANHA] = r.custo_montanha; porBioma[B.PICO] = r.custo_pico; porBioma[B.DESERTO_PROFUNDO] = r.custo_deserto_profundo;
  for (let y = 0; y < h; y++)
    for (let x = 0; x < w; x++) {
      const i = y * w + x, m = marcas[i];
      let c;
      if (bioma[i] === B.VAZIO) c = Infinity;
      else if (!(m & F.TERRA) || m & F.LAGO) c = r.custo_mar;
      else c = porBioma[bioma[i]] + (classeRio(m) === 3 ? r.custo_rio_grande : classeRio(m) === 2 ? r.custo_rio_medio : 0);
      custo[i] = c * (1 + r.irregularidade * ruido(x, y, OITAVAS));
    }
  return custo;
}

// Todos os estados crescem juntos (caminho mais barato): dono de cada ponto.
function crescer(estados, custo, w, h) {
  const dist = new Float32Array(w * h).fill(Infinity), dono = new Int16Array(w * h).fill(-1), fila = new Fila();
  estados.forEach((e, k) => {
    const p = centroEmTerra(e, custo, w, h);
    e.x = p % w; e.y = Math.floor(p / w);
    if (dist[p] === 0) etapa(`  aviso: ${e.nome} caiu no mesmo ponto de outro estado`);
    dist[p] = 0; dono[p] = k; fila.por(0, p);
  });
  while (fila.tamanho) {
    const [d, i] = fila.tirar();
    if (d > dist[i]) continue;
    const x = i % w, y = (i - x) / w;
    for (const [dx, dy, passo] of VIZINHOS) {
      const nx = x + dx, ny = y + dy;
      if (nx < 0 || ny < 0 || nx >= w || ny >= h) continue;
      const j = ny * w + nx, nd = d + passo * (custo[i] + custo[j]) / 2;
      if (nd < dist[j]) { dist[j] = nd; dono[j] = dono[i]; fila.por(nd, j); }
    }
  }
  return dono;
}

// O ponto de terra mais perto do centro escolhido para o estado.
function centroEmTerra(e, custo, w, h) {
  const cx = Math.round(xDeLon(e.lon) / REDUCAO), cy = Math.round(yDeLat(e.lat) / REDUCAO);
  const mar = lerSecaoCfg("regioes").custo_mar;
  for (let r = 0; r <= BUSCA_TERRA; r++)
    for (let dy = -r; dy <= r; dy++)
      for (let dx = -r; dx <= r; dx++) {
        if (Math.max(Math.abs(dx), Math.abs(dy)) !== r) continue;
        const x = cx + dx, y = cy + dy;
        if (x >= 0 && y >= 0 && x < w && y < h && custo[y * w + x] < mar * 0.5) return y * w + x;
      }
  throw new Error(`O estado ${e.nome} (${e.lon}, ${e.lat}) não tem terra por perto.`);
}

// Fila de prioridade (o menor custo sai primeiro).
class Fila {
  tamanho = 0;
  _d = new Float64Array(1 << 20);
  _i = new Int32Array(1 << 20);

  por(d, i) {
    if (this.tamanho === this._d.length) { this._d = crescerArray(this._d); this._i = crescerArray(this._i); }
    let k = this.tamanho++;
    while (k > 0) {
      const p = (k - 1) >> 1;
      if (this._d[p] <= d) break;
      this._d[k] = this._d[p]; this._i[k] = this._i[p]; k = p;
    }
    this._d[k] = d; this._i[k] = i;
  }

  tirar() {
    const d = this._d[0], i = this._i[0], ud = this._d[--this.tamanho], ui = this._i[this.tamanho];
    let k = 0;
    for (;;) {
      let f = 2 * k + 1;
      if (f >= this.tamanho) break;
      if (f + 1 < this.tamanho && this._d[f + 1] < this._d[f]) f++;
      if (this._d[f] >= ud) break;
      this._d[k] = this._d[f]; this._i[k] = this._i[f]; k = f;
    }
    this._d[k] = ud; this._i[k] = ui;
    return [d, i];
  }
}

function crescerArray(a) {
  const b = new a.constructor(a.length * 2);
  b.set(a);
  return b;
}
