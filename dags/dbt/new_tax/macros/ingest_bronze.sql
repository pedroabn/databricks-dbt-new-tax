{% macro setup_landing() %}
    {% do run_query("create schema if not exists " ~ target.catalog ~ ".landing") %}
    {% do run_query("create volume if not exists " ~ target.catalog ~ ".landing.raw") %}
    {% do log("Volume pronto: " ~ var('landing_volume') ~ "/<entidade>/dt=YYYY-MM-01/", info=true) %}
{% endmacro %}

{% macro raw_table(entidade) -%}
    {{ target.catalog }}.{{ bronze_schema() }}.{{ entidade }}_raw
{%- endmacro %}

{% macro ingest_bronze(entidade, pattern=none) %}
    {% if entidade not in var('entidades') %}
        {{ exceptions.raise_compiler_error("Entidade desconhecida: " ~ entidade) }}
    {% endif %}
    {% set tabela = raw_table(entidade) %}
    {% set origem = var('landing_volume') ~ "/" ~ entidade %}
    {% set padrao = pattern or var('ingest_pattern') %}
    {% do run_query("create schema if not exists " ~ target.catalog ~ "." ~ bronze_schema()) %}
    {% set ddl %}
        create table if not exists {{ tabela }} (
            _json string,
            _arquivo_origem string,
            _arquivo_modificado_em timestamp,
            _ingerido_em timestamp
        )
    {% endset %}
    {% do run_query(ddl) %}
    {% set copy_sql %}
        copy into {{ tabela }}
        from (
            select
                value as _json,
                _metadata.file_path as _arquivo_origem,
                _metadata.file_modification_time as _arquivo_modificado_em,
                current_timestamp() as _ingerido_em
            from '{{ origem }}'
        )
        fileformat = text
        pattern = '{{ padrao }}'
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
