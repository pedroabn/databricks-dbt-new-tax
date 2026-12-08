{{ config(tags=['manifesto']) }}

with manifesto as (
    select value as json
    from read_files('{{ var("manifest_path") }}', format => 'text', wholeText => true)
),

medido as (
    select 'itens_nota.nf_id' as fk, count(*) as orfaos
    from {{ ref('stg_itens_nota') }} as i
    left anti join {{ ref('stg_notas_fiscais') }} as n on i.nf_id = n.nf_id
    union all
    select 'itens_nota.produto_id', count(*)
    from {{ ref('stg_itens_nota') }} as i
    left anti join {{ ref('stg_produtos') }} as p on i.produto_id = p.produto_id
    union all
    select 'pagamentos.nf_id', count(*)
    from {{ ref('stg_pagamentos') }} as p
    left anti join {{ ref('stg_notas_fiscais') }} as n on p.nf_id = n.nf_id
    union all
    select 'precos.produto_id', count(*)
    from {{ ref('stg_precos') }} as r
    left anti join {{ ref('stg_produtos') }} as p on r.produto_id = p.produto_id
)

select m.fk, m.orfaos, cast(get_json_object(x.json, concat("$.orfaos['", m.fk, "']")) as bigint) as esperado
from medido as m
cross join manifesto as x
where not (m.orfaos <=> coalesce(cast(get_json_object(x.json, concat("$.orfaos['", m.fk, "']")) as bigint), 0))
