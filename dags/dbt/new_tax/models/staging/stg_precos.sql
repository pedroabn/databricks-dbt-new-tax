with origem as (
    {{ dedupe(source('bronze', 'precos'), 'preco_id') }}
)

select
    cast(preco_id as string) as preco_id,
    cast(produto_id as string) as produto_id,
    upper(uf) as uf,
    cast(custo_aquisicao_cent as bigint) as custo_aquisicao_cent,
    cast(preco_venda_cent as bigint) as preco_venda_cent,
    cast(vigencia_inicio as date) as vigencia_inicio,
    cast(vigencia_fim as date) as vigencia_fim,
    coalesce(cast(vigencia_fim as date), date'9999-12-31') as vigencia_fim_efetiva,
    lower(motivo) as motivo,
    _ingerido_em
from origem
