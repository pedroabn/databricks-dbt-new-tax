{{ config(tags=['manifesto']) }}

{% set chaves = {
    "produtos": "produto_id",
    "participantes": "participante_id",
    "precos": "produto_id, uf, vigencia_inicio",
    "notas_fiscais": "nf_id",
    "itens_nota": "item_id",
    "pagamentos": "pagamento_id",
    "extincoes_debito": "extincao_id"
} %}

with manifesto as (
    select value as json
    from read_files('{{ var("manifest_path") }}', format => 'text', wholeText => true)
),

medido as (
    {% for entidade in var('entidades') %}
    select
        '{{ entidade }}' as entidade,
        count(*) as linhas,
        count(distinct _event_id) as eventos,
        count(*) - count(distinct _event_id) as duplicatas,
        count(distinct _event_id) - (select count(*) from (select distinct {{ chaves[entidade] }} from {{ ref('brz_' ~ entidade) }})) as versoes
    from {{ ref('brz_' ~ entidade) }}
    {% if not loop.last %}union all{% endif %}
    {% endfor %}
),

esperado as (
    {% for entidade in var('entidades') %}
    select
        '{{ entidade }}' as entidade,
        cast(get_json_object(json, '$.entidades.{{ entidade }}.linhas') as bigint) as linhas,
        cast(get_json_object(json, '$.entidades.{{ entidade }}.eventos') as bigint) as eventos,
        cast(get_json_object(json, '$.entidades.{{ entidade }}.duplicatas') as bigint) as duplicatas,
        cast(get_json_object(json, '$.entidades.{{ entidade }}.versoes') as bigint) as versoes
    from manifesto
    {% if not loop.last %}union all{% endif %}
    {% endfor %}
)

select m.entidade, m.linhas, e.linhas as linhas_esperadas, m.eventos, e.eventos as eventos_esperados,
       m.duplicatas, e.duplicatas as duplicatas_esperadas, m.versoes, e.versoes as versoes_esperadas
from medido as m
full outer join esperado as e on m.entidade = e.entidade
where not (m.linhas <=> e.linhas and m.eventos <=> e.eventos and m.duplicatas <=> e.duplicatas and m.versoes <=> e.versoes)
