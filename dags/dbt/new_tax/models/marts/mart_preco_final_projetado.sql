with precos as (
    select * from {{ ref('int_preco_vigente') }}
),

carga as (
    select * from {{ ref('int_carga_legado_produto') }}
),

produtos as (
    select produto_id, categoria, regime_especifico, reducao_pct from {{ ref('dim_produto') }}
),

anos as (
    select * from {{ ref('aliquotas_transicao') }}
),

base as (
    select
        pr.produto_id,
        pr.uf,
        p.categoria,
        p.regime_especifico,
        coalesce(p.reducao_pct, 0) as reducao_pct,
        pr.preco_venda_cent as preco_atual_cent,
        coalesce(c.carga_icms, 0) as carga_icms,
        coalesce(c.carga_pis_cofins, 0) as carga_pis_cofins,
        coalesce(c.carga_ipi, 0) as carga_ipi,
        pr.preco_venda_cent * (1 - coalesce(c.carga_icms, 0) - coalesce(c.carga_pis_cofins, 0) - coalesce(c.carga_ipi, 0)) as preco_sem_tributo_cent
    from precos as pr
    left join carga as c on pr.produto_id = c.produto_id and pr.uf = c.uf
    left join produtos as p on pr.produto_id = p.produto_id
),

projetado as (
    select
        b.*,
        a.ano,
        b.preco_sem_tributo_cent * (
            b.carga_icms * a.fator_icms_iss
            + case when a.pis_cofins_vigente then b.carga_pis_cofins + b.carga_ipi else 0 end
        ) as tributo_legado_projetado_cent,
        b.preco_sem_tributo_cent * (a.cbs_aliq + a.ibs_uf_aliq + a.ibs_mun_aliq) * (1 - b.reducao_pct) as tributo_novo_projetado_cent
    from base as b
    cross join anos as a
)

select
    produto_id,
    uf,
    ano,
    categoria,
    regime_especifico,
    reducao_pct,
    preco_atual_cent,
    cast(round(preco_sem_tributo_cent) as bigint) as preco_sem_tributo_cent,
    cast(round(tributo_legado_projetado_cent) as bigint) as tributo_legado_projetado_cent,
    cast(round(tributo_novo_projetado_cent) as bigint) as tributo_novo_projetado_cent,
    cast(round(preco_sem_tributo_cent + tributo_legado_projetado_cent + tributo_novo_projetado_cent) as bigint) as preco_final_projetado_cent,
    {{ safe_div('preco_sem_tributo_cent + tributo_legado_projetado_cent + tributo_novo_projetado_cent - preco_atual_cent', 'preco_atual_cent') }} as variacao_vs_atual_pct
from projetado
