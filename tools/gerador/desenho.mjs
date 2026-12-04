// desenho.mjs — "pinta" linhas e polígonos na grade do mapa. Cada função
// chama marca(indice) para cada célula tocada.
import { ALTURA, LARGURA, xDeLon, yDeLat } from "./grade.mjs";

/** Carimbo redondo de "largura" células. */
export function carimbo(cx, cy, largura, marca) {
  const a = -Math.floor((largura - 1) / 2), b = Math.floor(largura / 2);
  const meio = (a + b) / 2, r2 = (largura / 2) ** 2 + 0.3;
  for (let dy = a; dy <= b; dy++)
    for (let dx = a; dx <= b; dx++) {
      if (largura > 2 && (dx - meio) ** 2 + (dy - meio) ** 2 > r2) continue;
      const x = cx + dx, y = cy + dy;
      if (x >= 0 && x < LARGURA && y >= 0 && y < ALTURA) marca(y * LARGURA + x);
    }
}

/** Linha que só anda para os lados (sem pular na diagonal). */
export function linha(x0, y0, x1, y1, largura, marca) {
  const dx = Math.abs(x1 - x0), dy = Math.abs(y1 - y0), sx = x0 < x1 ? 1 : -1, sy = y0 < y1 ? 1 : -1;
  let ix = 0, iy = 0;
  carimbo(x0, y0, largura, marca);
  while (ix < dx || iy < dy) {
    if ((1 + 2 * ix) * dy < (1 + 2 * iy) * dx) { x0 += sx; ix++; } else { y0 += sy; iy++; }
    carimbo(x0, y0, largura, marca);
  }
}

/** Preenche um polígono dado em longitude/latitude (com furos). */
export function poligono(aneis, marca) {
  let yMin = Infinity, yMax = -Infinity;
  const pts = aneis.map((a) => a.map(([lon, lat]) => [xDeLon(lon), yDeLat(lat)]));
  for (const a of pts) for (const [, y] of a) { yMin = Math.min(yMin, y); yMax = Math.max(yMax, y); }
  for (let y = Math.max(0, Math.ceil(yMin)); y <= Math.min(ALTURA - 1, Math.floor(yMax)); y++) {
    const cruz = [];
    for (const a of pts)
      for (let k = 0; k < a.length - 1; k++) {
        const [x1, y1] = a[k], [x2, y2] = a[k + 1];
        if ((y1 <= y && y2 > y) || (y2 <= y && y1 > y)) cruz.push(x1 + (y - y1) / (y2 - y1) * (x2 - x1));
      }
    cruz.sort((p, q) => p - q);
    for (let k = 0; k + 1 < cruz.length; k += 2)
      for (let x = Math.max(0, Math.ceil(cruz[k])); x <= Math.min(LARGURA - 1, Math.floor(cruz[k + 1])); x++) marca(y * LARGURA + x);
  }
}

/** Partes de um objeto GeoJSON (linhas ou polígonos), sempre em lista. */
export function partes(feature) {
  const g = feature.geometry;
  if (!g) return [];
  return g.type.startsWith("Multi") ? g.coordinates : [g.coordinates];
}
