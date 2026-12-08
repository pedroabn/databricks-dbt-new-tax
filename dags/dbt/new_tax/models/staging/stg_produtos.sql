with origem as (
    {{ dedupe(source('bronze', 'produtos'), 'produto_id', 'atualizado_em desc, _emitted_at desc, _ingerido_em desc') }}
)

select
    cast(produto_id as string) as produto_id,
    cast(sku as string) as sku,
    trim(descricao) as descricao,
    lpad(cast(ncm as string), 8, '0') as ncm,
    lower(trim(categoria)) as categoria,
    upper(trim(unidade)) as unidade,
    nullif(lower(trim(regime_especifico)), '') as regime_especifico,
    cast(ativo as boolean) as ativo,
    cast(atualizado_em as timestamp) as atualizado_em,
    _ingerido_em
from origem
