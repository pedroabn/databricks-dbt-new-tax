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
Volume UC  /Volumes/new_tax/landing/raw/<entidade>/dt=YYYY-MM-DD/*.json
   │  COPY INTO (idempotente por arquivo, macro ingest_bronze)
   ▼
bronze   Delta, schema inferido + _arquivo_origem, _ingerido_em
   │  dbt staging (tipagem, dedupe por _event_id, structs achatados)
   ▼
silver   stg_* (incremental merge nos fatos grandes) + int_* (regras tributárias)
   │  dbt marts
   ▼
gold     dim_*, fct_*, mart_*
```

| camada | modelos |
|---|---|
| staging | `stg_produtos`, `stg_participantes`, `stg_precos`, `stg_notas_fiscais`, `stg_itens_nota`, `stg_pagamentos` |
| intermediate | `int_itens_tributados`, `int_apuracao_mensal`, `int_preco_vigente`, `int_carga_legado_produto`, `int_conciliacao_split` |
| marts | `dim_produto`, `dim_participante`, `dim_calendario`, `fct_itens_nota`, `fct_pagamentos`, `fct_apuracao_mensal`, `mart_recebimentos_mensais`, `mart_preco_final_projetado` |
| seeds | `aliquotas_transicao`, `reducoes_regime`, `ufs` |

Schemas por target: em `prod` são `bronze`, `silver`, `gold`; em `dev`/`ci` recebem prefixo (`dev_pedro_silver`, `ci_pr_12_gold`).

O contrato dos JSON de entrada está em [docs/contrato_mock_json.md](docs/contrato_mock_json.md).

## Setup

1. Databricks Free Edition: crie um SQL warehouse (2X-Small), um PAT e o catálogo `new_tax`.
2. `cp .env.example .env` e preencha host, http path e token.
3. `astro dev start` sobe o Airflow em http://localhost:8080.
4. Primeira vez: `astro dev bash` e, dentro de `dags/dbt/new_tax`, rode `../../../dbt_venv/bin/dbt run-operation setup_landing` para criar o schema `landing` e o Volume `raw`.
5. Suba os JSON do mock no Volume e dispare a DAG `new_tax_medalhao`.

Desenvolvimento local sem Airflow:

```bash
pip install -r dbt-requirements.txt
cd dags/dbt/new_tax
export DBT_PROFILES_DIR=. DBT_TARGET=dev
dbt deps && dbt run-operation ingest_bronze_all && dbt build
```

## CI/CD

Mesmo fluxo do vídeo: **uma branch por feature, PR, merge na main, produção só lê a main**.

| quando | o quê |
|---|---|
| PR para `main` | `astro dev pytest` (integridade da DAG) e `dbt build` no schema `ci_pr_<n>` com uma amostra (`dt=2026-01-0[1-3]`), depois os schemas do PR são apagados |
| merge na `main` | `dbt docs generate --static` publicado no GitHub Pages |
| produção | Airflow local rodando a partir da `main` (`git pull && astro dev restart`), agendado diariamente às 06:00 |

Secrets do repositório: `DATABRICKS_HOST`, `DATABRICKS_HTTP_PATH`, `DATABRICKS_TOKEN`. Ative o Pages em *Settings → Pages → Source: GitHub Actions*.

## Limites do Free Edition

Só serverless, um SQL warehouse 2X-Small e quota diária de uso: se estourar, o compute para até o dia seguinte. Por isso o CI roda sobre amostra e os fatos grandes são incrementais.

## Fora do escopo (por ora)

- Semantic Layer do vídeo (`dbt sl` exige dbt Cloud).
- Alíquotas de 2027 em diante são estimativas de referência; ver `seeds/aliquotas_transicao.csv`.
