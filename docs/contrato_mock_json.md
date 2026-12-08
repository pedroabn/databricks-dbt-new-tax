# Contrato do mock JSON (SUPOSIÇÃO, a validar com a conversa que gera os dados)

Destino: Volume do Unity Catalog `/Volumes/new_tax/landing/raw/<entidade>/dt=YYYY-MM-DD/*.json`
Formato: JSON Lines (um objeto por linha), UTF-8, arquivos de 50–200 MB, opcional `.json.gz`.
Datas em ISO 8601 (`2027-03-15` / `2027-03-15T14:02:11-03:00`). Valores monetários em centavos (inteiro) para evitar float.
Toda linha carrega `_event_id` (uuid) e `_emitted_at` (timestamp) para deduplicação.

## Volumetria alvo (~10,5M linhas)
| entidade | linhas | papel |
|---|---|---|
| produtos | 5k | dimensão |
| participantes | 20k | dimensão (fornecedores e clientes) |
| precos | 500k | histórico SCD de preços |
| notas_fiscais | 1,5M | cabeçalho de NF-e entrada/saída |
| itens_nota | 6M | itens com tributos legado + novos |
| pagamentos | 2,5M | liquidação com split payment |

## produtos
`produto_id` str, `sku` str, `descricao` str, `ncm` str(8), `categoria` str, `unidade` str, `regime_especifico` str|null (ex: `cesta_basica`, `saude`, `reducao_60`), `ativo` bool, `atualizado_em` ts

## participantes
`participante_id` str, `tipo` enum(`fornecedor`,`cliente`), `cnpj` str(14), `razao_social` str, `uf` str(2), `municipio_ibge` str(7), `regime_tributario` enum(`simples`,`presumido`,`real`), `optante_ibs_cbs_regular` bool, `atualizado_em` ts

## precos
`preco_id` str, `produto_id` str, `uf` str(2), `custo_aquisicao_cent` int, `preco_venda_cent` int, `vigencia_inicio` date, `vigencia_fim` date|null, `motivo` enum(`reajuste`,`repasse_tributario`,`promocao`)

## notas_fiscais
`nf_id` str, `chave_acesso` str(44), `tipo` enum(`entrada`,`saida`), `emitente_id` str, `destinatario_id` str, `uf_origem` str(2), `uf_destino` str(2), `cfop` str(4), `data_emissao` ts, `valor_total_cent` int, `status` enum(`autorizada`,`cancelada`,`denegada`)

## itens_nota
`item_id` str, `nf_id` str, `n_item` int, `produto_id` str, `quantidade` decimal(18,4), `valor_unitario_cent` int, `valor_bruto_cent` int, `desconto_cent` int,
`tributos_legado`: { `icms_aliq` dec, `icms_cent` int, `icms_st_cent` int, `pis_cent` int, `cofins_cent` int, `ipi_cent` int },
`tributos_novos`: { `cbs_aliq` dec, `cbs_cent` int, `ibs_uf_aliq` dec, `ibs_mun_aliq` dec, `ibs_cent` int, `is_cent` int, `reducao_aliq_pct` dec|null, `cst_ibs_cbs` str, `cclass_trib` str }

## pagamentos
`pagamento_id` str, `nf_id` str, `metodo` enum(`pix`,`boleto`,`cartao`,`ted`), `valor_pago_cent` int, `data_pagamento` ts,
`split_payment`: { `aplicado` bool, `cbs_retido_cent` int, `ibs_retido_cent` int, `data_repasse` date|null, `modalidade` enum(`inteligente`,`simplificado`,`superinteligente`)|null },
`parcela` int, `total_parcelas` int

## Regras que o mock deve respeitar (para os testes de qualidade fazerem sentido)
1. Período 2026-01 a 2028-12 para cobrir a transição (2026 teste CBS/IBS, 2027 CBS cheia, 2028 ainda ICMS).
2. Soma de `itens_nota.valor_bruto_cent - desconto_cent` por `nf_id` = `notas_fiscais.valor_total_cent`.
3. `pagamentos.valor_pago_cent` somado por `nf_id` ≤ `valor_total_cent`.
4. ~1% de duplicatas por `_event_id` e ~0,5% de registros com chave estrangeira órfã, de propósito, para exercitar os testes.
5. Notas de entrada geram crédito de CBS/IBS; saídas geram débito. Parte dos fornecedores no Simples para gerar crédito parcial.
