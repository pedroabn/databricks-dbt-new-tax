{% macro cents_to_brl(coluna, escala=2) -%}
    round(cast({{ coluna }} as decimal(20, 4)) / 100, {{ escala }})
{%- endmacro %}

{% macro dedupe(relacao, chave, ordem='_emitted_at desc, _ingerido_em desc') -%}
    select *
    from {{ relacao }}
    qualify row_number() over (partition by {{ chave }} order by {{ ordem }}) = 1
{%- endmacro %}

{% macro safe_div(numerador, denominador) -%}
    case when coalesce({{ denominador }}, 0) = 0 then null else {{ numerador }} / {{ denominador }} end
{%- endmacro %}

{% macro metodos_pagamento() -%}
    {{ return(['pix', 'boleto', 'cartao', 'ted']) }}
{%- endmacro %}
