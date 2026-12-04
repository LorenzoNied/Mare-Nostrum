# Mare Nostrum — regras do projeto

## Imagens (sprites, ícones, texturas, arte)

- Nunca desenhe imagens você mesmo (nem em código, nem pixel a pixel).
- Sempre peça para o Codex gerar, usando `codex exec` com a geração de imagens embutida dele.
- Antes de gerar, mostre ao Lorenzo o prompt da imagem e espere ele aprovar.
- Salve as imagens na pasta `assets/`.

## Desempenho: detalhe conforme o zoom

- Sempre aplicar "nível de detalhe por zoom": de longe, uma versão reduzida e leve; de perto, só os pedaços visíveis com detalhe total, carregados sob demanda e soltos quando saem da tela.
- No zoom distante, esconder detalhes pequenos (ruído, relevo fino, rótulos menores).
