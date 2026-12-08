{{ config(materialized='table') }}

with itens as (
    select * from {{ ref('stg_itens_nota') }}
),

notas as (
    select * from {{ ref('int_notas_contexto') }}
    where status = 'autorizada'
),

produtos as (
    select * from {{ ref('stg_produtos') }}
),

beneficios as (
    select * from {{ ref('beneficios_ibs_cbs') }}
),

base as (
    select
        i.*,
        n.tipo,
        n.emitente_id,
        n.destinatario_id,
        n.uf_origem,
        n.uf_destino,
        n.data_emissao,
        n.competencia,
        n.ano,
        n.emitente_regime,
        n.emitente_regular,
        n.ibs_cbs_no_total,
        n.cbs_aliq_ref_pct,
        p.categoria,
        p.beneficio_ibs_cbs,
        coalesce(i.reducao_aliq_pct, b.reducao_pct, 0) as reducao_pct
    from itens as i
    inner join notas as n on i.nf_id = n.nf_id
    left join produtos as p on i.produto_id = p.produto_id
    left join beneficios as b on p.beneficio_ibs_cbs = b.beneficio_ibs_cbs
)

select
    *,
    icms_cent + icms_st_cent + pis_cent + cofins_cent + ipi_cent as tributo_legado_cent,
    cbs_cent + ibs_cent + is_cent as tributo_novo_cent,
    case when tem_tributos_novos then
        {{ half_up('vbc_cent * ' ~ pct('cbs_aliq_pct') ~ ' * (100 - reducao_pct) / 100') }}
        + {{ half_up('vbc_cent * ' ~ pct('ibs_uf_aliq_pct') ~ ' * (100 - reducao_pct) / 100') }}
        + {{ half_up('vbc_cent * ' ~ pct('ibs_mun_aliq_pct') ~ ' * (100 - reducao_pct) / 100') }}
    end as tributo_novo_recalculado_cent,
    tem_tributos_novos and emitente_regular and cbs_aliq_pct <> cbs_aliq_ref_pct as aliquota_fora_da_vigencia,
    case when tipo = 'entrada' then cbs_cent else 0 end as credito_cbs_destacado_cent,
    case when tipo = 'entrada' then ibs_cent else 0 end as credito_ibs_destacado_cent,
    case when tipo = 'saida' then cbs_cent else 0 end as debito_cbs_cent,
    case when tipo = 'saida' then ibs_cent else 0 end as debito_ibs_cent
from base
