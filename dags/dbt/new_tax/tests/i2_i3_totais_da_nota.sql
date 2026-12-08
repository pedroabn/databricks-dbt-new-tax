with soma as (
    select
        nf_id,
        sum(valor_liquido_cent + icms_st_cent + ipi_cent) as nf_cent,
        sum(valor_total_item_cent) as total_cent
    from {{ ref('stg_itens_nota') }}
    group by 1
)

select n.nf_id, n.valor_nf_cent, s.nf_cent, n.valor_total_cent, s.total_cent
from {{ ref('stg_notas_fiscais') }} as n
left join soma as s on n.nf_id = s.nf_id
where s.nf_id is null
   or n.valor_nf_cent <> s.nf_cent
   or n.valor_total_cent <> s.total_cent
