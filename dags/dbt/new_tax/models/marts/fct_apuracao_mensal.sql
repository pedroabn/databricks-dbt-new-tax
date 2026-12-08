with apuracao as (
    select * from {{ ref('int_apuracao_mensal') }}
),

marcado as (
    select
        *,
        saldo_credor_cent > 0 as em_saldo_credor,
        sum(case when saldo_credor_cent > 0 then 0 else 1 end)
            over (order by competencia rows between unbounded preceding and current row) as grupo_credor
    from apuracao
),

sequencia as (
    select
        *,
        case when em_saldo_credor
            then count(*) over (partition by grupo_credor, em_saldo_credor order by competencia rows between unbounded preceding and current row)
            else 0
        end as meses_consecutivos_credor
    from marcado
)

select
    competencia,
    year(competencia) as ano,
    debito_cbs_cent,
    debito_ibs_cent,
    credito_cbs_apropriado_cent,
    credito_ibs_apropriado_cent,
    cbs_retido_split_cent,
    ibs_retido_split_cent,
    greatest(
        0,
        (debito_cbs_cent + debito_ibs_cent) - (credito_cbs_apropriado_cent + credito_ibs_apropriado_cent) - (cbs_retido_split_cent + ibs_retido_split_cent)
    ) as a_recolher_bruto_cent,
    tributo_legado_saidas_cent,
    saldo_credor_cent,
    {{ cents_to_brl('saldo_credor_cent') }} as saldo_credor_brl,
    meses_consecutivos_credor,
    meses_consecutivos_credor >= {{ var('meses_alerta_acumulo') }} as alerta_acumulo_credito
from sequencia
