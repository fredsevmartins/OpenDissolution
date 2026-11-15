# Métodos da versão 1.0.0

## Escopo científico

Produto local de análise exploratória de dissolução farmacêutica. Os exemplos são sintéticos. A versão não demonstra equivalência, bioequivalência, intercambialidade, conformidade regulatória ou validação de método. O usuário precisa definir o protocolo e selecionar dados experimentais adequados.

Registre no campo de protocolo: produto, dose, tipo de liberação, lotes, aparato, meio/pH, rotação, temperatura, volume, tempos, retiradas/reposição, método analítico, critérios, autoridade e versão da orientação aplicável. O programa armazena o texto informado; não certifica sua adequação.

## Regra conservative-f2-v1

Mesmos tempos por unidade e produto; um lote por produto. Tempo zero excluído. Encerra no primeiro tempo em que **qualquer média supera 85%**, incluindo esse tempo. Verifica ao menos 12 unidades por produto, três tempos selecionados, CV ≤20% no primeiro tempo positivo e ≤10% nos demais selecionados. CV indefinido impede a indicação de condições atendidas.

A seleção conservadora é uma escolha explícita da implementação. Não afirma representar integralmente FDA, EMA ou ANVISA. Tempos não devem ser excluídos para melhorar fatores. As verificações e os tempos usados ficam no relatório e em CSV. f₁ depende da referência; f₂ mede diferenças de médias e não substitui exame da variabilidade.

## Quantificação

OLS linear de sinal versus concentração com intercepto livre e sem ponderação. Requer ao menos quatro padrões e três níveis distintos não negativos, inclinação positiva e valores finitos. Esses requisitos estruturais não validam a calibração. Sinal é convertido à concentração da alíquota, então multiplicado pela diluição. Valores fora da faixa são rejeitados, salvo tolerância numérica minúscula no zero.

Concentração em mg/mL, volumes em mL, dose em mg. Somente reposição imediata com meio sem fármaco, volume homogêneo e constante por unidade. Massa acumulada = massa atual no vaso + massa retirada antes; a coleta atual não é somada duas vezes. Dose informada é nominal; não há correção automática por teor. Método sem reposição não é suportado.

## Dois tipos distintos de incerteza

**Bootstrap de unidades:** reamostra curvas completas, independentemente por produto, com tempos fixados na seleção original. Intervalo percentil exploratório de f₂. Não inclui calibração/preparo. Não há regra regulatória automática de aceitação.

**Propagação analítica opcional:** simulação paramétrica sob hipóteses explícitas. Coeficientes da calibração seguem normal multivariada com covariância estimada por OLS (erros independentes, homoscedásticos, aproximadamente normais, concentrações dos padrões consideradas conhecidas). Sinal da amostra pode receber erro normal independente com DP em UA informado. Diluição, volume, dose e retirada usam multiplicadores lognormais positivos com média 1 e CV informado.

Os coeficientes sorteados são compartilhados por todas as amostras da calibração. Volume e dose são comuns entre tempos de cada unidade; diluições, sinais e retiradas variam por observação, independentemente nas hipóteses implementadas. Correlações de pipetas, balanças, padrões e preparo em comum não são modeladas, exceto os compartilhamentos explícitos. CV zero desliga aquela fonte; não significa que ela seja experimentalmente nula.

O tempo zero é excluído da simulação apenas se for condição inicial sem massa ou retirada. Não ocorre reamostragem de unidades. Percentis são condicionais aos sorteios admissíveis, cujas rejeições ficam contabilizadas; mais de 10% de rejeições interrompem a simulação. Isso evita interpretar resultados após exclusões extensas, mas o limiar não é um critério científico de validação. A opção é uma análise de sensibilidade, não uma estimativa universal de incerteza total.

## Cinética

Primeira ordem e Weibull com parâmetros positivos e assíntota fixa em 100%. Ajustes às médias fornecem RMSE, AIC, parâmetros e resíduos. AIC é apenas diagnóstico exploratório, condicionado às hipóteses de erro; médias correlacionadas entre tempos não constituem observações independentes garantidas.

Também são ajustadas as curvas de cada unidade. As tabelas individuais registram falhas, e a síntese informa n_fitted/n_failed. Intervalos percentis da **média dos parâmetros** usam bootstrap das unidades com ajuste bem-sucedido. Se houver falhas, há seleção e os intervalos são condicionais ao subconjunto ajustado. Não são intervalos de previsão, incerteza intrínseca de cada ajuste ou prova de mecanismo.

A adequação do platô fixo deve ser examinada; ajuste de platô livre, efeitos mistos e modelos mecanísticos exigem desenvolvimento adicional. Higuchi/Korsmeyer–Peppas não são aplicados automaticamente sem justificar a região de ajuste.

## Referências

- Moore JW, Flanner HH. Mathematical comparison of dissolution profiles. Pharmaceutical Technology. 1996;20(6):64–74.
- Costa P, Sousa Lobo JM. Modeling and comparison of dissolution profiles. Eur J Pharm Sci. 2001;13(2):123–133. DOI 10.1016/S0928-0987(01)00095-1.
- [FDA: Dissolution Testing of Immediate Release Solid Oral Dosage Forms](https://www.fda.gov/regulatory-information/search-fda-guidance-documents/dissolution-testing-immediate-release-solid-oral-dosage-forms).
- [EMA: Investigation of bioequivalence](https://www.ema.europa.eu/en/investigation-bioequivalence-scientific-guideline).
- [ICH: Quality Guidelines, Q2(R2) e Q14](https://www.ich.org/page/quality-guidelines).
