with notas as (
    select
        nf_id,
        competencia,
        sum(valor_liquido_cent) as valor_liquido_cent,
        sum(cbs_cent + ibs_cent) as tributo_destacado_cent
    from {{ ref('int_itens_tributados') }}
    where tipo = 'saida'
    group by 1, 2
),

pagamentos as (
    select
        nf_id,
        sum(valor_pago_cent) as valor_pago_cent,
        sum(cbs_retido_cent + ibs_retido_cent) as tributo_retido_cent,
        bool_or(split_aplicado) as algum_split
    from {{ ref('stg_pagamentos') }}
    group by 1
)

select
    n.nf_id,
    n.competencia,
    n.valor_liquido_cent,
    n.tributo_destacado_cent,
    coalesce(p.valor_pago_cent, 0) as valor_pago_cent,
    coalesce(p.tributo_retido_cent, 0) as tributo_retido_cent,
    n.tributo_destacado_cent - coalesce(p.tributo_retido_cent, 0) as tributo_pendente_cent,
    case
        when p.nf_id is null then 'sem_pagamento'
        when not p.algum_split then 'sem_split'
        when p.tributo_retido_cent > n.tributo_destacado_cent then 'retencao_excedente'
        when p.tributo_retido_cent = n.tributo_destacado_cent then 'integral'
        else 'parcial'
    end as status_split
from notas as n
left join pagamentos as p on n.nf_id = p.nf_id
