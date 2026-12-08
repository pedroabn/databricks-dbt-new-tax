select
    competencia_pagamento,
    {% for metodo in metodos_pagamento() %}
    sum(case when metodo = '{{ metodo }}' then valor_pago_cent else 0 end) as recebido_{{ metodo }}_cent,
    sum(case when metodo = '{{ metodo }}' then tributo_retido_cent else 0 end) as retido_{{ metodo }}_cent,
    {% endfor %}
    sum(valor_pago_cent) as recebido_total_cent,
    sum(tributo_retido_cent) as retido_total_cent,
    {{ safe_div('sum(tributo_retido_cent)', 'sum(valor_pago_cent)') }} as pct_retido_split
from {{ ref('fct_pagamentos') }}
where tipo_nota = 'saida'
group by 1
