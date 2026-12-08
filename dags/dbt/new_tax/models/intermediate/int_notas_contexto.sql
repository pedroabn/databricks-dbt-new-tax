{{ config(materialized='table') }}

with notas as (
    select * from {{ ref('stg_notas_fiscais') }}
),

participantes as (
    select * from {{ ref('stg_participantes') }}
),

parametros as (
    select * from {{ ref('aliquotas_vigencia') }}
)

select
    n.*,
    e.tipo as emitente_tipo,
    e.uf as emitente_uf,
    e.cnpj as emitente_cnpj,
    e.regime_tributario as emitente_regime,
    e.optante_ibs_cbs_regular as emitente_regular,
    d.tipo as destinatario_tipo,
    d.regime_tributario as destinatario_regime,
    d.optante_ibs_cbs_regular as destinatario_regular,
    p.cbs_aliq_pct as cbs_aliq_ref_pct,
    p.ibs_uf_aliq_pct as ibs_uf_aliq_ref_pct,
    p.ibs_mun_aliq_pct as ibs_mun_aliq_ref_pct,
    p.ibs_cbs_no_total,
    p.split_habilitado,
    p.pis_cofins_vigente,
    p.fator_icms_iss
from notas as n
left join participantes as e
    on n.emitente_id = e.participante_id
    and n.data_emissao between e.vigencia_inicio and e.vigencia_fim
left join participantes as d
    on n.destinatario_id = d.participante_id
    and n.data_emissao between d.vigencia_inicio and d.vigencia_fim
left join parametros as p
    on n.data_emissao between p.vigencia_inicio and p.vigencia_fim
