with destacado as (
    select nf_id, sum(cbs_cent) as cbs_cent, sum(ibs_cent) as ibs_cent
    from {{ ref('stg_itens_nota') }}
    group by 1
),

extinto as (
    select nf_id, tributo, sum(valor_extinto_cent) as extinto_cent
    from {{ ref('stg_extincoes_debito') }}
    group by 1, 2
)

select x.nf_id, x.tributo
from extinto as x
inner join destacado as d on x.nf_id = d.nf_id
{#
    else -1 em vez de cair no ramo do IBS: um tributo fora de (cbs, ibs) passava a ser
    comparado com o IBS em silêncio. Agora ele é sinalizado aqui, sem depender do
    accepted_values de stg_extincoes_debito.
#}
where x.extinto_cent > case x.tributo
        when 'cbs' then d.cbs_cent
        when 'ibs' then d.ibs_cent
        else -1
    end
