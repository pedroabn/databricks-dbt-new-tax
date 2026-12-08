with destacado as (
    select
        nf_id,
        competencia,
        emitente_id,
        emitente_regular,
        sum(credito_cbs_destacado_cent) as cbs_destacado_cent,
        sum(credito_ibs_destacado_cent) as ibs_destacado_cent
    from {{ ref('int_itens_tributados') }}
    where tipo = 'entrada' and tem_tributos_novos
    group by 1, 2, 3, 4
),

extinto as (
    select
        nf_id,
        sum(case when tributo = 'cbs' then valor_extinto_cent else 0 end) as cbs_extinto_cent,
        sum(case when tributo = 'ibs' then valor_extinto_cent else 0 end) as ibs_extinto_cent,
        sum(case when modalidade = 'split' then valor_extinto_cent else 0 end) as extinto_split_cent,
        max(data_extincao) as ultima_extincao
    from {{ ref('stg_extincoes_debito') }}
    group by 1
)

select
    d.nf_id,
    d.competencia,
    d.emitente_id,
    d.emitente_regular,
    d.cbs_destacado_cent,
    d.ibs_destacado_cent,
    least(coalesce(x.cbs_extinto_cent, 0), d.cbs_destacado_cent) as cbs_apropriado_cent,
    least(coalesce(x.ibs_extinto_cent, 0), d.ibs_destacado_cent) as ibs_apropriado_cent,
    d.cbs_destacado_cent - least(coalesce(x.cbs_extinto_cent, 0), d.cbs_destacado_cent) as cbs_a_apropriar_cent,
    d.ibs_destacado_cent - least(coalesce(x.ibs_extinto_cent, 0), d.ibs_destacado_cent) as ibs_a_apropriar_cent,
    coalesce(x.extinto_split_cent, 0) as extinto_split_cent,
    x.ultima_extincao,
    case
        when x.nf_id is null then 'a_apropriar'
        when x.cbs_extinto_cent >= d.cbs_destacado_cent and x.ibs_extinto_cent >= d.ibs_destacado_cent then 'apropriado'
        else 'parcial'
    end as status_credito
from destacado as d
left join extinto as x on d.nf_id = x.nf_id
