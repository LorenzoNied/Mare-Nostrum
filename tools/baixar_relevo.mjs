// =====================================================================
// baixar_relevo.mjs — baixa os pedaços de relevo ("Terrain Tiles",
// formato terrarium, zoom 10) que cobrem o mapa (o recorte de grade.mjs).
// Roda uma vez.
// Fonte: AWS Open Data, https://registry.opendata.aws/terrain-tiles/
// Pula os arquivos que já existem, então pode ser rodado de novo.
// Uso:  node tools/baixar_relevo.mjs
// =====================================================================
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { LAT_MAX, LAT_MIN, LON_MAX, LON_MIN, NOME_RECORTE } from "./gerador/grade.mjs";

const AQUI = path.dirname(fileURLToPath(import.meta.url));
export const ZOOM = 10;
export const PASTA_RELEVO = path.join(AQUI, "dados_brutos", "terrarium");
const BASE = "https://s3.amazonaws.com/elevation-tiles-prod/terrarium";
const SIMULTANEOS = 24;

export const lonParaX = (lon, z = ZOOM) => Math.floor((lon + 180) / 360 * 2 ** z);
export const latParaY = (lat, z = ZOOM) => {
  const r = lat * Math.PI / 180;
  return Math.floor((1 - Math.log(Math.tan(r) + 1 / Math.cos(r)) / Math.PI) / 2 * 2 ** z);
};

async function baixar(x, y) {
  const destino = path.join(PASTA_RELEVO, String(x), `${y}.png`);
  if (fs.existsSync(destino) && fs.statSync(destino).size > 0) return 0;
  fs.mkdirSync(path.dirname(destino), { recursive: true });
  for (let tentativa = 1; tentativa <= 5; tentativa++) {
    try {
      const r = await fetch(`${BASE}/${ZOOM}/${x}/${y}.png`);
      if (!r.ok) throw new Error("HTTP " + r.status);
      const dados = Buffer.from(await r.arrayBuffer());
      fs.writeFileSync(destino + ".tmp", dados);
      fs.renameSync(destino + ".tmp", destino);
      return dados.length;
    } catch (e) {
      if (tentativa === 5) throw new Error(`${x}/${y}: ${e.message}`);
      await new Promise((ok) => setTimeout(ok, 1000 * tentativa));
    }
  }
}

async function principal() {
  fs.mkdirSync(PASTA_RELEVO, { recursive: true });
  fs.writeFileSync(path.join(PASTA_RELEVO, "..", ".gdignore"), ""); // o Godot ignora esta pasta
  const lista = [];
  for (let x = lonParaX(LON_MIN); x <= lonParaX(LON_MAX); x++)
    for (let y = latParaY(LAT_MAX); y <= latParaY(LAT_MIN); y++) lista.push([x, y]);
  console.log(`Recorte ${NOME_RECORTE}: ${lista.length} pedaços de relevo para conferir/baixar...`);
  let feitos = 0, bytes = 0, k = 0;
  const falhas = [];
  const t0 = Date.now();
  async function trabalhador() {
    while (k < lista.length) {
      const [x, y] = lista[k++];
      try { bytes += await baixar(x, y); } catch (e) { falhas.push(e.message); }
      if (++feitos % 500 === 0)
        console.log(`  ${feitos}/${lista.length} · ${(bytes / 1e6).toFixed(0)} MB · ${((Date.now() - t0) / 1000).toFixed(0)} s`);
    }
  }
  await Promise.all(Array.from({ length: SIMULTANEOS }, trabalhador));
  console.log(`Pronto: ${(bytes / 1e6).toFixed(0)} MB baixados agora, ${falhas.length} falhas.`);
  if (falhas.length) console.log(falhas.slice(0, 20).join("\n"));
}

if (process.argv[1] && fileURLToPath(import.meta.url) === path.resolve(process.argv[1])) principal();
