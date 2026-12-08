select
    p.produto_id,
    p.sku,
    p.descricao,
    p.ncm,
    p.categoria,
    p.unidade,
    p.beneficio_ibs_cbs,
    coalesce(b.reducao_pct, 0) as reducao_pct,
    b.cst_ibs_cbs,
    b.cclass_trib,
    b.descricao as descricao_beneficio,
    p.ativo,
    p.atualizado_em
from {{ ref('stg_produtos') }} as p
left join {{ ref('beneficios_ibs_cbs') }} as b on p.beneficio_ibs_cbs = b.beneficio_ibs_cbs
