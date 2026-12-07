// tiff.mjs — lê um GeoTIFF simples (uma camada, faixas, sem compressão, LZW
// ou deflate), como os do WorldClim. Devolve a grade de números e o tamanho.
import fs from "node:fs";
import zlib from "node:zlib";

/** { largura, altura, valores: Float32Array, semDado } */
export function lerTiff(arquivo) {
  const b = fs.readFileSync(arquivo);
  if (b.toString("latin1", 0, 2) !== "II") throw new Error(`${arquivo}: só TIFF "little-endian"`);
  const tags = lerTags(b, b.readUInt32LE(4));
  const largura = tags[256][0], altura = tags[257][0], bits = tags[258][0];
  const compressao = tags[259][0], formato = tags[339]?.[0] ?? 1, previsor = tags[317]?.[0] ?? 1;
  if (![1, 5, 8].includes(compressao) || previsor !== 1 || tags[322]) throw new Error(`${arquivo}: formato de TIFF não suportado`);
  const inicios = tags[273], tamanhos = tags[279], linhasPorFaixa = tags[278]?.[0] ?? altura;
  const bytesLinha = largura * bits / 8, bruto = Buffer.alloc(bytesLinha * altura);
  for (let k = 0; k < inicios.length; k++) {
    const pedaco = b.subarray(inicios[k], inicios[k] + tamanhos[k]);
    const linhas = Math.min(linhasPorFaixa, altura - k * linhasPorFaixa);
    const saida = compressao === 5 ? lzw(pedaco, linhas * bytesLinha) : compressao === 8 ? zlib.inflateSync(pedaco) : pedaco;
    bruto.set(saida.subarray(0, linhas * bytesLinha), k * linhasPorFaixa * bytesLinha);
  }
  const valores = new Float32Array(largura * altura);
  const ler = { "3_32": (o) => bruto.readFloatLE(o), "2_16": (o) => bruto.readInt16LE(o), "1_16": (o) => bruto.readUInt16LE(o),
    "2_32": (o) => bruto.readInt32LE(o) }[`${formato}_${bits}`];
  if (!ler) throw new Error(`${arquivo}: números de ${bits} bits tipo ${formato} não suportados`);
  for (let i = 0; i < valores.length; i++) valores[i] = ler(i * bits / 8);
  const semDado = tags[42113] ? Number(String.fromCharCode(...tags[42113]).replace(/\0/g, "")) : NaN;
  return { largura, altura, valores, semDado };
}

// Lê as etiquetas (tags) do primeiro diretório do TIFF.
function lerTags(b, inicio) {
  const TAM = { 1: 1, 2: 1, 3: 2, 4: 4, 11: 4, 12: 8 };
  const tags = {};
  for (let k = 0; k < b.readUInt16LE(inicio); k++) {
    const e = inicio + 2 + k * 12, tag = b.readUInt16LE(e), tipo = b.readUInt16LE(e + 2), n = b.readUInt32LE(e + 4);
    const o = n * TAM[tipo] <= 4 ? e + 8 : b.readUInt32LE(e + 8), v = [];
    for (let j = 0; j < n; j++) {
      const p = o + j * TAM[tipo];
      v.push(tipo === 3 ? b.readUInt16LE(p) : tipo === 4 ? b.readUInt32LE(p) : tipo === 12 ? b.readDoubleLE(p) : tipo === 11 ? b.readFloatLE(p) : b[p]);
    }
    tags[tag] = v;
  }
  return tags;
}

// Descompressão LZW do TIFF (códigos de 9 a 12 bits, o mais alto primeiro).
function lzw(entrada, tamanho) {
  const saida = Buffer.alloc(tamanho);
  const prefixo = new Int32Array(4096).fill(-1), sufixo = new Uint8Array(4096), comprimento = new Uint16Array(4096);
  for (let i = 0; i < 256; i++) { sufixo[i] = i; comprimento[i] = 1; }
  let bit = 0, largura = 9, proximo = 258, anterior = -1, p = 0;
  const ler = () => {
    let v = 0;
    for (let k = 0; k < largura; k++, bit++) v = (v << 1) | ((entrada[bit >> 3] >> (7 - (bit & 7))) & 1);
    return v;
  };
  const escrever = (c) => {
    const n = comprimento[c];
    for (let k = c, q = p + n - 1; k !== -1; k = prefixo[k]) if (q < tamanho) saida[q--] = sufixo[k]; else q--;
    p += n;
  };
  const primeiro = (c) => { while (prefixo[c] !== -1) c = prefixo[c]; return sufixo[c]; };
  const juntar = (pref, letra) => {
    prefixo[proximo] = pref; sufixo[proximo] = letra; comprimento[proximo] = comprimento[pref] + 1;
    proximo++;
    if (proximo + 1 >= 1 << largura && largura < 12) largura++;
  };
  while (bit + largura <= entrada.length * 8 && p < tamanho) {
    const c = ler();
    if (c === 257) break;
    if (c === 256) { largura = 9; proximo = 258; anterior = -1; continue; }
    if (anterior === -1) escrever(c);
    else if (c < proximo) { escrever(c); juntar(anterior, primeiro(c)); }
    else { juntar(anterior, primeiro(anterior)); escrever(c); }
    anterior = c;
  }
  return saida;
}
