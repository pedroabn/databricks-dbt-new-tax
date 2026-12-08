select p.pagamento_id
from {{ ref('stg_pagamentos') }} as p
inner join {{ ref('int_notas_contexto') }} as n on p.nf_id = n.nf_id
where p.split_aplicado
  and (
    p.data_pagamento < date'2027-07-01'
    or n.data_emissao < date'2027-01-01'
    or p.metodo = 'cartao'
    or not n.emitente_regular
    or not n.destinatario_regular
    or p.data_repasse < p.data_pagamento
    or p.split_modalidade <> case when p.metodo in ('ted', 'pix_estatico') then 'inteligente' else 'superinteligente' end
  )
