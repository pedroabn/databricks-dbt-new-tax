with itens as (
    select * from {{ ref('int_itens_tributados') }}
),

retencoes as (
    select
        cast(date_trunc('month', p.data_pagamento) as date) as competencia,
        sum(p.cbs_retido_cent) as cbs_retido_cent,
        sum(p.ibs_retido_cent) as ibs_retido_cent
    from {{ ref('stg_pagamentos') }} as p
    inner join {{ ref('stg_notas_fiscais') }} as n on p.nf_id = n.nf_id
    where p.split_aplicado and n.tipo = 'saida'
    group by 1
),

mensal as (
    select
        competencia,
        sum(debito_cbs_cent) as debito_cbs_cent,
        sum(debito_ibs_cent) as debito_ibs_cent,
        sum(credito_cbs_cent) as credito_cbs_cent,
        sum(credito_ibs_cent) as credito_ibs_cent,
        sum(credito_glosado_cent) as credito_glosado_cent,
        sum(tributo_legado_cent) filter (where tipo = 'saida') as tributo_legado_saidas_cent
    from itens
    group by 1
),

unido as (
    select
        m.*,
        coalesce(r.cbs_retido_cent, 0) as cbs_retido_split_cent,
        coalesce(r.ibs_retido_cent, 0) as ibs_retido_split_cent,
        (m.credito_cbs_cent + m.credito_ibs_cent)
            - (m.debito_cbs_cent + m.debito_ibs_cent)
            + coalesce(r.cbs_retido_cent, 0) + coalesce(r.ibs_retido_cent, 0) as variacao_saldo_cent
    from mensal as m
    left join retencoes as r on m.competencia = r.competencia
),

acumulado as (
    select
        *,
        sum(variacao_saldo_cent) over (order by competencia rows between unbounded preceding and current row) as soma_prefixo_cent
    from unido
)

select
    competencia,
    debito_cbs_cent,
    debito_ibs_cent,
    credito_cbs_cent,
    credito_ibs_cent,
    credito_glosado_cent,
    cbs_retido_split_cent,
    ibs_retido_split_cent,
    tributo_legado_saidas_cent,
    variacao_saldo_cent,
    soma_prefixo_cent - least(0, min(soma_prefixo_cent) over (order by competencia rows between unbounded preceding and current row)) as saldo_credor_cent
from acumulado
