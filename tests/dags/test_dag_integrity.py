import os

import pytest
from airflow.models import DagBag

DAGS_FOLDER = os.path.join(os.path.dirname(__file__), "..", "..", "dags")
DAG_ID = "new_tax_medalhao"
EXPECTED_TAGS = {"dbt", "databricks"}


@pytest.fixture(scope="module")
def dagbag():
    return DagBag(dag_folder=DAGS_FOLDER, include_examples=False)


def test_sem_erros_de_import(dagbag):
    assert dagbag.import_errors == {}


def test_dag_existe(dagbag):
    assert DAG_ID in dagbag.dags


def test_tags_e_retries(dagbag):
    dag = dagbag.dags[DAG_ID]
    assert EXPECTED_TAGS.issubset(set(dag.tags))
    assert dag.default_args.get("retries", 0) >= 1


def test_bronze_antes_da_transformacao(dagbag):
    dag = dagbag.dags[DAG_ID]
    copy_tasks = [t for t in dag.tasks if t.task_id.startswith("bronze.copy_into_")]
    assert len(copy_tasks) == 6
    assert all("source_freshness" in t.downstream_task_ids for t in copy_tasks)
