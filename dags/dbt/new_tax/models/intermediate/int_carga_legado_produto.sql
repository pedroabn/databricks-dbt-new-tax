select
    produto_id,
    uf_origem as uf,
    sum(valor_liquido_cent) as receita_liquida_cent,
    {{ safe_div('sum(icms_total_cent)', 'sum(valor_liquido_cent)') }} as carga_icms,
    {{ safe_div('sum(pis_cofins_cent)', 'sum(valor_liquido_cent)') }} as carga_pis_cofins,
    {{ safe_div('sum(ipi_cent)', 'sum(valor_liquido_cent)') }} as carga_ipi
from {{ ref('int_itens_tributados') }}
where tipo = 'saida'
group by 1, 2
