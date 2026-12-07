// faixas.mjs — monta o mapa detalhado em faixas de linhas (o mapa do mundo
// inteiro não caberia na memória). Cada faixa lê o relevo com uma sobra em
// cima e embaixo (para as distâncias até o mar e os rios), marca terra e
// lagos, pinta os rios, decide os biomas (VAZIO fora do mapa), abre
// as passagens e grava.
import { ALTURA, B, F, LARGURA, classeRio, etapa } from "./grade.mjs";
import { marcasDaFaixa } from "./agua.mjs";
import { mascaraDaFaixa } from "./fora_do_mapa.mjs";
import { lerLinhas } from "./relevo.mjs";
import { BLOCO, pixelsDaFaixa } from "./gravar.mjs";

const LINHAS_POR_FAIXA = 2 * BLOCO;

export async function gerarFaixas({ mar, lagos, rios, passagens, biomas, gravador }) {
  for (let y0 = 0; y0 < ALTURA; y0 += LINHAS_POR_FAIXA) {
    const y1 = Math.min(ALTURA, y0 + LINHAS_POR_FAIXA);
    const area = { largura: LARGURA, y0: Math.max(0, y0 - biomas.margem), y1: Math.min(ALTURA, y1 + biomas.margem) };
    const alt = lerLinhas(area.y0, area.y1);
    const marcas = marcasDaFaixa(mar, alt, area, lagos);
    rios.pintar(area, (x, y, bits, classe) => {
      const i = (y - area.y0) * LARGURA + x, m = marcas[i];
      if (m & F.TERRA) marcas[i] = (m & ~48) | bits | (Math.max(classeRio(m), classe) << 4);
    });
    const bioma = biomas.faixa(alt, marcas, area, y0, y1, mascaraDaFaixa(area));
    passagens.pintar({ largura: LARGURA, y0, y1 }, (x, y) => {
      const j = (y - y0) * LARGURA + x;
      if (bioma[j] === B.MONTANHA || bioma[j] === B.PICO) bioma[j] = B.COLINAS;
    });
    await gravador.juntar(0, pixelsDaFaixa(alt, marcas, bioma, area, y0, y1), y1 - y0);
  }
  etapa("  faixas prontas");
}
