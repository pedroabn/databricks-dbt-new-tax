select
    n.nf_id,
    n.valor_total_cent,
    sum(p.valor_pago_cent) as pago_cent
from {{ ref('stg_notas_fiscais') }} as n
inner join {{ ref('stg_pagamentos') }} as p on n.nf_id = p.nf_id
group by 1, 2
having sum(p.valor_pago_cent) > n.valor_total_cent
