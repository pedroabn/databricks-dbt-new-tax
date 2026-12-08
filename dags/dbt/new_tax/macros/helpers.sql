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
    case when coalesce(({{ denominador }}), 0) = 0 then null else ({{ numerador }}) / ({{ denominador }}) end
{%- endmacro %}

{% macro metodos_pagamento() -%}
    {{ return(['pix_estatico', 'pix_dinamico', 'boleto', 'cartao', 'ted']) }}
{%- endmacro %}

{#
    Data civil do evento no fuso do contrato (offset fixo -03:00, docs/CONTRATO.md secao 1).

    O JSON traz o offset e o from_json guarda o instante; a sessao do warehouse e Etc/UTC,
    entao "cast(ts as date)" empurra todo evento das 21:00 em diante para o dia seguinte.
    Isso deslocava dia, competencia e ano de ~7% das notas e ~19% dos pagamentos, e quebrava
    a I1 na virada de 2027 (90 itens de 2026-12-31 caiam em 2027-01-01, onde o teste passa a
    exigir IBS/CBS/IS no total) e a I7 no split (2.968 pagamentos, entre eles repasse "antes" do pagamento).

    convert_timezone recebe um TIMESTAMP, que ja e um instante, logo o resultado nao depende
    do fuso da sessao. Offset fixo em vez de America/Sao_Paulo: e o que o contrato fixa, e nao
    reintroduz horario de verao se a zona voltar a ter.
#}
{% macro data_fiscal(coluna) -%}
    cast(convert_timezone('-03:00', {{ coluna }}) as date)
{%- endmacro %}
