{{
    config(
        materialized='incremental',
        incremental_strategy='merge',
        unique_key='item_id',
        on_schema_change='append_new_columns'
    )
}}

with novos as (
    select *
    from {{ source('bronze', 'itens_nota') }}
    {% if is_incremental() %}
    where _ingerido_em > (select coalesce(max(_ingerido_em), timestamp'1900-01-01') from {{ this }})
    {% endif %}
),

origem as (
    {{ dedupe('novos', 'item_id') }}
)

select
    cast(item_id as string) as item_id,
    cast(nf_id as string) as nf_id,
    cast(n_item as int) as n_item,
    cast(produto_id as string) as produto_id,
    cast(quantidade as decimal(18, 4)) as quantidade,
    cast(valor_unitario_cent as bigint) as valor_unitario_cent,
    cast(valor_bruto_cent as bigint) as valor_bruto_cent,
    cast(coalesce(desconto_cent, 0) as bigint) as desconto_cent,
    cast(valor_bruto_cent as bigint) - cast(coalesce(desconto_cent, 0) as bigint) as valor_liquido_cent,
    cast(tributos_legado.icms_aliq as decimal(9, 6)) as icms_aliq,
    cast(coalesce(tributos_legado.icms_cent, 0) as bigint) as icms_cent,
    cast(coalesce(tributos_legado.icms_st_cent, 0) as bigint) as icms_st_cent,
    cast(coalesce(tributos_legado.pis_cent, 0) as bigint) as pis_cent,
    cast(coalesce(tributos_legado.cofins_cent, 0) as bigint) as cofins_cent,
    cast(coalesce(tributos_legado.ipi_cent, 0) as bigint) as ipi_cent,
    cast(tributos_novos.cbs_aliq as decimal(9, 6)) as cbs_aliq,
    cast(coalesce(tributos_novos.cbs_cent, 0) as bigint) as cbs_cent,
    cast(tributos_novos.ibs_uf_aliq as decimal(9, 6)) as ibs_uf_aliq,
    cast(tributos_novos.ibs_mun_aliq as decimal(9, 6)) as ibs_mun_aliq,
    cast(coalesce(tributos_novos.ibs_cent, 0) as bigint) as ibs_cent,
    cast(coalesce(tributos_novos.is_cent, 0) as bigint) as is_cent,
    cast(tributos_novos.reducao_aliq_pct as decimal(9, 4)) as reducao_aliq_pct,
    cast(tributos_novos.cst_ibs_cbs as string) as cst_ibs_cbs,
    cast(tributos_novos.cclass_trib as string) as cclass_trib,
    _ingerido_em
from origem
