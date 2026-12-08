{% macro cents_to_brl(coluna, escala=2) -%}
    round(cast({{ coluna }} as decimal(20, 4)) / 100, {{ escala }})
{%- endmacro %}

{% macro dedupe(relacao, chave, ordem='_emitted_at desc, _ingerido_em desc') -%}
    select *
    from (
        select *
        from {{ relacao }}
        qualify row_number() over (partition by _event_id order by _ingerido_em) = 1
    )
    qualify row_number() over (partition by {{ chave }} order by {{ ordem }}) = 1
{%- endmacro %}

{% macro pct(coluna) -%}
    (cast({{ coluna }} as decimal(20, 8)) / 100)
{%- endmacro %}

{% macro half_up(expressao) -%}
    cast(round(cast({{ expressao }} as decimal(38, 8)), 0) as bigint)
{%- endmacro %}

{% macro safe_div(numerador, denominador) -%}
    case when coalesce({{ denominador }}, 0) = 0 then null else {{ numerador }} / {{ denominador }} end
{%- endmacro %}

{% macro metodos_pagamento() -%}
    {{ return(['pix_estatico', 'pix_dinamico', 'boleto', 'cartao', 'ted']) }}
{%- endmacro %}

{% macro data_local(coluna) -%}
    cast(from_utc_timestamp({{ coluna }}, '{{ var("fuso_horario") }}') as date)
{%- endmacro %}
