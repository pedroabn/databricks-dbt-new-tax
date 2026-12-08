{{ config(severity='warn', warn_if='>100') }}

select
    n.nf_id,
    n.valor_total_cent,
    sum(i.valor_liquido_cent) as soma_itens_cent
from {{ ref('stg_notas_fiscais') }} as n
inner join {{ ref('stg_itens_nota') }} as i on n.nf_id = i.nf_id
group by 1, 2
having abs(n.valor_total_cent - sum(i.valor_liquido_cent)) > 1
