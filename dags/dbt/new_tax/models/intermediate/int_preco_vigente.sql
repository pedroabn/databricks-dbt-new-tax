select
    produto_id,
    uf,
    preco_id,
    custo_aquisicao_cent,
    preco_venda_cent,
    vigencia_inicio,
    vigencia_fim
from {{ ref('stg_precos') }}
where vigencia_inicio <= current_date()
qualify row_number() over (partition by produto_id, uf order by vigencia_inicio desc, _ingerido_em desc) = 1
