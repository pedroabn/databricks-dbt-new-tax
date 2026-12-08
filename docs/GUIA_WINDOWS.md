# Guia: do zero até o ouro no Databricks (Windows, conda, PowerShell)

O caminho tem três partes: o Databricks guarda os dados, o seu PC roda o dbt e o Airflow, e o GitHub roda o CI/CD. Faça na ordem. Cada passo diz como saber se deu certo.

## Parte 1: instalar as ferramentas (uma vez só)

1. **Ligue a virtualização na BIOS.** O Docker e o Astro dependem dela. Para ver se já está ligada, abra o Gerenciador de Tarefas, vá na aba *Desempenho → CPU* e procure "Virtualização: Habilitado". Se estiver desabilitada, reinicie o PC, entre na BIOS (geralmente com F2, F10 ou Del) e ative **Intel VT-x** ou **AMD SVM**. Sem isso, as Partes 1 a 3 funcionam, mas a Parte 4 (Airflow) não.
2. Instale o **Git**, o **Miniconda** e o **Docker Desktop**. No Docker Desktop, deixe ligado o backend WSL 2. Reinicie o PC depois.
3. No PowerShell, instale o Astro CLI:
   ```powershell
   winget install -e --id Astronomer.Astro
   ```
   Feche e abra o PowerShell de novo. Para conferir, `astro version` precisa mostrar a versão.
4. Clone o repositório:
   ```powershell
   cd $HOME\Documents
   git clone https://github.com/pedroabn/databricks-dbt-new-tax.git
   cd databricks-dbt-new-tax
   ```
5. Crie o ambiente conda com o dbt:
   ```powershell
   conda create -n newtax python=3.12 -y
   conda activate newtax
   pip install -r dbt-requirements.txt
   ```
   Para conferir, `dbt --version` precisa mostrar `databricks: 1.13.1`.

## Parte 2: preparar o Databricks

6. **Conexão.** Em *SQL Warehouses*, abra o warehouse e, na aba *Connection details*, copie o **Server hostname** e o **HTTP path**.
7. **Token.** Em *Settings → Developer → Access tokens*, gere um token do tipo *Other APIs* com os scopes `sql`, `unity-catalog` e `files`. Copie o token na hora: ele não aparece de novo.
8. **Catálogo e Volume.** No *SQL Editor*, rode:
   ```sql
   CREATE CATALOG IF NOT EXISTS new_tax;
   CREATE SCHEMA IF NOT EXISTS new_tax.landing;
   CREATE VOLUME IF NOT EXISTS new_tax.landing.raw;
   ```
9. **Gerar o mock com ~2M de linhas.** No notebook onde você já rodou o gerador, rode o mesmo comando trocando a escala para `0.175` e adicionando `--sobrescrever`. Antes, limpe a saída de teste da escala 0.01:
   ```bash
   %sh
   rm -rf /Volumes/new_tax/landing/raw/*
   cd /Workspace/Users/<seu-email>/new-tax
   python gerar.py --escala 0.175 --saida /tmp/mock --copiar-para /Volumes/new_tax/landing/raw --sobrescrever --debug
   ```
   O manifesto impresso no fim deve somar cerca de 2M de linhas. Em *Catalog → new_tax → landing → raw* aparecem 7 pastas de entidades e uma `_manifest`.

## Parte 3: rodar o dbt pela primeira vez no seu PC

10. **Arquivo `.env`.** Crie e abra o arquivo:
   ```powershell
   Copy-Item .env.example .env
   notepad .env
   ```
   Preencha `DATABRICKS_HOST` (sem `https://`), `DATABRICKS_HTTP_PATH` e `DATABRICKS_TOKEN`. Salve.
11. **Carregar o `.env` no PowerShell.** Esse passo precisa ser repetido toda vez que você abrir um terminal novo:
    ```powershell
    Get-Content .env | Where-Object { $_ -match '^\s*[^#].*=' } | ForEach-Object {
        $nome, $valor = $_ -split '=', 2
        Set-Item -Path "Env:$($nome.Trim())" -Value $valor.Trim()
    }
    ```
12. **Testar a conexão:**
    ```powershell
    cd dags\dbt\new_tax
    $env:DBT_PROFILES_DIR = "."
    $env:DBT_TARGET = "dev"
    dbt deps
    dbt debug
    ```
    A saída precisa terminar com `All checks passed!`. Se der erro 401 ou 403, o problema está no token ou nos scopes.
13. **Ensaio com dois meses de dados**, no seu schema de desenvolvimento (`dev_pedro_*`):
    ```powershell
    dbt run-operation ingest_bronze_all --args "{pattern: 'dt=2026-0[1-2]-01/*.json*'}"
    dbt build --exclude tag:manifesto
    ```
    O `dbt build` lista cada modelo e cada teste. No fim, o ideal é `ERROR=0`. Avisos (`WARN`) de órfãos são esperados, porque os órfãos foram colocados no mock de propósito.

## Parte 4: rodar a "produção" pelo Airflow

14. Volte para a raiz do repositório e suba o Airflow (o Docker Desktop precisa estar aberto):
    ```powershell
    cd ..\..\..
    astro dev start
    ```
    A primeira vez demora alguns minutos. Quando terminar, abra http://localhost:8080.
15. Ative a DAG `new_tax_medalhao` e clique em *Trigger*. A DAG roda nesta ordem:
    - `bronze.copy_into_*`: COPY INTO dos 7 JSON;
    - `source_freshness`;
    - `dbt_prata_ouro`: bronze tipado, prata e ouro, com os testes depois de cada modelo.

    Uma task verde é sucesso. Se uma ficar vermelha, clique nela e abra *Logs*.
16. **Ver o ouro.** No SQL Editor do Databricks:
    ```sql
    SELECT * FROM new_tax.gold.fct_apuracao_mensal ORDER BY competencia;
    SELECT status_credito, count(*) FROM new_tax.gold.fct_credito_entrada GROUP BY 1;
    SELECT * FROM new_tax.gold.mart_recebimentos_mensais ORDER BY 1;
    SELECT * FROM new_tax.gold.mart_preco_final_projetado WHERE uf = 'PE' LIMIT 50;
    ```
    Os testes `manifesto_contagens` e `manifesto_orfaos` comparam o que entrou com o manifesto do gerador. Se os dois passaram, nenhum registro se perdeu no caminho.

## Parte 5: CI/CD no GitHub (uma vez só)

17. No GitHub, vá em *Settings → Secrets and variables → Actions → New repository secret* e crie `DATABRICKS_HOST`, `DATABRICKS_HTTP_PATH` e `DATABRICKS_TOKEN`, com os mesmos valores do `.env`.
18. Em *Settings → Pages → Source*, escolha **GitHub Actions**. Depois, em *Actions → cd → Run workflow*, rode o workflow. O dbt docs vai ficar publicado no endereço do Pages.

## Como trabalhar a partir daqui (o fluxo do vídeo)

```powershell
git checkout main
git pull
git checkout -b feat/minha-mudanca
# edite, rode dbt build no dev
git add .
git commit -m "feat: minha mudança"
git push -u origin feat/minha-mudanca
```

Depois do push:
- Abra o PR no GitHub. O CI roda o pytest da DAG e o `dbt build` num schema `ci_pr_N`.
- Com o CI verde, faça o merge.
- Para atualizar a produção: `git checkout main`, `git pull` e `astro dev restart`.

## Se precisar recomeçar do zero

```sql
DROP SCHEMA IF EXISTS new_tax.bronze CASCADE;
DROP SCHEMA IF EXISTS new_tax.silver CASCADE;
DROP SCHEMA IF EXISTS new_tax.gold CASCADE;
```

Depois, dispare a DAG de novo. O COPY INTO só carrega arquivos que ainda não foram carregados. Por isso, quando você regenera o mock, também precisa apagar o bronze.

## Cuidados com a quota do Free Edition

- Rode a carga completa uma vez por dia, no máximo.
- Para iterar no dbt, use o target `dev` com dois meses de dados (passo 13).
- Se a quota estourar, o compute para até o dia seguinte. Nenhum dado é perdido.
