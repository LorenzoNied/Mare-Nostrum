// bits.mjs — um "sim ou não" por célula do mapa inteiro, guardado em bits
// (1/8 da memória de um byte por célula). As contas por linha e coluna
// mantêm os índices abaixo de 2 bilhões, mesmo no mapa do mundo.
import { ALTURA, LARGURA } from "./grade.mjs";

export const BYTES_LINHA = Math.ceil(LARGURA / 8);

export class Bits {
  b = new Uint8Array(BYTES_LINHA * ALTURA);
  tem(x, y) { return (this.b[y * BYTES_LINHA + (x >> 3)] >> (x & 7)) & 1; }
  por(x, y) { this.b[y * BYTES_LINHA + (x >> 3)] |= 1 << (x & 7); }
  tirar(x, y) { this.b[y * BYTES_LINHA + (x >> 3)] &= ~(1 << (x & 7)); }
}
