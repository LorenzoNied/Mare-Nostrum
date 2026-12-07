// ruido.mjs — ruído suave entre -1 e 1, sempre o mesmo para o mesmo ponto.
// Usado para ondular bordas (nuvens de fora do mapa, divisas das regiões).

/** Soma de oitavas [[escala, peso], ...] (escala em pontos da grade). */
export function ruido(x, y, oitavas) {
  let soma = 0;
  for (const [escala, peso] of oitavas) soma += peso * suave(x / escala, y / escala, escala);
  return soma;
}

function suave(fx, fy, semente) {
  const x0 = Math.floor(fx), y0 = Math.floor(fy), tx = fx - x0, ty = fy - y0;
  const sx = tx * tx * (3 - 2 * tx), sy = ty * ty * (3 - 2 * ty);
  const a = sorteio(x0, y0, semente), b = sorteio(x0 + 1, y0, semente), c = sorteio(x0, y0 + 1, semente), d = sorteio(x0 + 1, y0 + 1, semente);
  return (a * (1 - sx) + b * sx) * (1 - sy) + (c * (1 - sx) + d * sx) * sy;
}

function sorteio(x, y, semente) {
  let n = Math.imul(x, 374761393) + Math.imul(y, 668265263) + Math.imul(semente, 2147483647);
  n = Math.imul(n ^ (n >>> 13), 1274126177);
  return ((n ^ (n >>> 16)) >>> 0) / 2147483648 - 1;
}
