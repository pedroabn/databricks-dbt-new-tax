select item_id
from {{ ref('int_itens_tributados') }}
where (tipo = 'saida' and credito_cbs_cent + credito_ibs_cent > 0)
   or (tipo = 'entrada' and debito_cbs_cent + debito_ibs_cent > 0)
