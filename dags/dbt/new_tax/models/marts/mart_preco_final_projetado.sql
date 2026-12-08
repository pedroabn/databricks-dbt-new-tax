with precos as (
    select * from {{ ref('int_preco_vigente') }}
),

carga as (
    select * from {{ ref('int_carga_legado_produto') }}
),

produtos as (
    select produto_id, categoria, beneficio_ibs_cbs, reducao_pct from {{ ref('dim_produto') }}
),

periodos as (
    select * from {{ ref('aliquotas_vigencia') }}
),

base as (
    select
        pr.produto_id,
        pr.uf,
        p.categoria,
        p.beneficio_ibs_cbs,
        coalesce(p.reducao_pct, 0) as reducao_pct,
        pr.preco_venda_cent as preco_atual_cent,
        coalesce(c.carga_icms, 0) as carga_icms,
        coalesce(c.carga_pis_cofins, 0) as carga_pis_cofins,
        coalesce(c.carga_ipi, 0) as carga_ipi,
        {#
            carga_* é fração do próprio preço (tributo / valor líquido do item), porque ICMS e
            PIS/Cofins são por dentro. Tirar a carga é multiplicar por (1 - carga).
        #}
        pr.preco_venda_cent * (1 - coalesce(c.carga_icms, 0) - coalesce(c.carga_pis_cofins, 0)) as preco_sem_tributo_cent
    from precos as pr
    left join carga as c on pr.produto_id = c.produto_id and pr.uf = c.uf
    left join produtos as p on pr.produto_id = p.produto_id
),

projetado as (
    select
        b.*,
        a.vigencia_inicio,
        a.oficial as aliquota_oficial,
        a.ibs_cbs_no_total,
        b.carga_icms * a.fator_icms_iss
            + case when a.pis_cofins_vigente then b.carga_pis_cofins else 0 end as carga_por_dentro,
        case when a.ipi_vigente then b.carga_ipi else 0 end as carga_ipi_vigente,
        {{ pct('a.cbs_aliq_pct + a.ibs_uf_aliq_pct + a.ibs_mun_aliq_pct') }} * (100 - b.reducao_pct) / 100 as aliq_ibs_cbs
    from base as b
    cross join periodos as a
),

reconstituido as (
    select
        *,
        {#
            Recompor tributo por dentro é gross-up: ele incide sobre o preço que ele mesmo
            forma, então divide-se por (1 - carga), não se multiplica por carga. Multiplicar
            não é o inverso de tirar e deixava a vigência de 2026 (fator 1, PIS/Cofins
            vigentes) ~7% abaixo do preço atual, viesando toda a projeção.
        #}
        {{ safe_div('preco_sem_tributo_cent', '1 - carga_por_dentro') }} as preco_com_legado_cent
    from projetado
),

componentes as (
    select
        *,
        preco_com_legado_cent - preco_sem_tributo_cent as tributo_por_dentro_cent,
        {# IPI é por fora e carga_ipi foi medida sobre o valor líquido do item, que já traz ICMS e PIS/Cofins #}
        preco_com_legado_cent * carga_ipi_vigente as ipi_cent,
        {# base do IBS/CBS é a vbc do contrato: bruto - desconto - ICMS - PIS - Cofins #}
        preco_sem_tributo_cent * aliq_ibs_cbs as tributo_novo_cent
    from reconstituido
),

final as (
    select
        *,
        preco_com_legado_cent
            + ipi_cent
            + case when ibs_cbs_no_total then tributo_novo_cent else 0 end as preco_final_bruto_cent
    from componentes
)

select
    produto_id,
    uf,
    vigencia_inicio,
    year(vigencia_inicio) as ano,
    aliquota_oficial,
    categoria,
    beneficio_ibs_cbs,
    reducao_pct,
    preco_atual_cent,
    {{ half_up('preco_sem_tributo_cent') }} as preco_sem_tributo_cent,
    {{ half_up('tributo_por_dentro_cent') }} as tributo_legado_cent,
    {{ half_up('ipi_cent') }} as ipi_cent,
    {{ half_up('tributo_novo_cent') }} as tributo_novo_cent,
    {{ half_up('preco_final_bruto_cent') }} as preco_final_cent,
    {{ safe_div('preco_final_bruto_cent - preco_atual_cent', 'preco_atual_cent') }} as variacao_vs_atual_pct
from final
