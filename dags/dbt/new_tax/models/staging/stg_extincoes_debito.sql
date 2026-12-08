with origem as (
    {{ dedupe(ref('brz_extincoes_debito'), 'extincao_id') }}
)

select
    extincao_id,
    nf_id,
    lower(tributo) as tributo,
    valor_extinto_cent,
    data_extincao,
    cast(date_trunc('month', data_extincao) as date) as competencia_extincao,
    lower(modalidade) as modalidade,
    _emitted_at,
    _ingerido_em
from origem
