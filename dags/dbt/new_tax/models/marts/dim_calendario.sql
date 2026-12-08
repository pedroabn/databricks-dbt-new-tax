with dias as (
    {{ dbt_utils.date_spine(
        datepart='day',
        start_date="cast('" ~ var('ano_inicio_transicao') ~ "-01-01' as date)",
        end_date="cast('" ~ (var('ano_fim_transicao') + 1) ~ "-01-01' as date)"
    ) }}
)

select
    cast(d.date_day as date) as data,
    year(d.date_day) as ano,
    month(d.date_day) as mes,
    cast(date_trunc('month', d.date_day) as date) as competencia,
    quarter(d.date_day) as trimestre,
    dayofweek(d.date_day) as dia_semana,
    a.cbs_aliq,
    a.ibs_uf_aliq + a.ibs_mun_aliq as ibs_aliq,
    a.fator_icms_iss,
    a.pis_cofins_vigente
from dias as d
left join {{ ref('aliquotas_transicao') }} as a on year(d.date_day) = a.ano
