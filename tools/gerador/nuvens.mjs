// nuvens.mjs — a máscara das nuvens que cobrem as regiões fora do mapa
// (fora_do_mapa.mjs), na grade reduzida dela: 255 em toda a região de fora
// e caindo até 0 a [biomas] nuvem_borda_km para fora, para a nuvem esfumar
// por cima da terra vizinha. O jogo estica a máscara por cima do mapa.
import fs from "node:fs";
import path from "node:path";
import zlib from "node:zlib";
import { KM_CELULA, SAIDA, etapa, lerSecaoCfg } from "./grade.mjs";
import { ALT_CAMPO, LARG_CAMPO, REDUCAO, campoFora } from "./fora_do_mapa.mjs";

/** Grava assets/mapa/nuvens.bin.gz (1 byte por ponto) e devolve o tamanho dela. */
export function gravarNuvens() {
  const campo = campoFora(), borda = lerSecaoCfg("biomas").nuvem_borda_km / (KM_CELULA * REDUCAO);
  const mascara = Buffer.alloc(LARG_CAMPO * ALT_CAMPO);
  // Um ponto a menos de 1 de distância já tem célula de fora: nuvem cheia.
  for (let i = 0; i < mascara.length; i++) mascara[i] = Math.round(255 * Math.min(1, Math.max(0, 1 - (campo[i] - 1) / borda)));
  fs.writeFileSync(path.join(SAIDA, "nuvens.bin.gz"), zlib.gzipSync(mascara));
  etapa(`  nuvens: ${LARG_CAMPO} x ${ALT_CAMPO}`);
  return { largura: LARG_CAMPO, altura: ALT_CAMPO, reducao: REDUCAO };
}
