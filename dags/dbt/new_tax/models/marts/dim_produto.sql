select
    p.produto_id,
    p.sku,
    p.descricao,
    p.ncm,
    p.categoria,
    p.unidade,
    p.regime_especifico,
    coalesce(r.reducao_pct, 0) as reducao_pct,
    r.descricao as descricao_regime,
    p.ativo,
    p.atualizado_em
from {{ ref('stg_produtos') }} as p
left join {{ ref('reducoes_regime') }} as r on p.regime_especifico = r.regime_especifico
