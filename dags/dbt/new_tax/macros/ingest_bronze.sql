{% macro setup_landing() %}
    {% do run_query("create schema if not exists " ~ target.catalog ~ ".landing") %}
    {% do run_query("create volume if not exists " ~ target.catalog ~ ".landing.raw") %}
    {% for entidade in var('entidades') %}
        {% do log("Crie a pasta " ~ var('landing_volume') ~ "/" ~ entidade ~ "/dt=YYYY-MM-DD/", info=true) %}
    {% endfor %}
{% endmacro %}

{% macro ingest_bronze(entidade, pattern=none) %}
    {% if entidade not in var('entidades') %}
        {{ exceptions.raise_compiler_error("Entidade desconhecida: " ~ entidade) }}
    {% endif %}
    {% set schema = bronze_schema() %}
    {% set tabela = target.catalog ~ "." ~ schema ~ "." ~ entidade %}
    {% set origem = var('landing_volume') ~ "/" ~ entidade %}
    {% set padrao = pattern or var('ingest_pattern') %}
    {% do run_query("create schema if not exists " ~ target.catalog ~ "." ~ schema) %}
    {% do run_query("create table if not exists " ~ tabela) %}
    {% set copy_sql %}
        copy into {{ tabela }}
        from (
            select
                *,
                _metadata.file_path as _arquivo_origem,
                _metadata.file_modification_time as _arquivo_modificado_em,
                current_timestamp() as _ingerido_em
            from '{{ origem }}'
        )
        fileformat = json
        pattern = '{{ padrao }}'
        format_options ('inferSchema' = 'true', 'mergeSchema' = 'true', 'multiLine' = 'false')
        copy_options ('mergeSchema' = 'true')
    {% endset %}
    {% set resultado = run_query(copy_sql) %}
    {% if resultado and resultado.rows | length > 0 %}
        {% do log(entidade ~ " -> " ~ resultado.rows[0] | list, info=true) %}
    {% endif %}
{% endmacro %}

{% macro ingest_bronze_all(pattern=none) %}
    {% for entidade in var('entidades') %}
        {% do ingest_bronze(entidade, pattern) %}
    {% endfor %}
{% endmacro %}
