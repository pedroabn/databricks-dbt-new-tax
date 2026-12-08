{{ config(materialized='table') }}

with itens as (
    select * from {{ ref('stg_itens_nota') }}
),

notas as (
    select * from {{ ref('stg_notas_fiscais') }}
    where status = 'autorizada'
),

produtos as (
    select * from {{ ref('stg_produtos') }}
),

emitentes as (
    select * from {{ ref('stg_participantes') }}
),

aliquotas as (
    select * from {{ ref('aliquotas_transicao') }}
),

reducoes as (
    select * from {{ ref('reducoes_regime') }}
),

base as (
    select
        i.item_id,
        i.nf_id,
        i.n_item,
        i.produto_id,
        n.tipo,
        n.emitente_id,
        n.destinatario_id,
        n.uf_origem,
        n.uf_destino,
        n.data_emissao,
        n.competencia,
        n.ano,
        p.categoria,
        p.regime_especifico,
        e.regime_tributario as regime_emitente,
        coalesce(e.optante_ibs_cbs_regular, e.regime_tributario <> 'simples') as emitente_regular,
        i.quantidade,
        i.valor_liquido_cent,
        i.icms_cent + i.icms_st_cent as icms_total_cent,
        i.pis_cent + i.cofins_cent as pis_cofins_cent,
        i.ipi_cent,
        i.cbs_cent,
        i.ibs_cent,
        i.is_cent,
        coalesce(i.reducao_aliq_pct, r.reducao_pct, 0) as reducao_pct,
        a.cbs_aliq as cbs_aliq_ref,
        a.ibs_uf_aliq + a.ibs_mun_aliq as ibs_aliq_ref,
        a.fator_icms_iss
    from itens as i
    inner join notas as n on i.nf_id = n.nf_id
    left join produtos as p on i.produto_id = p.produto_id
    left join emitentes as e on n.emitente_id = e.participante_id
    left join aliquotas as a on n.ano = a.ano
    left join reducoes as r on p.regime_especifico = r.regime_especifico
)

select
    *,
    icms_total_cent + pis_cofins_cent + ipi_cent as tributo_legado_cent,
    cbs_cent + ibs_cent + is_cent as tributo_novo_cent,
    cast(round(valor_liquido_cent * (cbs_aliq_ref + ibs_aliq_ref) * (1 - reducao_pct)) as bigint) as tributo_novo_esperado_cent,
    case when tipo = 'entrada' and emitente_regular then cbs_cent else 0 end as credito_cbs_cent,
    case when tipo = 'entrada' and emitente_regular then ibs_cent else 0 end as credito_ibs_cent,
    case when tipo = 'entrada' and not emitente_regular then cbs_cent + ibs_cent else 0 end as credito_glosado_cent,
    case when tipo = 'saida' then cbs_cent else 0 end as debito_cbs_cent,
    case when tipo = 'saida' then ibs_cent else 0 end as debito_ibs_cent
from base
