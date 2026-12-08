with origem as (
    {{ dedupe(ref('brz_produtos'), 'produto_id') }}
)

select
    produto_id,
    sku,
    trim(descricao) as descricao,
    ncm,
    lower(trim(categoria)) as categoria,
    upper(trim(unidade)) as unidade,
    coalesce(lower(beneficio_ibs_cbs), 'nenhum') as beneficio_ibs_cbs,
    ativo,
    atualizado_em,
    _emitted_at,
    _ingerido_em
from origem
