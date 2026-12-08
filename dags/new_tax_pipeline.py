import logging
import os
from datetime import datetime, timedelta
from pathlib import Path

from airflow.sdk import DAG, TaskGroup
from cosmos import DbtTaskGroup, ExecutionConfig, ProfileConfig, ProjectConfig, RenderConfig
from cosmos.constants import InvocationMode, TestBehavior
from cosmos.operators.local import DbtRunOperationLocalOperator, DbtSourceLocalOperator

DAG_ID = "new_tax_medalhao"
SCHEDULE = "0 6 * * *"
START_DATE = datetime(2026, 12, 1)
DBT_PROJECT_DIR = Path(__file__).parent / "dbt" / "new_tax"
DBT_EXECUTABLE = Path(os.getenv("AIRFLOW_HOME", "/usr/local/airflow")) / "dbt_venv" / "bin" / "dbt"
DBT_PROFILE = "new_tax"
DBT_TARGET = os.getenv("DBT_TARGET", "prod")
ENTIDADES = (
    "produtos",
    "participantes",
    "precos",
    "notas_fiscais",
    "itens_nota",
    "pagamentos",
    "extincoes_debito",
)
DEFAULT_ARGS = {"owner": "pedroabn", "retries": 1, "retry_delay": timedelta(minutes=5)}
DEBUG_DAG = os.getenv("DEBUG_DAG", "false").lower() == "true"

log = logging.getLogger(__name__)

profile_config = ProfileConfig(
    profile_name=DBT_PROFILE,
    target_name=DBT_TARGET,
    profiles_yml_filepath=DBT_PROJECT_DIR / "profiles.yml",
)
execution_config = ExecutionConfig(
    dbt_executable_path=str(DBT_EXECUTABLE),
    invocation_mode=InvocationMode.SUBPROCESS,
)
dbt_kwargs = {
    "project_dir": str(DBT_PROJECT_DIR),
    "profile_config": profile_config,
    "dbt_executable_path": str(DBT_EXECUTABLE),
    "install_deps": True,
    "invocation_mode": InvocationMode.SUBPROCESS,
}

if DEBUG_DAG:
    log.info("dbt=%s target=%s projeto=%s", DBT_EXECUTABLE, DBT_TARGET, DBT_PROJECT_DIR)

with DAG(
    dag_id=DAG_ID,
    schedule=SCHEDULE,
    start_date=START_DATE,
    catchup=False,
    max_active_runs=1,
    default_args=DEFAULT_ARGS,
    tags=["dbt", "databricks", "reforma-tributaria"],
    doc_md="JSON do Volume landing.raw -> bronze raw (COPY INTO) -> bronze tipado -> prata -> ouro via dbt/Cosmos.",
) as dag:
    with TaskGroup(group_id="bronze") as bronze:
        for entidade in ENTIDADES:
            DbtRunOperationLocalOperator(
                task_id=f"copy_into_{entidade}",
                macro_name="ingest_bronze",
                args={"entidade": entidade},
                **dbt_kwargs,
            )

    freshness = DbtSourceLocalOperator(task_id="source_freshness", **dbt_kwargs)

    transformacao = DbtTaskGroup(
        group_id="dbt_prata_ouro",
        project_config=ProjectConfig(DBT_PROJECT_DIR, install_dbt_deps=True),
        profile_config=profile_config,
        execution_config=execution_config,
        render_config=RenderConfig(
            test_behavior=TestBehavior.AFTER_EACH,
            should_detach_multiple_parents_tests=True,
            dbt_executable_path=str(DBT_EXECUTABLE),
            invocation_mode=InvocationMode.SUBPROCESS,
        ),
    )

    bronze >> freshness >> transformacao
