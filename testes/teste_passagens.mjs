// teste_passagens.mjs — confere se dá para atravessar as montanhas por terra
// habitável, sem dar a volta nelas. Uso:  node testes/teste_passagens.mjs
import fs from "node:fs";
import path from "node:path";
import zlib from "node:zlib";
import { B, F, LARGURA, ALTURA, SAIDA, xDeLon, yDeLat } from "../tools/gerador/grade.mjs";

// [nome, caixa (lon mín, lat mín, lon máx, lat máx), de, até]
const CASOS = [
  ["Alpes", [6.65, 44.9, 13.0, 47.6], [9.2, 45.2], [8.5, 47.3]],
  ["Pireneus", [-1.0, 42.0, 2.3, 43.4], [-0.5, 42.1], [-0.4, 43.35]],
  ["Montes Tauro (Cilícia)", [33.8, 36.8, 35.5, 38.0], [34.5, 37.8], [35.0, 36.95]],
];
const BLOCO = 1024, BLOQUEIA = new Set([B.MAR, B.LAGO, B.MONTANHA, B.PICO, B.DESERTO_PROFUNDO]);
const blocos = new Map();

function habitavel(x, y) {
  const bx = Math.floor(x / BLOCO), by = Math.floor(y / BLOCO), k = `n0_${bx}_${by}`;
  if (!blocos.has(k)) blocos.set(k, zlib.gunzipSync(fs.readFileSync(path.join(SAIDA, "blocos", k + ".bin.gz"))));
  const l = Math.min(BLOCO, LARGURA - bx * BLOCO), o = ((y - by * BLOCO) * l + x - bx * BLOCO) * 4, b = blocos.get(k);
  return (b[o + 2] & F.TERRA) && !BLOQUEIA.has(b[o]);
}

let falhas = 0;
for (const [nome, [lon0, lat0, lon1, lat1], de, ate] of CASOS) {
  const x0 = Math.round(xDeLon(lon0)), x1 = Math.round(xDeLon(lon1)), y0 = Math.max(0, Math.round(yDeLat(lat1))), y1 = Math.min(ALTURA - 1, Math.round(yDeLat(lat0)));
  const l = x1 - x0 + 1, visto = new Uint8Array(l * (y1 - y0 + 1));
  const ponto = ([lon, lat]) => (Math.round(yDeLat(lat)) - y0) * l + Math.round(xDeLon(lon)) - x0;
  const fim = ponto(ate), fila = [ponto(de)];
  visto[fila[0]] = 1;
  for (let k = 0; k < fila.length && !visto[fim]; k++) {
    const x = fila[k] % l, y = (fila[k] - x) / l;
    for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
      const xx = x + dx, yy = y + dy, i = yy * l + xx;
      if (xx < 0 || yy < 0 || xx >= l || yy > y1 - y0 || visto[i] || !habitavel(x0 + xx, y0 + yy)) continue;
      visto[i] = 1;
      fila.push(i);
    }
  }
  console.log(`${visto[fim] ? "ok    " : "FALHOU"} ${nome}`);
  if (!visto[fim]) falhas++;
}
process.exit(falhas);
