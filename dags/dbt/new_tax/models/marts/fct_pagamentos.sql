select
    p.pagamento_id,
    p.nf_id,
    n.tipo as tipo_nota,
    p.metodo,
    p.data_pagamento,
    cast(date_trunc('month', p.data_pagamento) as date) as competencia_pagamento,
    p.valor_pago_cent,
    {{ cents_to_brl('p.valor_pago_cent') }} as valor_pago_brl,
    p.split_aplicado,
    p.split_modalidade,
    p.cbs_retido_cent,
    p.ibs_retido_cent,
    p.cbs_retido_cent + p.ibs_retido_cent as tributo_retido_cent,
    p.valor_pago_cent - p.cbs_retido_cent - p.ibs_retido_cent as valor_liquido_recebido_cent,
    p.data_repasse,
    datediff(p.data_repasse, p.data_pagamento) as dias_ate_repasse,
    p.parcela,
    p.total_parcelas
from {{ ref('stg_pagamentos') }} as p
inner join {{ ref('int_notas_contexto') }} as n on p.nf_id = n.nf_id
