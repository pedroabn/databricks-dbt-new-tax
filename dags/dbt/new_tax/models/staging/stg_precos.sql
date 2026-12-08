with origem as (
    {{ dedupe(ref('brz_precos'), 'produto_id, uf, vigencia_inicio') }}
)

select
    preco_id,
    produto_id,
    upper(uf) as uf,
    custo_aquisicao_cent,
    preco_venda_cent,
    vigencia_inicio,
    vigencia_fim,
    coalesce(vigencia_fim, date'9999-12-31') as vigencia_fim_efetiva,
    lower(motivo) as motivo,
    _emitted_at,
    _ingerido_em
from origem
