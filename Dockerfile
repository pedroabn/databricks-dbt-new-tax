FROM astrocrpublic.azurecr.io/runtime:3.4-1

RUN python -m venv dbt_venv && \
    . dbt_venv/bin/activate && \
    pip install --no-cache-dir -r /usr/local/airflow/dbt-requirements.txt && \
    deactivate
