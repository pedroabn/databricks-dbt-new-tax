with origem as (
    {{ dedupe(ref('brz_participantes'), 'participante_id, vigencia_inicio') }}
)

select
    participante_id,
    vigencia_inicio,
    coalesce(
        date_sub(lead(vigencia_inicio) over (partition by participante_id order by vigencia_inicio), 1),
        date'9999-12-31'
    ) as vigencia_fim,
    lead(vigencia_inicio) over (partition by participante_id order by vigencia_inicio) is null as versao_atual,
    lower(tipo) as tipo,
    upper(trim(cnpj)) as cnpj,
    trim(razao_social) as razao_social,
    upper(uf) as uf,
    municipio_ibge,
    lower(regime_tributario) as regime_tributario,
    optante_ibs_cbs_regular,
    atualizado_em,
    _emitted_at,
    _ingerido_em
from origem
