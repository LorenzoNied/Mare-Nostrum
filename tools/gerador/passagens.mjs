// passagens.mjs — abre um corredor habitável em cada passo de montanha,
// seguindo o caminho mais baixo e suave entre os dois vales.
import { B, KM_CELULA, etapa, lerSecaoCfg } from "./grade.mjs";
import { linha } from "./desenho.mjs";
import { suavizar } from "./caminho.mjs";
import { PASSOS } from "./passos_montanha.mjs";

export function abrirPassagens(bioma, altM, caminho) {
  const c = lerSecaoCfg("biomas");
  const raio = Math.round(c.passagem_busca_km / (2 * KM_CELULA));
  const peso = (i, n) => 1 + Math.max(0, altM[n] - 400) / 150 + Math.abs(altM[n] - altM[i]) / 25;
  let abertas = 0;
  for (const [nome, ...pontos] of PASSOS) {
    const lista = caminho(pontos, raio, peso);
    if (!lista) { etapa(`  passagem sem caminho: ${nome}`); continue; }
    const p = suavizar(lista, 2);
    for (let k = 0; k + 1 < p.length; k++)
      linha(...p[k], ...p[k + 1], c.passagem_largura_celulas, (i) => {
        if (bioma[i] === B.MONTANHA || bioma[i] === B.PICO) bioma[i] = B.COLINAS;
      });
    abertas++;
  }
  etapa(`  ${abertas} passagens abertas`);
}
