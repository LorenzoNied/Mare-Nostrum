// gravar.mjs — grava o mapa para o jogo em vários níveis de zoom. O nível 0
// tem todas as células; cada nível seguinte tem metade da largura e altura.
// Cada célula ocupa 4 bytes: bioma, altitude, marcas e inclinação.
import fs from "node:fs";
import path from "node:path";
import zlib from "node:zlib";
import { promisify } from "node:util";
import { ALTURA, F, KM_CELULA, LARGURA, LAT_MAX, LAT_MIN, LON_MAX, LON_MIN, N, SAIDA, classeRio, etapa } from "./grade.mjs";
import { CHUVA_OROGRAFICA, CHUVA_OROGRAFICA_MAX, QUEDA_TEMP_POR_METRO, REDUCAO } from "./clima.mjs";

const BLOCO = 1024, NIVEIS = 5;
const comprimir = promisify(zlib.gzip);

export async function gravarMapa(alt, marcas, bioma, clima) {
  const pasta = path.join(SAIDA, "blocos");
  fs.mkdirSync(pasta, { recursive: true });
  let px = nivelCompleto(alt, marcas, bioma), l = LARGURA, a = ALTURA, bytes = 0;
  for (let n = 0; n < NIVEIS; n++) {
    if (n > 0) { px = reduzir(px, l, a); l = Math.ceil(l / 2); a = Math.ceil(a / 2); }
    bytes += await gravarNivel(pasta, n, px, l, a);
    etapa(`  nível ${n}: ${l} x ${a}`);
  }
  gravarClima(clima);
  fs.writeFileSync(path.join(SAIDA, "mapa_info.json"), JSON.stringify({
    largura: LARGURA, altura: ALTURA, bloco: BLOCO, niveis: NIVEIS,
    lon_min: LON_MIN, lon_max: LON_MAX, lat_min: LAT_MIN, lat_max: LAT_MAX, km_por_celula: Number(KM_CELULA.toFixed(5)),
    clima: { largura: clima.gw, altura: clima.gh, reducao: REDUCAO, queda_temp_por_metro: QUEDA_TEMP_POR_METRO,
      chuva_orografica: CHUVA_OROGRAFICA, chuva_orografica_max: CHUVA_OROGRAFICA_MAX },
    celula: {
      R: "bioma (scripts/mundo/biomas.gd)",
      G: "terra: metros = valor*20 | mar: profundidade = valor*25",
      B: "marcas: 1 terra, 2 rio, 4 lago, 8 costa, 16+32 classe do rio (1-3), 64 margem de rio, 128 eixo do rio",
      A: "inclinacao: (valor-128)/127",
    },
  }, null, 2));
  etapa(`Mapa gravado: ${(bytes / 1e6).toFixed(0)} MB`);
}

function nivelCompleto(alt, marcas, bioma) {
  const px = new Uint8Array(N * 4), metros = 2 * KM_CELULA * 1000;
  const h = (x, y) => Math.max(0, alt[Math.min(ALTURA - 1, Math.max(0, y)) * LARGURA + Math.min(LARGURA - 1, Math.max(0, x))]);
  for (let y = 0; y < ALTURA; y++)
    for (let x = 0; x < LARGURA; x++) {
      const i = y * LARGURA + x, o = i * 4, terra = marcas[i] & F.TERRA;
      px[o] = bioma[i];
      px[o + 1] = Math.min(255, Math.round(terra ? Math.max(0, alt[i]) / 20 : Math.max(0, -alt[i]) / 25));
      px[o + 2] = marcas[i];
      px[o + 3] = terra ? Math.round(128 + 127 * Math.max(-1, Math.min(1, (h(x - 1, y - 1) - h(x + 1, y + 1)) / metros))) : 128;
    }
  return px;
}

// Junta cada 2x2 em uma célula. O eixo do rio nunca some; a largura só
// aparece onde o rio ocupa pelo menos metade, então o rio afina de longe.
function reduzir(px, l, a) {
  const w = Math.ceil(l / 2), h = Math.ceil(a / 2), s = new Uint8Array(w * h * 4);
  for (let y = 0; y < h; y++)
    for (let x = 0; x < w; x++) {
      const q = [];
      for (let k = 0; k < 4; k++) {
        const xx = 2 * x + (k & 1), yy = 2 * y + (k >> 1);
        if (xx < l && yy < a) q.push((yy * l + xx) * 4);
      }
      const terra = q.filter((o) => px[o + 2] & F.TERRA), ehTerra = terra.length * 2 >= q.length;
      const usados = ehTerra ? terra : q.filter((o) => !(px[o + 2] & F.TERRA));
      let alt = 0, inc = 0, rios = 0, eixo = 0, classe = 0, melhor = usados[0], votos = 0;
      for (const o of usados) {
        alt += px[o + 1]; inc += px[o + 3];
        const m = px[o + 2];
        if (m & F.RIO) { rios++; classe = Math.max(classe, classeRio(m)); }
        if (m & F.EIXO) eixo = F.EIXO;
        let v = 0;
        for (const p of usados) if (px[p] === px[o]) v++;
        if (v > votos) { votos = v; melhor = o; }
      }
      const o = (y * w + x) * 4;
      let m = px[melhor + 2] & (F.TERRA | F.LAGO | F.COSTA | F.MARGEM);
      if (eixo || rios * 2 >= q.length && rios) m |= F.RIO | eixo | (classe << 4);
      s[o] = px[melhor]; s[o + 1] = Math.round(alt / usados.length); s[o + 2] = m; s[o + 3] = Math.round(inc / usados.length);
    }
  return s;
}

async function gravarNivel(pasta, n, px, l, a) {
  let bytes = 0, fila = [];
  for (let by = 0; by * BLOCO < a; by++)
    for (let bx = 0; bx * BLOCO < l; bx++) {
      const w = Math.min(BLOCO, l - bx * BLOCO), h = Math.min(BLOCO, a - by * BLOCO), b = Buffer.alloc(w * h * 4);
      for (let y = 0; y < h; y++) {
        const o = ((by * BLOCO + y) * l + bx * BLOCO) * 4;
        b.set(px.subarray(o, o + w * 4), y * w * 4);
      }
      fila.push(comprimir(b, { level: 6 }).then((gz) => {
        bytes += gz.length;
        fs.writeFileSync(path.join(pasta, `n${n}_${bx}_${by}.bin.gz`), gz);
      }));
      if (fila.length >= 8) { await Promise.all(fila); fila = []; }
    }
  await Promise.all(fila);
  return bytes;
}

function gravarClima({ gw, gh, t, c }) {
  const n = gw * gh, b = Buffer.alloc(n * 2);
  for (let k = 0; k < n; k++) {
    b[k] = Math.max(0, Math.min(255, Math.round((t[k] + 20) * 5)));
    b[n + k] = Math.max(0, Math.min(255, Math.round(c[k] / 20)));
  }
  fs.writeFileSync(path.join(SAIDA, "clima.bin.gz"), zlib.gzipSync(b));
}
