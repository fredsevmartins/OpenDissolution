# OpenDissolution 1.0.0

Aplicação local em **R/Shiny** para estudar dissolução farmacêutica: arquivos próprios ou exemplos, quantificação desde o sinal analítico, comparação f₁/f₂, cinética das médias e das unidades, incerteza exploratória e exportação de relatórios e resultados.

**Uso educacional e exploratório.** Os dados incluídos são simulados. O programa não emite conclusão de equivalência nem substitui protocolo, validação analítica ou avaliação regulatória.

## Instalar e usar

Na raiz do repositório, use R 4.5.0 para reproduzir o ambiente testado:

```sh
Rscript --vanilla scripts/setup.R
Rscript scripts/start_app.R
```

Abra **http://127.0.0.1:3838**. Selecione exemplos ou envie seus CSVs; indique referência, teste e condições do estudo; execute e baixe o relatório HTML ou o ZIP completo. Se entradas mudarem, execute novamente para atualizar resultados/exportações. A interface aceita CSV com vírgula/ponto, ponto e vírgula/vírgula decimal e tabulação/ponto. O limite de upload é 25 MB.

`renv.lock` registra as versões dos pacotes; o setup as restaura. Em Linux, a instalação de fontes pode requerer compilador C/C++, make e `libuv1-dev`. Quarto é necessário apenas para renderizar os documentos `.qmd` dos exemplos; o relatório dos dados do usuário é gerado diretamente pela aplicação.

Leia o [guia de uso](docs/user-guide.md), os [métodos e pressupostos](docs/methods.md), a [verificação numérica independente](docs/validation.md) e o [histórico da versão](CHANGELOG.md).

## Fluxo com arquivos próprios

```sh
Rscript scripts/analyze.R profiles meus_perfis.csv outputs/meu_estudo Referencia Teste 1000
Rscript scripts/analyze.R raw minhas_amostras.csv minha_calibracao.csv outputs/meu_estudo Referencia Teste 1000
```

Esses comandos usam CSV de vírgula/ponto; outros formatos, metadados e propagação analítica opcional estão na interface e na API R documentada no guia. O resultado inclui `report.html`, dados validados, auditoria, modelos por unidade, configurações, advertências e ambiente. O fluxo de usuário exige uma pasta nova ou vazia e publica a pasta somente após concluir a exportação, evitando misturar execuções.

## Estudo demonstrativo completo

O [guia do exemplo](examples/README.md) apresenta três cenários com 12 unidades por produto: perfis próximos, teste mais lento e alta variabilidade. Inclui método de simulação, resultados, bootstrap, ajustes cinéticos, diagnóstico dos resíduos e discussão das limitações.

![Três cenários inteiramente simulados de dissolução](examples/figures/profiles.png)

| Cenário simulado | f₁ | f₂ | Verificações implementadas |
|---|---:|---:|---|
| Perfis próximos | 4,21 | 78,43 | Atendidas |
| Liberação mais lenta | 36,83 | 32,71 | Atendidas |
| Alta variabilidade | 8,27 | 62,54 | **Não atendidas: CV elevado** |

O terceiro cenário mostra por que f₂ acima de 50 não basta. Valores completos e intervalos estão na [síntese CSV](examples/results.csv). O [relatório HTML](examples/demonstration.html) está incluído no repositório: baixe o arquivo e abra no navegador; o GitHub exibe seu código-fonte. O [fonte Quarto](examples/demonstration.qmd) permite inspecionar e reproduzir a análise.

```sh
Rscript scripts/run_example.R
quarto render examples/demonstration.qmd
```

O primeiro comando também atualiza a figura e a síntese versionadas. Resultados detalhados são gravados em `outputs/demonstration/`. O relatório usa 2.000 reamostragens; o comando básico abaixo mantém 1.000 por padrão. As estimativas pontuais coincidem, mas os intervalos podem diferir.

## Executar

O [exemplo de quantificação desde o sinal analítico](examples/raw-concentrations.qmd) acrescenta calibração linear com intercepto, diluições e balanço de massa com reposição do meio. O [HTML pronto](examples/raw-concentrations.html) pode ser baixado e aberto no navegador.

```sh
Rscript scripts/run_raw_example.R
quarto render examples/raw-concentrations.qmd
```

Veja o [dicionário de dados brutos](data/raw/README.md). A entrada informa explicitamente volumes, dose e modo de reposição; concentrações fora da faixa de calibração são rejeitadas. Os resultados detalhados ficam em `outputs/raw-example/`. O intervalo bootstrap dos perfis não inclui a incerteza da calibração ou do preparo.

Os cálculos centrais usam R base. Execute os exemplos legados da raiz, após restaurar o ambiente:

```sh
Rscript scripts/run_analysis.R
Rscript tests/run_tests.R
Rscript tests/test_product.R
Rscript tests/test_app.R
# Dados próprios:
Rscript scripts/run_analysis.R meus_dados.csv outputs/meu_estudo Referencia Teste
```

Resultados em `outputs/example/` por padrão: tabelas CSV, perfis em PDF, advertências e versões do ambiente. Também são salvos os dados validados e o caminho/hash MD5 da entrada para rastreabilidade. Arquivos existentes na pasta de saída são substituídos. Compare exatamente dois produtos, um lote por produto; execute comparações entre lotes separadamente.

## Dados de entrada

CSV UTF-8 com vírgula e ponto decimal; uma linha por unidade e tempo:

| Coluna | Significado |
|---|---|
| `product` | Produto/formulação |
| `batch` | Lote |
| `unit` | Unidade individual (pode repetir entre produtos) |
| `time_min` | Tempo não negativo em minutos |
| `percent` | Porcentagem acumulada dissolvida, já corrigida |

Valores ausentes, identificadores vazios, negativos, duplicações e grades incompletas são rejeitados. Valores acima de 100% e perfis decrescentes geram avisos, sem correção automática. Tempo zero é opcional e fica fora de f₁/f₂ e dos ajustes.

`correct_replacement_sampling()` em `R/validation.R` calcula a correção de retiradas **com reposição imediata**, concentração homogênea e volume total constante. Concentração em massa/volume, volumes na mesma unidade, dose na mesma unidade de massa. Corrija diluições antes de usá-la. Não se aplica à retirada sem reposição.

## Métodos e limites

- **Perfis:** média, desvio padrão e CV por produto e tempo; linhas individuais e barras de ±1 desvio padrão (não intervalo de confiança).
- **f₁/f₂:** mesmos tempos positivos; verificações de ao menos 12 unidades por produto e três tempos. CV máximo de 20% no primeiro tempo positivo e 10% nos demais usados. A seleção conservadora encerra no primeiro tempo em que **qualquer** média supera 85%, incluindo esse ponto: nenhum produto contribui com mais de um ponto acima de 85%. Todos os tempos e a seleção são exportados. Não exclua tempos para melhorar o resultado.
- **Interpretação:** f₁ entre 0 e 15 e f₂ entre 50 e 100 são faixas frequentemente usadas; não bastam para estabelecer similaridade. Quando alguma condição implementada falha, os fatores ficam explicitamente marcados como exploratórios. Aparato, meio, condições sink, tempos definidos no protocolo e adequação do método exigem avaliação externa.
- **Bootstrap:** reamostragem de unidades completas, independente por produto, preservando as medidas repetidas. Intervalo percentil de 95% para f₂ nos tempos selecionados originalmente. É exploratório, não um procedimento regulatório de aceitação, e não corrige a inaplicabilidade do f₂ convencional.
- **Cinética:** primeira ordem `100(1-exp(-kt))` e Weibull `100(1-exp(-(t/alpha)^beta))`, ajustadas às médias nos tempos positivos por mínimos quadrados não lineares, com parâmetros positivos e assíntota fixa em 100%. Essa assíntota pode ser inadequada para certas formulações. São exportados parâmetros, RMSE, AIC e resíduos; falhas de ajuste são registradas. Compare AIC apenas no mesmo produto e conjunto de observações. O ajuste às médias não modela a variabilidade entre unidades nem comprova mecanismo de liberação.
- **Cinética por unidade:** ajustes individuais e intervalos percentis da média dos parâmetros por bootstrap entre unidades ajustadas. Falhas são contadas; os intervalos ficam condicionados aos ajustes bem-sucedidos e não incluem incerteza analítica.
- **Propagação analítica opcional:** covariância da calibração e incertezas informadas para sinal, diluição, volume, dose e retirada. Distribuições e compartilhamentos são explícitos; não combina automaticamente o bootstrap de unidades. Veja [os métodos](docs/methods.md).

## Relatório

Instale a [CLI do Quarto](https://quarto.org/docs/get-started/) e os pacotes R para renderização:

```r
install.packages(c("knitr", "rmarkdown"))
```

```sh
quarto render reports/study.qmd
quarto render reports/study.qmd -P input:meus_dados.csv -P reference:Referencia -P test:Teste
```

O relatório Quarto recalcula os resultados e inclui advertências. Caminhos de entrada são relativos à raiz do projeto. Preencha objetivo, método e discussão antes de usar em trabalho acadêmico. Não execute `renv::init()` para substituir o ambiente da versão: use o setup/restore do lockfile fornecido.

A automação fixa Ubuntu 24.04, R 4.5.0 e Quarto 1.11.9, instala `libuv1-dev` e restaura os pacotes de `renv.lock` antes de testar e renderizar. A [validação](docs/validation.md) distingue verificações computacionais de validação experimental/regulatória.

## Estrutura

| Pasta | Conteúdo |
|---|---|
| `app.R`, `www/` | Interface local e apresentação |
| `renv/`, `renv.lock` | Ativação e versões do ambiente |
| `R/` | Validação, estatística, comparação, modelos e gráficos |
| `data/` | Dados simulados e orientação |
| `scripts/` | Execução e geração do exemplo |
| `reports/` | Relatório Quarto parametrizado |
| `tests/` | Testes numéricos e de validação |
| `docs/` | Roteiro científico e referências |
| `outputs/` | Resultados locais, não versionados |

Veja [o roteiro científico](docs/study-plan.md). Modelos com platô livre, efeitos mistos e homologação em dados experimentais exigem desenvolvimento e evidência adicionais. A versão entregue cobre o fluxo exploratório local descrito no guia.
