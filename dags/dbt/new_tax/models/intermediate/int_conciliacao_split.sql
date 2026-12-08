with notas as (
    select
        nf_id,
        competencia,
        max(emitente_regular) as emitente_regular,
        sum(valor_total_item_cent) as valor_total_cent,
        sum(cbs_cent) as cbs_destacado_cent,
        sum(ibs_cent) as ibs_destacado_cent
    from {{ ref('int_itens_tributados') }}
    where tipo = 'saida' and ibs_cbs_no_total
    group by 1, 2
),

pagamentos as (
    select
        nf_id,
        sum(valor_pago_cent) as valor_pago_cent,
        sum(cbs_retido_cent) as cbs_retido_cent,
        sum(ibs_retido_cent) as ibs_retido_cent,
        bool_or(split_aplicado) as algum_split
    from {{ ref('stg_pagamentos') }}
    group by 1
)

select
    n.nf_id,
    n.competencia,
    n.valor_total_cent,
    n.cbs_destacado_cent,
    n.ibs_destacado_cent,
    coalesce(p.valor_pago_cent, 0) as valor_pago_cent,
    coalesce(p.cbs_retido_cent, 0) as cbs_retido_cent,
    coalesce(p.ibs_retido_cent, 0) as ibs_retido_cent,
    n.cbs_destacado_cent + n.ibs_destacado_cent - coalesce(p.cbs_retido_cent, 0) - coalesce(p.ibs_retido_cent, 0) as tributo_a_recolher_cent,
    case
        when p.nf_id is null then 'sem_pagamento'
        when not p.algum_split then 'sem_split'
        when p.cbs_retido_cent + p.ibs_retido_cent > n.cbs_destacado_cent + n.ibs_destacado_cent then 'retencao_excedente'
        when p.cbs_retido_cent + p.ibs_retido_cent = n.cbs_destacado_cent + n.ibs_destacado_cent then 'integral'
        else 'parcial'
    end as status_split
from notas as n
left join pagamentos as p on n.nf_id = p.nf_id
