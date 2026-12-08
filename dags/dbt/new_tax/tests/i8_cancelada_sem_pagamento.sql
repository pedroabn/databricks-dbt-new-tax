select n.nf_id
from {{ ref('stg_notas_fiscais') }} as n
where n.status <> 'autorizada'
  and (
    exists (select 1 from {{ ref('stg_pagamentos') }} as p where p.nf_id = n.nf_id)
    or exists (select 1 from {{ ref('stg_extincoes_debito') }} as x where x.nf_id = n.nf_id)
  )
