select
    p.participante_id,
    p.tipo,
    p.cnpj,
    p.razao_social,
    p.uf,
    u.nome as nome_uf,
    u.regiao,
    p.municipio_ibge,
    p.regime_tributario,
    p.optante_ibs_cbs_regular,
    coalesce(p.optante_ibs_cbs_regular, p.regime_tributario <> 'simples') as gera_credito_integral,
    p.atualizado_em
from {{ ref('stg_participantes') }} as p
left join {{ ref('ufs') }} as u on p.uf = u.uf
