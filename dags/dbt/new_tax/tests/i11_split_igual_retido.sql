with extinto_split as (
    select
        nf_id,
        sum(case when tributo = 'cbs' and modalidade = 'split' then valor_extinto_cent else 0 end) as cbs_cent,
        sum(case when tributo = 'ibs' and modalidade = 'split' then valor_extinto_cent else 0 end) as ibs_cent
    from {{ ref('stg_extincoes_debito') }}
    group by 1
),

retido as (
    select nf_id, sum(cbs_retido_cent) as cbs_cent, sum(ibs_retido_cent) as ibs_cent
    from {{ ref('stg_pagamentos') }}
    group by 1
)

select n.nf_id
from {{ ref('int_notas_contexto') }} as n
inner join retido as r on n.nf_id = r.nf_id
left join extinto_split as x on n.nf_id = x.nf_id
where n.tipo = 'entrada'
  and n.data_emissao >= date'2027-01-01'
  and (r.cbs_cent <> coalesce(x.cbs_cent, 0) or r.ibs_cent <> coalesce(x.ibs_cent, 0))
