with origem as (
    {{ dedupe(ref('brz_notas_fiscais'), 'nf_id') }}
)

select
    nf_id,
    chave_acesso,
    lower(tipo) as tipo,
    emitente_id,
    destinatario_id,
    upper(uf_origem) as uf_origem,
    upper(uf_destino) as uf_destino,
    cfop,
    data_emissao as data_emissao_em,
    cast(data_emissao as date) as data_emissao,
    cast(date_trunc('month', data_emissao) as date) as competencia,
    year(data_emissao) as ano,
    valor_nf_cent,
    valor_total_cent,
    lower(status) as status,
    status_em,
    _emitted_at,
    _ingerido_em
from origem
