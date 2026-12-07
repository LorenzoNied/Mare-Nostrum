// caminho.mjs — acha o caminho mais natural pelo relevo, do começo ao fim
// de um traçado, sem se afastar muito dele. Serve para encaixar os rios do
// Natural Earth no fundo dos vales e para abrir passagens nas montanhas.
import { MA, ML, MN, VX, VY, paraCheia, reduzidaDeLonLat } from "./grade_reduzida.mjs";

export function criarBuscador() {
  const faixa = new Uint16Array(MN);   // número do último traçado que passou aqui
  const custo = new Float32Array(MN), veio = new Uint8Array(MN);
  let numero = 0;

  // Libera as células a até "raio" do traçado e devolve o começo e o fim.
  function abrirFaixa(pontos, raio) {
    numero++;
    const p = pontos.map(reduzidaDeLonLat);
    const r2 = raio * raio, salto = Math.max(1, raio / 2);
    for (let k = 0; k + 1 < p.length; k++) {
      const [x0, y0] = p[k], [x1, y1] = p[k + 1];
      const passos = Math.max(1, Math.ceil(Math.hypot(x1 - x0, y1 - y0) / salto));
      for (let s = 0; s <= passos; s++) {
        const cx = Math.round(x0 + (x1 - x0) * s / passos), cy = Math.round(y0 + (y1 - y0) * s / passos);
        for (let dy = -raio; dy <= raio; dy++)
          for (let dx = -raio; dx <= raio; dx++) {
            const x = cx + dx, y = cy + dy;
            if (dx * dx + dy * dy > r2 || x < 0 || y < 0 || x >= ML || y >= MA) continue;
            const i = y * ML + x;
            if (faixa[i] !== numero) { faixa[i] = numero; custo[i] = Infinity; }
          }
      }
    }
    return [p[0], p[p.length - 1]];
  }

  /** Lista de [x, y] na grade reduzida, ou null. peso(i, n) = dificuldade de ir de i a n. */
  return function caminho(pontos, raio, peso) {
    const [ini, fim] = abrirFaixa(pontos, raio);
    const dentro = ([x, y]) => x >= 0 && y >= 0 && x < ML && y < MA;
    if (!dentro(ini) || !dentro(fim)) return null;
    const i0 = ini[1] * ML + ini[0], i1 = fim[1] * ML + fim[0];
    const fila = new Fila();
    custo[i0] = 0;
    fila.por(0, i0);
    while (fila.n) {
      const p = fila.hp[0], i = fila.tirar();
      if (p > custo[i]) continue;
      if (i === i1) break;
      const x = i % ML, y = (i - x) / ML;
      for (let k = 0; k < 8; k++) {
        const xx = x + VX[k], yy = y + VY[k];
        if (xx < 0 || yy < 0 || xx >= ML || yy >= MA) continue;
        const n = yy * ML + xx;
        if (faixa[n] !== numero) continue;
        const c = Math.fround(p + (k < 4 ? 1 : 1.4142) * peso(i, n));
        if (c < custo[n]) { custo[n] = c; veio[n] = k; fila.por(c, n); }
      }
    }
    if (custo[i1] === Infinity) return null;
    const lista = [];
    for (let i = i1; i !== i0;) {
      const x = i % ML, y = (i - x) / ML;
      lista.push([x, y]);
      i = (y - VY[veio[i]]) * ML + x - VX[veio[i]];
    }
    lista.push(ini);
    return lista.reverse();
  };
}

/** Suaviza um caminho (média dos vizinhos) e passa para a grade do mapa. */
export function suavizar(lista, janela = 3) {
  return lista.map((_, k) => {
    const r = Math.min(janela, k, lista.length - 1 - k);
    let sx = 0, sy = 0;
    for (let j = k - r; j <= k + r; j++) { sx += lista[j][0]; sy += lista[j][1]; }
    return [Math.round(paraCheia(sx / (2 * r + 1))), Math.round(paraCheia(sy / (2 * r + 1)))];
  });
}

// Fila de prioridade (o menor custo sai primeiro).
class Fila {
  hp = []; hi = []; n = 0;
  por(p, i) {
    let k = this.n++;
    while (k > 0) { const pai = (k - 1) >> 1; if (this.hp[pai] <= p) break; this.hp[k] = this.hp[pai]; this.hi[k] = this.hi[pai]; k = pai; }
    this.hp[k] = p; this.hi[k] = i;
  }
  tirar() {
    const topo = this.hi[0], p = this.hp[--this.n], i = this.hi[this.n];
    let k = 0;
    for (;;) {
      let e = 2 * k + 1;
      if (e >= this.n) break;
      if (e + 1 < this.n && this.hp[e + 1] < this.hp[e]) e++;
      if (this.hp[e] >= p) break;
      this.hp[k] = this.hp[e]; this.hi[k] = this.hi[e]; k = e;
    }
    this.hp[k] = p; this.hi[k] = i;
    return topo;
  }
}
