# Contrato do mock JSON — v2.1 (08/12/2026)

Substitui a v1 (marcada como suposição). Implementado pelo gerador `mock_fiscal`. Itens com **[premissa]** são escolhas de mock, não regra legal.

## Correções sobre a v1

| P | Problema na v1 | Correção |
|---|---|---|
| P0 | `valor_total_cent` ambíguo e regra 2 errada: ignora IPI, ICMS-ST e IBS/CBS/IS. A partir de 2027 o split retém sobre um total que a v1 não representa | `valor_nf_cent` (vNF) e `valor_total_cent` (vNFTot); `valor_total_item_cent` (vItem); invariantes I1–I4 |
| P1 | Não existe a própria empresa: toda nota fica com um lado órfão | `participantes.tipo` ganha `proprio` |
| P2 | Sem calendário tributário nem base de cálculo | Tabela de parâmetros + `vbc_cent`, IBS UF e municipal separados |
| P3 | Órfãos injetados em `nf_id` quebram as somas e geram falso positivo | Órfãos e duplicatas são linhas extras, contadas em manifesto |
| P4 | "Entrada gera crédito" está errado: a apropriação depende da extinção do débito | Nova entidade `extincoes_debito`; regra própria para Simples |
| P5 | Split sem data de início, meio de pagamento ou público | Só B2B, só a partir de 07/2027 **[premissa]**, sem cartão |
| P6 | 50–200 MB por arquivo é impossível com partição diária | `dt` = lote mensal; até 128 MB, sem mínimo |
| P7 | Unidade das alíquotas e arredondamento indefinidos | Pontos percentuais, `decimal(7,4)`, HALF_UP, schema explícito |
| P8 | CNPJ e chave só numéricos; sem histórico de regime nem cancelamento | Formato alfanumérico; versões por chave de negócio |

## 1. Destino e formato

- `/Volumes/new_tax/landing/raw/<entidade>/dt=YYYY-MM-01/*.json[.gz]`
- `dt` é o mês do lote (`_emitted_at`), não o dia da emissão. 36 lotes, 2026-01 a 2028-12.
- Produtos e participantes no lote `dt=2026-01-01`; participantes com CNPJ alfanumérico em `2026-08`; mudanças de regime no mês da vigência; preços no mês de `vigencia_inicio`.
- JSON Lines, UTF-8. Até 128 MB por arquivo **antes** de compressão, sem mínimo.
- Datas ISO 8601 com offset `-03:00`. Dinheiro em centavos (inteiro).
- Toda linha: `_event_id` (uuid) e `_emitted_at` (timestamp).
- Leitura com schema explícito, sem inferência (inferência transforma decimal em double).

Volume medido na execução em escala cheia (seed 42), com duplicatas e órfãos:

| entidade | linhas | sem compressão | gzip | maior arquivo (sem compressão) |
|---|---|---|---|---|
| produtos | 5.043 | 1 MB | <1 MB | 1 MB |
| participantes | 21.229 | 8 MB | 1 MB | 7 MB |
| precos | 507.580 | 144 MB | 24 MB | 38 MB |
| notas_fiscais | 1.545.079 | 700 MB | 137 MB | 19 MB |
| itens_nota | 6.091.713 | 3,9 GB | 557 MB | 108 MB |
| pagamentos | 2.461.262 | 941 MB | 146 MB | 27 MB |
| extincoes_debito | 749.184 | 185 MB | 28 MB | 9 MB |

Total: 11,4M linhas, ~5,8 GB sem compressão, ~0,9 GB em gzip.

## 2. Entidades

**produtos** — chave `produto_id`
`produto_id`, `sku`, `descricao`, `ncm` str(8), `categoria`, `unidade`, `beneficio_ibs_cbs` enum(`nenhum`,`aliquota_zero_cesta_basica`,`reducao_60`,`reducao_30`), `ativo` bool, `atualizado_em`
(a v1 misturava categoria, como `saude`, com benefício, como `reducao_60`; `reducao_30` não é gerada)
Códigos usados em `cst_ibs_cbs`/`cclass_trib`: 000/000001 (sem benefício), 200/200003 (cesta básica), 200/200032 (medicamentos, 60%).

**participantes** — chave `participante_id`; todos PJ
`participante_id`, `tipo` enum(`proprio`,`fornecedor`,`cliente`), `cnpj` str(14), `razao_social`, `uf`, `municipio_ibge` str(7), `regime_tributario` enum(`simples`,`presumido`,`real`), `optante_ibs_cbs_regular` bool, `vigencia_inicio` date, `atualizado_em`
- `proprio`: 1 matriz e 4 filiais (PE, SP, BA, CE, PB) **[premissa]**.
- Fora do Simples, `optante_ibs_cbs_regular` = true. No Simples pode mudar em 2027-01 e 2027-07 (cada mudança é um novo evento).

**precos** — chave (`produto_id`,`uf`,`vigencia_inicio`)
`preco_id`, `produto_id`, `uf`, `custo_aquisicao_cent`, `preco_venda_cent`, `vigencia_inicio`, `vigencia_fim` (inclusiva; null = vigente), `motivo` enum(`reajuste`,`repasse_tributario`,`promocao`)

**notas_fiscais** — chave `nf_id`
`nf_id`, `chave_acesso` str(44), `tipo` enum(`entrada`,`saida`), `emitente_id`, `destinatario_id`, `uf_origem`, `uf_destino`, `cfop`, `data_emissao`, `valor_nf_cent`, `valor_total_cent`, `status` enum(`autorizada`,`cancelada`,`denegada`), `status_em`
- Entrada: fornecedor → próprio. Saída: próprio → cliente. ~35% entradas **[premissa]**.
- Cancelamento é um segundo evento do mesmo `nf_id` (~2% **[premissa]**).

**itens_nota** — chave `item_id`
`item_id`, `nf_id`, `n_item`, `produto_id`, `quantidade` decimal(18,4), `valor_unitario_cent`, `valor_bruto_cent`, `desconto_cent`, `valor_total_item_cent`
`tributos_legado`: { `icms_aliq`, `icms_cent`, `icms_st_cent`, `pis_cent`, `cofins_cent`, `ipi_cent` }
`tributos_novos` (null para emitente do Simples em 2026): { `cst_ibs_cbs`, `cclass_trib`, `vbc_cent`, `cbs_aliq`, `cbs_cent`, `ibs_uf_aliq`, `ibs_uf_cent`, `ibs_mun_aliq`, `ibs_mun_cent`, `is_aliq`, `is_cent`, `reducao_aliq_pct` }

- `valor_bruto_cent` = HALF_UP(`quantidade` × `valor_unitario_cent`). Inclui ICMS, PIS e Cofins; não inclui IBS, CBS nem IS.
- `vbc_cent` = bruto − desconto − ICMS − PIS − Cofins.
- Alíquota é a nominal. Valor = HALF_UP(`vbc_cent` × aliq/100 × (1 − redução/100)).
- Em Python usar `Decimal` com `ROUND_HALF_UP`; `round()` arredonda para o par.

**pagamentos** — chave `pagamento_id`
`pagamento_id`, `nf_id`, `metodo` enum(`pix_estatico`,`pix_dinamico`,`boleto`,`cartao`,`ted`), `valor_pago_cent`, `data_pagamento`, `parcela`, `total_parcelas`,
`split_payment`: { `aplicado`, `cbs_retido_cent`, `ibs_retido_cent`, `data_repasse`, `modalidade` enum(`inteligente`,`superinteligente`,`simplificado`) ou null }
- `ted` e `pix_estatico` → `inteligente`; `boleto` e `pix_dinamico` → `superinteligente`.
- `simplificado` não é gerado: não dá crédito ao adquirente do regime regular e o mock é B2B.
- Nada de pagamento depois de 2028-12-31; parcela futura não é emitida.

**extincoes_debito** (nova) — chave `extincao_id`
`extincao_id`, `nf_id`, `tributo` enum(`cbs`,`ibs`), `valor_extinto_cent`, `data_extincao`, `modalidade` enum(`split`,`recolhimento_fornecedor`,`compensacao`)
- Gerada para notas de entrada a partir de 2027 **[premissa]**, ~0,75M linhas (por tributo; uma por retenção de split mais o saldo).
- Crédito de entrada: "a apropriar" na emissão, "apropriado" na extinção.
- Deixar ~5% das entradas sem extinção **[premissa]**.

## 3. Parâmetros por vigência (tabela no gerador e no pipeline, nunca fixos no código das transformações)

| vigência | CBS | IBS UF | IBS mun. | PIS/Cofins | IPI | IBS/CBS no total | split no mock |
|---|---|---|---|---|---|---|---|
| 2026 | 0,9 | 0,1 | 0 | vigentes | vigente | não | não |
| 2027-01 a 06 | 11,2* | 0,05 | 0,05 | 0 | 0** | sim | não |
| 2027-07 a 2028-12 | 11,2* | 0,05 | 0,05 | 0 | 0** | sim | B2B |

\* Referência do TCU de 11,3% menos 0,1 p.p. **Ainda não fixada**: a CAE do Senado tinha o tema na pauta de 08/12/2026 e o prazo do Senado é 15/12. A de 2028 usa o mesmo valor **[premissa]**.
\*\* Há exceção para produtos concorrentes da Zona Franca de Manaus; o mock ignora **[premissa]**.

Outros parâmetros **[premissa]**:
- PIS/Cofins 2026: real 1,65/7,6; presumido 0,65/3; Simples sem destaque.
- ICMS: tabela simplificada por UF; IBS/CBS fora da base do ICMS (há discussão sobre isso).
- `is_cent` = 0 em todo o período até definir produtos e alíquotas.
- ICMS interno 18% em todas as UFs, interestadual 7% ou 12%; ICMS-ST 8% em bebidas e saúde nas entradas; IPI por categoria só em 2026.
- Split usado em 40% das operações elegíveis.
- Simples sem regime regular, 2027+: `cbs_cent` e IBS representam só o crédito transferível (alíquota de mock arbitrária: CBS 3,0; IBS 0,01) e não somam no total.
- O split pode reter menos que o proporcional; no mock, ~80% retêm o valor cheio e o resto menos.

## 4. Invariantes (rodar depois de deduplicar e pegar a última versão)

- **I1** `valor_total_item_cent` = bruto − desconto + ICMS-ST + IPI + T, com T = CBS + IBS UF + IBS mun. + IS se emissão ≥ 2027-01-01 e emitente no regime regular na data da emissão; senão 0.
- **I2** `valor_nf_cent` = Σ(bruto − desconto + ICMS-ST + IPI)
- **I3** `valor_total_cent` = Σ `valor_total_item_cent`
- **I4** Σ `valor_pago_cent` ≤ `valor_total_cent`
- **I5** Retenção cheia calculada pelo acumulado: parcela *k* = HALF_UP(T × pago acumulado até *k* / total) − HALF_UP(T × pago acumulado até *k*−1 / total), com T = CBS (ou IBS) da nota. Teste: retido por parcela ≤ proporcional + 1 centavo e Σ retido ≤ T. Arredondar cada parcela isoladamente estoura T em ~35% das notas simuladas.
- **I6** `aplicado` = false ⇒ retidos 0, `modalidade` e `data_repasse` null.
- **I7** `aplicado` = true ⇒ nota emitida a partir de 2027, pagamento ≥ 2027-07-01, não é cartão, emitente e destinatário no regime regular, `data_repasse` ≥ data do pagamento.
- **I8** Nota cancelada ou denegada não tem pagamento nem crédito/débito (o cancelamento é emitido antes de qualquer pagamento).
- **I9** Sem sobreposição de vigência por (`produto_id`,`uf`).
- **I10** CFOP: entrada 1 (mesma UF) ou 2; saída 5 ou 6.
- **I11** Extinção por tributo e nota ≤ valor destacado; linhas `split` somam o retido nos pagamentos da nota.

Não criar teste do tipo "data ≤ agora": o mock vai até 2028.

## 5. CNPJ e chave de acesso

- `cnpj`: `^[0-9A-Z]{12}[0-9]{2}$`. Nunca converter para número nem remover letras.
- `chave_acesso`: `^[0-9]{6}[0-9A-Z]{12}[0-9]{26}$`; contém o AAMM da emissão e o CNPJ do emitente.
- DV módulo 11 com valor do caractere = ASCII − 48 (testado com o exemplo da RFB `12.ABC.345/01DE-35`).
- ~5% dos participantes com letras, só em notas a partir de 08/2026 **[premissa]**.

## 6. Defeitos injetados e manifesto

- Duplicatas: +1% por entidade, linha idêntica (mesmo `_event_id`). 20% delas chegam no lote do mês seguinte, então a deduplicação precisa ser entre lotes.
- Versão não é duplicata: mesma chave de negócio, novo `_event_id`, `_emitted_at` maior.
- Órfãos (~0,5%):
  - linhas **extras** em `itens_nota.nf_id` (`NF8…`), `pagamentos.nf_id` (`NF9…`), `precos.produto_id` (`PRD9…`);
  - troca no lugar só em `itens_nota.produto_id`, que não afeta somas.
- Manifesto em `/Volumes/new_tax/landing/raw/_manifest/manifest.json` (`raw` é o Volume; o caminho da v2 ficava fora dele): seed, linhas, eventos, duplicatas, versões e órfãos por FK. Os testes comparam com contagem exata.
- Mesmo seed ⇒ mesmos dados.

## 7. Em aberto

1. Alíquota da CBS fixada pelo Senado.
2. NT 2026.008: usei a regra da v1.01 (vProd sem IBS/CBS/IS) por fontes secundárias; há menção a uma v1.02, que não conferi. Não li o PDF da NT.
3. Preenchimento de IBS/CBS por optantes do Simples a partir de 2027.
4. Cronograma do split: fontes de mercado falam em piloto desde março de 2027; a RFB, segundo a imprensa, em 2º semestre.
5. Se `denegada` ainda faz sentido como status (não verifiquei).

## 8. Referências (consultadas em 08/12/2026)

"Página" = abri o endereço (só um trecho no caso da LC 214); "trecho" = li só o resultado da busca.

### Usadas

| Fonte | Tipo | Leitura | Sustenta |
|---|---|---|---|
| [LC 214/2025 compilada](https://planalto.gov.br/ccivil_03/leis/lcp/Lcp214compilado.htm) | oficial | página (primeiros 100 mil caracteres: arts. 12, 31–35, 47) | base de cálculo, split, crédito |
| [RFB, CNPJ alfanumérico](https://www.gov.br/receitafederal/pt-br/centrais-de-conteudo/publicacoes/perguntas-e-respostas/cnpj/cnpj-alfanumerico.pdf) | oficial | trecho | formato e DV |
| [Valor Final](https://valorfinal.com.br/reforma-tributaria) | guia | trecho | alíquotas 2026–2028 |
| [InvestNews](https://investnews.com.br/?p=889785) | jornalística | trecho | PIS/Cofins e IPI em 2027 |
| [Migalhas, CAE](https://www.migalhas.com.br/quentes/470018/aliquota-da-cbs-para-2027-esta-na-pauta-da-cae-do-senado-nesta-terca) | jornalística | trecho | CBS 11,3% pendente |
| [Barbieri, CBS 2027](https://www.barbieriadvogados.com/aliquota-cbs-2027/) | escritório | trecho | prazo do Senado |
| [Barbieri, split](https://www.barbieriadvogados.com/split-payment-reforma-tributaria/) | escritório | trecho | split no 2º semestre de 2027 |
| [Matera](https://www.matera.com/br/blog/o-que-e-split-payment/) | fornecedor | trecho | fases por meio de pagamento |
| [Inventti, NT 2026.008 v1.01](https://inventti.com.br/reforma-tributaria-nt-2026-008-v1-01-prazo-prorrogado-e-ibs-cbs-e-is-fora-do-valor-do-produto/) | fornecedor | trecho | vProd e vItem |
| [TOTVS, NT 2026.008](https://www.totvs.com/blog/fiscal-clientes/reforma-tributaria-nfe-nfce-nota-tecnica-atualiza-campos-para-informacao-do-valor-liquido-do-produto/) | fornecedor | trecho | vProd, vItem |
| [NFE.io, NT 2025.002](https://nfe.io/docs/documentacao/reforma-tributaria/conceitos-funcionais/nota-fiscal-de-produto/adequacao-nt-2025-002-rtc-v150/) | fornecedor | trecho | vNF sem IBS/CBS; 2026 fora do vNFTot |
| [Tecnospeed, NT 2026.004](https://blog.tecnospeed.com.br/?p=35098) | fornecedor | trecho | chave alfanumérica |
| [Actana, CNPJ](https://actana.com.br/blog/cnpj-alfanumerico) | fornecedor | trecho | primeira inscrição com letras |
| [Agência Gov, Simples](https://agenciagov.ebc.com.br/noticias/202609/empresas-do-simples-nacional-ja-podem-optar-pelo-recolhimento-de-ibs-e-cbs-fora-do-regime-unificado) | oficial | trecho | opção semestral |
| [Databricks, Volumes e escrita em disco local](https://kb.databricks.com/unity-catalog/trying-to-write-excel-files-to-a-unity-catalog-volume-fails) | oficial | trecho | gravar local e copiar |
| [Buscador NCM, 200003](https://buscadorncm.com.br/cclasstrib/200003) | agregador | trecho | código da cesta básica |
| [Buscador NCM, 200032](https://buscadorncm.com.br/cclasstrib/200032) | agregador | trecho | código de medicamentos |
| [Agência Sebrae](https://agenciasebrae.com.br/economia-e-politica/o-que-os-pequenos-negocios-precisam-saber-sobre-os-novos-impostos-na-nota-fiscal/) | institucional | trecho | Simples dispensado em 2026 |

### Descartadas ou só de contexto

| Fonte | Tipo | Motivo |
|---|---|---|
| [Spedy, valor líquido](https://spedy.com.br/blog/valor-liquido-do-produto-na-nf-e) | fornecedor | descreve a regra da v1.00, revogada pela v1.01 |
| [Rebechi Silva, split](https://rebechisilva.com.br/splitpayment) | escritório | afirma obrigatoriedade em 2028; a RFB, segundo a Barbieri, não confirma |
| [UFU, split e capital de giro](https://repositorio.ufu.br/bitstream/123456789/49255/1/ImpactoSplitPayment.pdf) | acadêmica | impacto financeiro, não muda o contrato |
| [FGV Direito SP](https://direitosp.fgv.br/sites/default/files/arquivos/rafael-leite-cairo_proj_378707.pdf) | acadêmica | desenho do split, não muda o contrato |
| [Migalhas, split e caixa](https://www.migalhas.com.br/depeso/461680/split-payment-e-seus-impactos-no-fluxo-de-caixa) | opinião | idem |
