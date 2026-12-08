select
    {{ dbt_utils.generate_surrogate_key(['p.participante_id', 'p.vigencia_inicio']) }} as participante_sk,
    p.participante_id,
    p.vigencia_inicio,
    p.vigencia_fim,
    p.versao_atual,
    p.tipo,
    p.cnpj,
    p.cnpj rlike '[A-Z]' as cnpj_alfanumerico,
    p.razao_social,
    p.uf,
    u.nome as nome_uf,
    u.regiao,
    p.municipio_ibge,
    p.regime_tributario,
    p.optante_ibs_cbs_regular,
    p.atualizado_em
from {{ ref('stg_participantes') }} as p
left join {{ ref('ufs') }} as u on p.uf = u.uf
