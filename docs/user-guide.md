# Guia de uso

## Instalar e abrir

Na raiz do repositório, com R instalado e acesso à internet para a primeira restauração:

```sh
Rscript --vanilla scripts/setup.R
Rscript scripts/start_app.R
```

Abra **http://127.0.0.1:3838**. Para outra porta: `Rscript scripts/start_app.R 4000`. A aplicação escuta somente no endereço local. Para encerrar, use Ctrl+C no terminal. Não foi projetada ou testada como serviço público multiusuário.

Use R 4.5.0 para reproduzir o ambiente de referência. Em Linux, compilar pacotes pode exigir compilador C/C++, make e `libuv1-dev`. R e Quarto não são instalados pelo `renv`; Quarto é necessário somente para renderizar os documentos `.qmd` dos exemplos.

## Analisar porcentagens

1. Selecione **Meus arquivos** e **Porcentagens corrigidas**.
2. Envie um CSV UTF-8 de até 25 MB e indique seu separador/decimal.
3. Selecione referência e teste, cada um com um lote e grade completa por unidade.
4. Informe título e condições do protocolo. Ajuste reamostragens/semente se necessário.
5. Execute a análise, examine advertências e seleções de tempos, depois baixe o HTML ou o ZIP.

Formato: `product,batch,unit,time_min,percent`. CSV com vírgula/ponto, ponto e vírgula/vírgula decimal e tabulação/ponto são suportados. Separadores de milhares não são aceitos. Identificadores são preservados como texto.

O exemplo simulado é identificado na interface e no relatório. Dados enviados pelo usuário não são automaticamente classificados como ensaio real ou validado. Se qualquer entrada mudar, resultados/exportações anteriores ficam indisponíveis até executar novamente.

## Analisar sinais

Selecione **Sinais analíticos + calibração**, envie amostras e padrões e confira o [dicionário de dados](../data/raw/README.md). Somente reposição imediata por meio sem fármaco é suportada. Dose e volume do vaso permanecem constantes em cada unidade.

A aba de quantificação apresenta a calibração e uma prévia da auditoria; o ZIP contém todas as linhas. R² alto não valida a curva. Fora da faixa de calibração, o cálculo para e informa o problema.

## Incerteza analítica opcional

Disponível no modo de sinais. Informe DP do sinal em UA e incertezas relativas em **porcentagem** para diluição, volume do vaso, dose e retirada. Deixe zero para não modelar aquela fonte. A incerteza dos coeficientes da calibração é obtida automaticamente da regressão.

Use valores sustentados por validação, certificados ou avaliações experimentais. A simulação é separada do bootstrap de unidades e não produz um intervalo combinado universal. Veja [as distribuições, os compartilhamentos e as rejeições](methods.md). Mais de 10% de sorteios inadmissíveis interrompem a propagação.

As sementes são separadas: bootstrap 2026 e simulação 2027 por padrão, ambas editáveis e registradas na exportação. Na API, a semente analítica é `uncertainty = list(seed = ..., ...)`.

## Linha de comando e API R

```sh
Rscript scripts/analyze.R profiles meus_perfis.csv outputs/meu_estudo Referencia Teste 1000
Rscript scripts/analyze.R raw minhas_amostras.csv minha_calibracao.csv outputs/meu_estudo Referencia Teste 1000
```

Esses comandos esperam CSV de vírgula/ponto; a API R permite outros formatos e metadados:

```r
source("R/load.R")
result <- run_project(
  mode = "raw", input = "amostras.csv", calibration_input = "padroes.csv",
  output = "outputs/meu_estudo", reference = "Referencia", test = "Teste",
  sep = ";", dec = ",", iterations = 1000, seed = 2026,
  metadata = list(title = "Meu estudo", protocol = "Identificação e condições do protocolo"),
  uncertainty = list(draws = 500, signal_sd = 0.0002, dilution_cv = 0.01,
                     volume_cv = 0.005, dose_cv = 0.01)
)
```

Na API, os CVs são **frações** (0,01 = 1%). Os números acima ilustram a sintaxe; não são estimativas recomendadas. O fluxo `run_project`/`analyze.R` exige uma pasta nova ou vazia. A exportação é preparada separadamente e publicada somente ao concluir; erros não substituem um relatório anterior. Os scripts legados de regeneração de exemplos continuam substituindo seus próprios arquivos de demonstração.

## Resultados

`report.html` é autônomo e não requer conexão ou Quarto. O ZIP inclui tabelas, gráficos, dados validados, parâmetros individuais, falhas de ajuste, configurações, metadados e `session-info.txt`. No modo bruto, inclui padrões/amostras importados, diagnóstico de calibração e balanço de massa. A propagação opcional acrescenta suas configurações, percentis, sorteios e motivos de rejeição.

Os arquivos recebidos na interface ficam na sessão local e são removidos ao encerrá-la. Guarde os downloads antes de sair. A pasta temporária de uma análise inválida pode existir até o fim da sessão; não é exibida como resultado concluído. Não existe envio de dados a um serviço de análise externo no fluxo implementado.

## Solução de problemas

- **Pacote ausente:** execute novamente o setup e confira mensagens da restauração.
- **Número inválido:** selecione o formato decimal correto e remova separadores de milhares.
- **Grade incompleta:** confira identificação, unidade, produto e todos os tempos; não preencha dados ausentes artificialmente para satisfazer o programa.
- **Comparação exploratória:** examine o motivo (unidades, tempos ou CV); não ajuste os dados para obter aprovação.
- **Falha cinética:** consulte o estado de cada ajuste. Não interprete parâmetros ausentes como zero.
- **Sorteios inadmissíveis:** reveja faixas e hipóteses; reduzir arbitrariamente a incerteza para concluir a simulação não valida o estudo.
