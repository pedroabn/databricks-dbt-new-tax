with origem as (
    {{ dedupe(source('bronze', 'notas_fiscais'), 'nf_id') }}
)

select
    cast(nf_id as string) as nf_id,
    cast(chave_acesso as string) as chave_acesso,
    lower(tipo) as tipo,
    cast(emitente_id as string) as emitente_id,
    cast(destinatario_id as string) as destinatario_id,
    upper(uf_origem) as uf_origem,
    upper(uf_destino) as uf_destino,
    cast(cfop as string) as cfop,
    cast(data_emissao as timestamp) as data_emissao_em,
    cast(data_emissao as date) as data_emissao,
    cast(date_trunc('month', cast(data_emissao as timestamp)) as date) as competencia,
    year(cast(data_emissao as timestamp)) as ano,
    cast(valor_total_cent as bigint) as valor_total_cent,
    lower(status) as status,
    _ingerido_em
from origem
