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
    from {{ ref('brz_itens_nota') }}
    {% if is_incremental() %}
    {#
        >= e não >: o lote mais recente é relido a cada execução. _ingerido_em pode repetir
        entre cargas e com > as linhas empatadas com o máximo seriam puladas. A releitura é
        idempotente porque o merge é por item_id.
    #}
    where _ingerido_em >= (select coalesce(max(_ingerido_em), timestamp'1900-01-01') from {{ this }})
    {% endif %}
),

origem as (
    {{ dedupe('novos', 'item_id') }}
),

tipado as (
    select
        item_id,
        nf_id,
        n_item,
        produto_id,
        quantidade,
        valor_unitario_cent,
        valor_bruto_cent,
        coalesce(desconto_cent, 0) as desconto_cent,
        valor_bruto_cent - coalesce(desconto_cent, 0) as valor_liquido_cent,
        valor_total_item_cent,
        tributos_legado.icms_aliq as icms_aliq_pct,
        coalesce(tributos_legado.icms_cent, 0) as icms_cent,
        coalesce(tributos_legado.icms_st_cent, 0) as icms_st_cent,
        coalesce(tributos_legado.pis_cent, 0) as pis_cent,
        coalesce(tributos_legado.cofins_cent, 0) as cofins_cent,
        coalesce(tributos_legado.ipi_cent, 0) as ipi_cent,
        tributos_novos is not null as tem_tributos_novos,
        tributos_novos.cst_ibs_cbs as cst_ibs_cbs,
        tributos_novos.cclass_trib as cclass_trib,
        tributos_novos.vbc_cent as vbc_cent,
        tributos_novos.cbs_aliq as cbs_aliq_pct,
        coalesce(tributos_novos.cbs_cent, 0) as cbs_cent,
        tributos_novos.ibs_uf_aliq as ibs_uf_aliq_pct,
        coalesce(tributos_novos.ibs_uf_cent, 0) as ibs_uf_cent,
        tributos_novos.ibs_mun_aliq as ibs_mun_aliq_pct,
        coalesce(tributos_novos.ibs_mun_cent, 0) as ibs_mun_cent,
        coalesce(tributos_novos.ibs_uf_cent, 0) + coalesce(tributos_novos.ibs_mun_cent, 0) as ibs_cent,
        tributos_novos.is_aliq as is_aliq_pct,
        coalesce(tributos_novos.is_cent, 0) as is_cent,
        tributos_novos.reducao_aliq_pct as reducao_aliq_pct,
        _emitted_at,
        _ingerido_em
    from origem
)

select *
from tipado
{% if is_incremental() %}
{#
    O merge sobrescreve por item_id sem olhar _emitted_at. Uma versão antiga que chegue
    atrasada (lote posterior, _emitted_at menor) sobrescreveria a mais nova; o anti-filtro
    abaixo descarta esse caso. Os stg não incrementais não precisam disso porque ordenam
    por _emitted_at desc sobre a base inteira.
#}
where not exists (
    select 1
    from {{ this }} as atual
    where atual.item_id = tipado.item_id
      and atual._emitted_at > tipado._emitted_at
)
{% endif %}
