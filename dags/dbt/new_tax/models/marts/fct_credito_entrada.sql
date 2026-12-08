select
    c.*,
    c.cbs_a_apropriar_cent + c.ibs_a_apropriar_cent as credito_a_apropriar_cent,
    {{ cents_to_brl('c.cbs_a_apropriar_cent + c.ibs_a_apropriar_cent') }} as credito_a_apropriar_brl
from {{ ref('int_credito_entrada') }} as c
