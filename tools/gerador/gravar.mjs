// gravar.mjs — grava o mapa para o jogo em vários níveis de zoom. O nível 0
// tem todas as células; cada nível seguinte tem metade da largura e altura,
// até o mapa inteiro caber em ~2 blocos. Cada célula ocupa 4 bytes: bioma,
// altitude, marcas e inclinação. As linhas chegam aos pedaços: cada nível
// junta 1024 linhas, grava uma fileira de blocos e passa a metade adiante.
// Tudo é gravado numa pasta nova e só troca de lugar com o mapa antigo no
// fim, para o jogo continuar abrindo enquanto o mapa é gerado de novo.
// Blocos inteiros fora do mapa (VAZIO) não são gravados: ficam listados em
// "blocos_vazios" no mapa_info.json.
import fs from "node:fs";
import path from "node:path";
import zlib from "node:zlib";
import { promisify } from "node:util";
import { ALTURA, B, F, KM_CELULA, LARGURA, LAT_MAX, LAT_MIN, LON_MAX, LON_MIN, NOME_RECORTE, SAIDA, classeRio, etapa } from "./grade.mjs";
import { CHUVA_OROGRAFICA, CHUVA_OROGRAFICA_MAX, QUEDA_TEMP_POR_METRO, REDUCAO } from "./clima.mjs";

export const BLOCO = 1024;
export const NIVEIS = (() => {
  let n = 1;
  for (let lado = Math.max(LARGURA, ALTURA); lado > 2 * BLOCO; lado = Math.ceil(lado / 2)) n++;
  return n;
})();
const PASTA = path.join(SAIDA, "blocos"), PASTA_NOVA = path.join(SAIDA, "blocos_novos");
const PASTA_VELHA = path.join(SAIDA, "blocos_velhos");
const comprimir = promisify(zlib.gzip);

/** Os 4 bytes de cada célula das linhas [y0, y1). alt e marcas cobrem a área (com sobra).
 * Fora do mapa (VAZIO) só fica o bioma. */
export function pixelsDaFaixa(alt, marcas, bioma, area, y0, y1) {
  const W = LARGURA, px = new Uint8Array((y1 - y0) * W * 4), metros = 2 * KM_CELULA * 1000;
  const h = (x, y) => Math.max(0, alt[(Math.min(area.y1 - 1, Math.max(area.y0, y)) - area.y0) * W + Math.min(W - 1, Math.max(0, x))]);
  for (let y = y0; y < y1; y++)
    for (let x = 0; x < W; x++) {
      const i = (y - area.y0) * W + x, j = (y - y0) * W + x, o = j * 4, terra = marcas[i] & F.TERRA;
      px[o] = bioma[j];
      if (bioma[j] === B.VAZIO) { px[o + 3] = 128; continue; }
      px[o + 1] = Math.min(255, Math.round(terra ? Math.max(0, alt[i]) / 20 : Math.max(0, -alt[i]) / 25));
      px[o + 2] = marcas[i];
      px[o + 3] = terra ? Math.round(128 + 127 * Math.max(-1, Math.min(1, (h(x - 1, y - 1) - h(x + 1, y + 1)) / metros))) : 128;
    }
  return px;
}

export class Gravador {
  bytes = 0;
  vazios = [];
  _fila = [];
  _niveis = [];

  constructor() {
    fs.rmSync(PASTA_NOVA, { recursive: true, force: true });
    fs.mkdirSync(PASTA_NOVA, { recursive: true });
    for (let n = 0, l = LARGURA; n < NIVEIS; n++, l = Math.ceil(l / 2))
      this._niveis.push({ l, buf: new Uint8Array(BLOCO * l * 4), linhas: 0, by: 0 });
  }

  /** Junta "linhas" linhas (px) ao nível n. */
  async juntar(n, px, linhas) {
    const v = this._niveis[n], passo = v.l * 4;
    for (let feito = 0; feito < linhas;) {
      const k = Math.min(linhas - feito, BLOCO - v.linhas);
      v.buf.set(px.subarray(feito * passo, (feito + k) * passo), v.linhas * passo);
      v.linhas += k; feito += k;
      if (v.linhas === BLOCO) await this._esvaziar(n);
    }
  }

  /** Grava o que sobrou em cada nível, troca o mapa antigo pelo novo e grava o clima e o
   * mapa_info.json (com o tamanho da máscara das nuvens). */
  async terminar(clima, nuvens) {
    for (let n = 0; n < NIVEIS; n++) await this._esvaziar(n);
    await Promise.all(this._fila);
    await trocarPastas();
    gravarClima(clima);
    fs.writeFileSync(path.join(SAIDA, "mapa_info.json"), JSON.stringify({
      recorte: NOME_RECORTE, largura: LARGURA, altura: ALTURA, bloco: BLOCO, niveis: NIVEIS,
      lon_min: LON_MIN, lon_max: LON_MAX, lat_min: LAT_MIN, lat_max: LAT_MAX, km_por_celula: Number(KM_CELULA.toFixed(5)),
      clima: { largura: clima.gw, altura: clima.gh, reducao: REDUCAO, queda_temp_por_metro: QUEDA_TEMP_POR_METRO,
        chuva_orografica: CHUVA_OROGRAFICA, chuva_orografica_max: CHUVA_OROGRAFICA_MAX },
      nuvens, blocos_vazios: this.vazios,
      celula: {
        R: "bioma (scripts/mundo/biomas.gd; 16 = fora do mapa, o resto da célula fica vazio)",
        G: "terra: metros = valor*20 | mar: profundidade = valor*25",
        B: "marcas: 1 terra, 2 rio, 4 lago, 8 costa, 16+32 classe do rio (1-3), 64 margem de rio, 128 eixo do rio",
        A: "inclinacao: (valor-128)/127",
      },
    }, null, 2));
    etapa(`Mapa gravado: ${NIVEIS} níveis, ${(this.bytes / 1e6).toFixed(0)} MB`);
  }

  // Grava a fileira de blocos do nível n e passa a versão reduzida adiante.
  async _esvaziar(n) {
    const v = this._niveis[n];
    if (!v.linhas) return;
    for (let bx = 0; bx * BLOCO < v.l; bx++) {
      const w = Math.min(BLOCO, v.l - bx * BLOCO), b = Buffer.alloc(w * v.linhas * 4);
      for (let y = 0; y < v.linhas; y++) {
        const o = (y * v.l + bx * BLOCO) * 4;
        b.set(v.buf.subarray(o, o + w * 4), y * w * 4);
      }
      if (todoVazio(b)) { this.vazios.push(`${n}_${bx}_${v.by}`); continue; }
      const nome = path.join(PASTA_NOVA, `n${n}_${bx}_${v.by}.bin.gz`);
      this._fila.push(comprimir(b, { level: 6 }).then((gz) => { this.bytes += gz.length; fs.writeFileSync(nome, gz); }));
      if (this._fila.length >= 16) { await Promise.all(this._fila); this._fila = []; }
    }
    if (n === 0) etapa(`  blocos gravados até a linha ${v.by * BLOCO + v.linhas} de ${ALTURA}`);
    const linhas = v.linhas;
    v.by++;
    v.linhas = 0;
    if (n + 1 < NIVEIS) await this.juntar(n + 1, reduzir(v.buf, v.l, linhas), Math.ceil(linhas / 2));
  }
}

function todoVazio(b) {
  for (let o = 0; o < b.length; o += 4) if (b[o] !== B.VAZIO) return false;
  return true;
}

// Põe os blocos novos no lugar dos antigos. Se o jogo estiver com algum
// arquivo aberto, o Windows não deixa mover: tenta de novo a cada 10 s.
async function trocarPastas() {
  fs.rmSync(PASTA_VELHA, { recursive: true, force: true });
  for (let tentativa = 1; ; tentativa++) {
    try {
      if (fs.existsSync(PASTA)) fs.renameSync(PASTA, PASTA_VELHA);
      fs.renameSync(PASTA_NOVA, PASTA);
      break;
    } catch (erro) {
      if (tentativa === 1) etapa(`  não deu para trocar os blocos (${erro.code}); feche o jogo — tentando de novo a cada 10 s`);
      await new Promise((ok) => setTimeout(ok, 10000));
    }
  }
  fs.rmSync(PASTA_VELHA, { recursive: true, force: true });
}

// Junta cada 2x2 em uma célula. O eixo do rio nunca some; a largura só
// aparece onde o rio ocupa pelo menos metade, então o rio afina de longe.
// O bioma é o mais votado entre as células do tipo (terra ou água) que venceu.
function reduzir(px, l, a) {
  const w = Math.ceil(l / 2), h = Math.ceil(a / 2), s = new Uint8Array(w * h * 4), q = new Int32Array(4), u = new Int32Array(4);
  for (let y = 0; y < h; y++)
    for (let x = 0; x < w; x++) {
      let nq = 0, nTerra = 0;
      for (let k = 0; k < 4; k++) {
        const xx = 2 * x + (k & 1), yy = 2 * y + (k >> 1);
        if (xx < l && yy < a) { const o = (yy * l + xx) * 4; q[nq++] = o; if (px[o + 2] & F.TERRA) nTerra++; }
      }
      const ehTerra = nTerra * 2 >= nq;
      let nu = 0;
      for (let k = 0; k < nq; k++) if (((px[q[k] + 2] & F.TERRA) !== 0) === ehTerra) u[nu++] = q[k];
      let alt = 0, inc = 0, rios = 0, eixo = 0, classe = 0, melhor = u[0], votos = 0;
      for (let k = 0; k < nu; k++) {
        const o = u[k], m = px[o + 2];
        alt += px[o + 1]; inc += px[o + 3];
        if (m & F.RIO) { rios++; classe = Math.max(classe, classeRio(m)); }
        if (m & F.EIXO) eixo = F.EIXO;
        let voto = 0;
        for (let j = 0; j < nu; j++) if (px[u[j]] === px[o]) voto++;
        if (voto > votos) { votos = voto; melhor = o; }
      }
      const o = (y * w + x) * 4;
      let m = px[melhor + 2] & (F.TERRA | F.LAGO | F.COSTA | F.MARGEM);
      if (eixo || rios * 2 >= nq && rios) m |= F.RIO | eixo | (classe << 4);
      s[o] = px[melhor]; s[o + 1] = Math.round(alt / nu); s[o + 2] = m; s[o + 3] = Math.round(inc / nu);
    }
  return s;
}

function gravarClima({ gw, gh, t, c }) {
  const n = gw * gh, b = Buffer.alloc(n * 2);
  for (let k = 0; k < n; k++) {
    b[k] = Math.max(0, Math.min(255, Math.round((t[k] + 20) * 5)));
    b[n + k] = Math.max(0, Math.min(255, Math.round(c[k] / 20)));
  }
  fs.writeFileSync(path.join(SAIDA, "clima.bin.gz"), zlib.gzipSync(b));
}
