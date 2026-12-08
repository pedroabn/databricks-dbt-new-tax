{% macro drop_ci_schemas() %}
    {% if target.name != 'ci' %}
        {{ exceptions.raise_compiler_error("drop_ci_schemas só roda no target ci") }}
    {% endif %}
    {% for sufixo in ['', '_bronze', '_silver', '_gold'] %}
        {% do run_query("drop schema if exists " ~ target.catalog ~ "." ~ target.schema ~ sufixo ~ " cascade") %}
        {% do log("Removido " ~ target.schema ~ sufixo, info=true) %}
    {% endfor %}
{% endmacro %}
