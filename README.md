# databricks-dbt-new-tax

Projeto aberto de analytics engineering: pipeline medalhão em **Databricks Free Edition** (Unity Catalog), transformado com **dbt** e orquestrado por **Airflow (Astro CLI + Cosmos)**, sobre o caso de uma empresa ajustando sua supply chain à **reforma tributária** (CBS/IBS, transição do ICMS até 2033 e split payment).

Inspirado no primeiro projeto do curso [Real End-to-End dbt Project on Databricks + GitHub](https://www.youtube.com/watch?v=wkPWU3uwYKg). O vídeo usa o dbt Cloud; aqui o dbt Core roda dentro do Airflow.

## Pergunta de negócio

Com o split payment retendo CBS/IBS na liquidação e o crédito amplo da não cumulatividade, a empresa precisa:

1. Registrar preços e projetar o **preço final** de cada produto ano a ano da transição, sem embutir tributo sobre tributo.
2. Apurar mensalmente débito, crédito e retenção, detectando **acúmulo de saldo credor**.
3. Conciliar o tributo destacado em nota com o que foi **retido no split payment**.

## Arquitetura

```
Volume UC  /Volumes/new_tax/landing/raw/<entidade>/dt=YYYY-MM-01/*.json[.gz]
   │  COPY INTO FILEFORMAT TEXT (idempotente por arquivo, macro ingest_bronze)
   ▼
bronze   <entidade>_raw: uma linha JSON por registro, sem inferência
   │  dbt brz_* (from_json com o schema explícito do contrato, incremental append)
   ▼
bronze   <entidade>: tipado (DECIMAL nas alíquotas), ainda com duplicatas e versões
   │  dbt staging (dedupe por _event_id entre lotes, última versão por chave, SCD de participantes)
   ▼
silver   stg_* (incremental merge nos fatos grandes) + int_* (contexto da nota, crédito, apuração, split)
   │  dbt marts
   ▼
gold     dim_*, fct_*, mart_*
```

| camada | modelos |
|---|---|
| bronze | `brz_produtos`, `brz_participantes`, `brz_precos`, `brz_notas_fiscais`, `brz_itens_nota`, `brz_pagamentos`, `brz_extincoes_debito` |
| staging | `stg_*` das 7 entidades |
| intermediate | `int_notas_contexto`, `int_itens_tributados`, `int_credito_entrada`, `int_apuracao_mensal`, `int_preco_vigente`, `int_carga_legado_produto`, `int_conciliacao_split` |
| marts | `dim_produto`, `dim_participante` (SCD2), `dim_calendario`, `fct_itens_nota`, `fct_pagamentos`, `fct_credito_entrada`, `fct_apuracao_mensal`, `mart_recebimentos_mensais`, `mart_preco_final_projetado` |
| seeds | `aliquotas_vigencia` (pontos percentuais por vigência), `beneficios_ibs_cbs`, `ufs` |

Testes: invariantes I1 a I11 do contrato em `tests/`, e `manifesto_contagens`/`manifesto_orfaos` (tag `manifesto`) comparam linhas, eventos, duplicatas, versões e órfãos com `raw/_manifest/manifest.json`.

Schemas por target: em `prod` são `bronze`, `silver`, `gold`; em `dev`/`ci` recebem prefixo (`dev_pedro_silver`, `ci_pr_12_gold`).

O contrato dos JSON de entrada (v2.1) está em [docs/CONTRATO.md](docs/CONTRATO.md). Volume usado no projeto: ~2M linhas (gerador com `--escala 0.175`), para caber na quota do Free Edition.

## Setup

Passo a passo completo (Windows, conda e PowerShell): [docs/GUIA_WINDOWS.md](docs/GUIA_WINDOWS.md).

## CI/CD

Mesmo fluxo do vídeo: **uma branch por feature, PR, merge na main, produção só lê a main**.

| quando | o quê |
|---|---|
| PR para `main` | `astro dev pytest` (integridade da DAG) e `dbt build --exclude tag:manifesto` no schema `ci_pr_<n>` com os lotes `dt=2026-01-01` e `dt=2026-02-01`, depois os schemas do PR são apagados |
| merge na `main` | `dbt docs generate --static` publicado no GitHub Pages |
| produção | Airflow local rodando a partir da `main` (`git pull && astro dev restart`), agendado diariamente às 06:00 |

Secrets do repositório: `DATABRICKS_HOST`, `DATABRICKS_HTTP_PATH`, `DATABRICKS_TOKEN`. Ative o Pages em *Settings → Pages → Source: GitHub Actions*.

## Limites do Free Edition

Só serverless, um SQL warehouse 2X-Small e quota diária de uso: se estourar, o compute para até o dia seguinte. Por isso o mock fica em ~2M linhas, o CI roda sobre dois lotes e os fatos grandes são incrementais.

## Fora do escopo (por ora)

- Semantic Layer do vídeo (`dbt sl` exige dbt Cloud).
- A CBS de 2027 (11,2) ainda não foi fixada e 2029+ é projeção; ver `seeds/aliquotas_vigencia.csv` (coluna `oficial`).
