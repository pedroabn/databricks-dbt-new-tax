select pagamento_id
from {{ ref('stg_pagamentos') }}
where not split_aplicado
  and (cbs_retido_cent <> 0 or ibs_retido_cent <> 0 or split_modalidade is not null or data_repasse is not null)
