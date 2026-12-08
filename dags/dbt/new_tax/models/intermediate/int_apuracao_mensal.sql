with debitos as (
    select
        competencia,
        sum(debito_cbs_cent) as debito_cbs_cent,
        sum(debito_ibs_cent) as debito_ibs_cent,
        sum(tributo_legado_cent) as tributo_legado_saidas_cent
    from {{ ref('int_itens_tributados') }}
    where tipo = 'saida'
    group by 1
),

creditos as (
    select
        x.competencia_extincao as competencia,
        sum(case when x.tributo = 'cbs' then x.valor_extinto_cent else 0 end) as credito_cbs_apropriado_cent,
        sum(case when x.tributo = 'ibs' then x.valor_extinto_cent else 0 end) as credito_ibs_apropriado_cent
    from {{ ref('stg_extincoes_debito') }} as x
    inner join {{ ref('int_notas_contexto') }} as n on x.nf_id = n.nf_id
    where n.tipo = 'entrada' and n.status = 'autorizada'
    group by 1
),

retencoes as (
    select
        cast(date_trunc('month', p.data_pagamento) as date) as competencia,
        sum(p.cbs_retido_cent) as cbs_retido_split_cent,
        sum(p.ibs_retido_cent) as ibs_retido_split_cent
    from {{ ref('stg_pagamentos') }} as p
    inner join {{ ref('int_notas_contexto') }} as n on p.nf_id = n.nf_id
    where p.split_aplicado and n.tipo = 'saida' and n.status = 'autorizada'
    group by 1
),

observadas as (
    select competencia from debitos
    union
    select competencia from creditos
    union
    select competencia from retencoes
),

limites as (
    select
        date'{{ var("inicio_apuracao") }}' as inicio,
        max(competencia) as fim
    from observadas
    where competencia >= date'{{ var("inicio_apuracao") }}'
),

competencias as (
    {#
        Eixo mensal denso. Antes a série era só o union das competências com movimento, então
        um mês sem débito, crédito nem retenção não existia: a contagem de meses consecutivos
        em saldo credor (fct_apuracao_mensal) emendava por cima do buraco e podia disparar o
        alerta de acúmulo com meses que não são consecutivos no calendário.
        O filtro em "limites" garante fim >= inicio; sem movimento, fim é nulo e a série fica vazia.
    #}
    select explode(sequence(inicio, fim, interval 1 month)) as competencia
    from limites
    where fim is not null
),

unido as (
    select
        c.competencia,
        coalesce(d.debito_cbs_cent, 0) as debito_cbs_cent,
        coalesce(d.debito_ibs_cent, 0) as debito_ibs_cent,
        coalesce(k.credito_cbs_apropriado_cent, 0) as credito_cbs_apropriado_cent,
        coalesce(k.credito_ibs_apropriado_cent, 0) as credito_ibs_apropriado_cent,
        coalesce(r.cbs_retido_split_cent, 0) as cbs_retido_split_cent,
        coalesce(r.ibs_retido_split_cent, 0) as ibs_retido_split_cent,
        coalesce(d.tributo_legado_saidas_cent, 0) as tributo_legado_saidas_cent
    from competencias as c
    left join debitos as d on c.competencia = d.competencia
    left join creditos as k on c.competencia = k.competencia
    left join retencoes as r on c.competencia = r.competencia
),

variacao as (
    select
        *,
        credito_cbs_apropriado_cent + credito_ibs_apropriado_cent
            + cbs_retido_split_cent + ibs_retido_split_cent
            - debito_cbs_cent - debito_ibs_cent as variacao_saldo_cent
    from unido
),

acumulado as (
    select
        *,
        sum(variacao_saldo_cent) over (order by competencia rows between unbounded preceding and current row) as soma_prefixo_cent
    from variacao
)

select
    competencia,
    debito_cbs_cent,
    debito_ibs_cent,
    credito_cbs_apropriado_cent,
    credito_ibs_apropriado_cent,
    cbs_retido_split_cent,
    ibs_retido_split_cent,
    tributo_legado_saidas_cent,
    variacao_saldo_cent,
    soma_prefixo_cent - least(0, min(soma_prefixo_cent) over (order by competencia rows between unbounded preceding and current row)) as saldo_credor_cent
from acumulado
