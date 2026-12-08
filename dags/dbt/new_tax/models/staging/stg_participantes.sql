with origem as (
    {{ dedupe(source('bronze', 'participantes'), 'participante_id', 'atualizado_em desc, _emitted_at desc, _ingerido_em desc') }}
)

select
    cast(participante_id as string) as participante_id,
    lower(tipo) as tipo,
    lpad(regexp_replace(cast(cnpj as string), '[^0-9]', ''), 14, '0') as cnpj,
    trim(razao_social) as razao_social,
    upper(uf) as uf,
    cast(municipio_ibge as string) as municipio_ibge,
    lower(regime_tributario) as regime_tributario,
    cast(optante_ibs_cbs_regular as boolean) as optante_ibs_cbs_regular,
    cast(atualizado_em as timestamp) as atualizado_em,
    _ingerido_em
from origem
