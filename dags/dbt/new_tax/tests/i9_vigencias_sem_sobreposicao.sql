with ordenado as (
    select
        produto_id,
        uf,
        vigencia_inicio,
        lag(vigencia_fim) over (partition by produto_id, uf order by vigencia_inicio) as fim_anterior,
        row_number() over (partition by produto_id, uf order by vigencia_inicio) as ordem
    from {{ ref('stg_precos') }}
)

select produto_id, uf, vigencia_inicio
from ordenado
where ordem > 1 and (fim_anterior is null or vigencia_inicio <= fim_anterior)
