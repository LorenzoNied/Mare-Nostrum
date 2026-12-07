# Mare Nostrum — regras do projeto

## Imagens (sprites, ícones, texturas, arte)

- Nunca desenhe imagens você mesmo (nem em código, nem pixel a pixel).
- Sempre peça para o Codex gerar, usando `codex exec` com a geração de imagens embutida dele.
- Antes de gerar, mostre ao Lorenzo o prompt da imagem e espere ele aprovar.
- Salve as imagens na pasta `assets/`.

## Desempenho: detalhe conforme o zoom

- Sempre aplicar "nível de detalhe por zoom": de longe, uma versão reduzida e leve; de perto, só os pedaços visíveis com detalhe total, carregados sob demanda e soltos quando saem da tela.
- No zoom distante, esconder detalhes pequenos (ruído, relevo fino, rótulos menores).

## Organização do código

Vale para todo código novo e para o que for alterado.

- Uma pasta por assunto em `scripts/`: `nucleo` (ferramentas gerais e o relógio), `mundo` (mapa), `territorio` (regras de reinos e terras), `cidades` (população e povoados), `producao` (estoques, edifícios e receitas), `partida` (fases e controles), `rotas` (carroças, comboios e estradas), `interface` (painéis). Assunto novo (rotas, bots) = pasta nova.
- Uma tarefa por arquivo, com até ~250 linhas. Passou disso, dividir.
- Regras do jogo não desenham nem conhecem a interface: avisam por sinais. A interface e as fases chamam as regras.
- Só os scripts de que todos precisam são autoload (hoje: `Config`, `DadosMapa`, `Tempo`, `Territorio`, `Cidades`, `Rotas`).
- Conta pesada (como o alcance de uma cidade) roda em segundo plano (`WorkerThreadPool`) e só lê cópias dos dados, nunca os autoloads.
- Nomes em português: arquivos e funções em `snake_case`, classes em `PascalCase`, `_` na frente do que é interno. Tipos sempre declarados.
- Todo arquivo começa com um comentário simples dizendo para que serve.
- Números de ajuste só em `config/balanco.cfg` (lidos com `Config.numero(secao, chave)`) ou, para itens, edifícios, receitas, jazidas e necessidades, em `config/producao.cfg` (lido pelo `Catalogo`). Sem valor padrão no código.
- Sem código morto: o que deixou de ser usado sai, inclusive do `balanco.cfg` e do README.
- Cada sistema tem um teste em `testes/`. Rodar os testes do que mudou antes de entregar.
- Depois de criar ou mover arquivos `.gd`, rodar `Godot --headless --path . --import`.
