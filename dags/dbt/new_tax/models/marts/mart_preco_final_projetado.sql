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
        b.preco_sem_tributo_cent * (
            b.carga_icms * a.fator_icms_iss
            + case when a.pis_cofins_vigente then b.carga_pis_cofins else 0 end
        ) as tributo_por_dentro_cent,
        b.preco_sem_tributo_cent * case when a.ipi_vigente then b.carga_ipi else 0 end as ipi_cent,
        b.preco_sem_tributo_cent * {{ pct('a.cbs_aliq_pct + a.ibs_uf_aliq_pct + a.ibs_mun_aliq_pct') }} * (100 - b.reducao_pct) / 100 as tributo_novo_cent,
        a.ibs_cbs_no_total
    from base as b
    cross join periodos as a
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
    {{ half_up('preco_sem_tributo_cent + tributo_por_dentro_cent + ipi_cent + case when ibs_cbs_no_total then tributo_novo_cent else 0 end') }} as preco_final_cent,
    {{ safe_div('preco_sem_tributo_cent + tributo_por_dentro_cent + ipi_cent + case when ibs_cbs_no_total then tributo_novo_cent else 0 end - preco_atual_cent', 'preco_atual_cent') }} as variacao_vs_atual_pct
from projetado
