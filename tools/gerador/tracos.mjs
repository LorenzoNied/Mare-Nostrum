// tracos.mjs — lista de traços (linhas com largura) para pintar depois,
// faixa por faixa. Rios e passagens são calculados para o mapa inteiro, mas
// o mapa detalhado só existe em pedaços: cada faixa pinta os traços que a
// tocam.
import { linha } from "./desenho.mjs";

const CAMPOS = 7;          // x0, y0, x1, y1, largura, bits, classe
const LINHAS_POR_BALDE = 256;

export class Tracos {
  n = 0;
  d = new Int32Array(CAMPOS * 4096);
  _baldes = null;          // índice: que traços tocam cada grupo de linhas
  _inicio = null;
  _visto = null;
  _consulta = 0;

  juntar(x0, y0, x1, y1, largura, bits, classe) {
    if ((this.n + 1) * CAMPOS > this.d.length) {
      const maior = new Int32Array(this.d.length * 2);
      maior.set(this.d);
      this.d = maior;
    }
    this.d.set([x0, y0, x1, y1, largura, bits, classe], this.n * CAMPOS);
    this.n++;
    this._baldes = null;
  }

  /** Pinta os traços que tocam a área. marca(x, y, bits, classe). */
  pintar(area, marca) {
    if (!this._baldes) this._indexar();
    this._consulta++;
    const d = this.d, ultimo = Math.min(this._inicio.length - 2, Math.floor((area.y1 - 1) / LINHAS_POR_BALDE));
    for (let k = Math.max(0, Math.floor(area.y0 / LINHAS_POR_BALDE)); k <= ultimo; k++)
      for (let j = this._inicio[k]; j < this._inicio[k + 1]; j++) {
        const t = this._baldes[j];
        if (this._visto[t] === this._consulta) continue;
        this._visto[t] = this._consulta;
        const o = t * CAMPOS, bits = d[o + 5], classe = d[o + 6];
        linha(d[o], d[o + 1], d[o + 2], d[o + 3], d[o + 4], area, (x, y) => marca(x, y, bits, classe));
      }
  }

  // Balde k = traços que tocam as linhas [k*256, (k+1)*256).
  _indexar() {
    const d = this.d, faixa = (t) => {
      const o = t * CAMPOS, w = d[o + 4];
      return [Math.max(0, Math.floor((Math.min(d[o + 1], d[o + 3]) - w) / LINHAS_POR_BALDE)),
        Math.max(0, Math.floor((Math.max(d[o + 1], d[o + 3]) + w) / LINHAS_POR_BALDE))];
    };
    let maior = 0;
    for (let t = 0; t < this.n; t++) maior = Math.max(maior, faixa(t)[1]);
    const conta = new Int32Array(maior + 2);
    for (let t = 0; t < this.n; t++) { const [a, b] = faixa(t); for (let k = a; k <= b; k++) conta[k + 1]++; }
    for (let k = 1; k < conta.length; k++) conta[k] += conta[k - 1];
    const cheio = conta.slice(), baldes = new Int32Array(conta[conta.length - 1]);
    for (let t = 0; t < this.n; t++) { const [a, b] = faixa(t); for (let k = a; k <= b; k++) baldes[cheio[k]++] = t; }
    this._inicio = conta;
    this._baldes = baldes;
    this._visto = new Int32Array(this.n);
  }
}
