with tributo as (
    select nf_id, sum(cbs_cent) as cbs_cent, sum(ibs_cent) as ibs_cent
    from {{ ref('stg_itens_nota') }}
    group by 1
),

por_parcela as (
    select p.pagamento_id
    from {{ ref('stg_pagamentos') }} as p
    inner join {{ ref('stg_notas_fiscais') }} as n on p.nf_id = n.nf_id
    inner join tributo as t on p.nf_id = t.nf_id
    where p.cbs_retido_cent > {{ half_up('cast(t.cbs_cent as decimal(38, 8)) * p.valor_pago_cent / n.valor_total_cent') }} + 1
       or p.ibs_retido_cent > {{ half_up('cast(t.ibs_cent as decimal(38, 8)) * p.valor_pago_cent / n.valor_total_cent') }} + 1
),

por_nota as (
    select p.nf_id as pagamento_id
    from {{ ref('stg_pagamentos') }} as p
    inner join tributo as t on p.nf_id = t.nf_id
    group by p.nf_id, t.cbs_cent, t.ibs_cent
    having sum(p.cbs_retido_cent) > t.cbs_cent or sum(p.ibs_retido_cent) > t.ibs_cent
)

select * from por_parcela
union all
select * from por_nota
