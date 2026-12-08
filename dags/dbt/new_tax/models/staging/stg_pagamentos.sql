{{
    config(
        materialized='incremental',
        incremental_strategy='merge',
        unique_key='pagamento_id',
        on_schema_change='append_new_columns'
    )
}}

with novos as (
    select *
    from {{ ref('brz_pagamentos') }}
    {% if is_incremental() %}
    {# ver stg_itens_nota: >= protege contra _ingerido_em repetido; o merge garante idempotência #}
    where _ingerido_em >= (select coalesce(max(_ingerido_em), timestamp'1900-01-01') from {{ this }})
    {% endif %}
),

origem as (
    {{ dedupe('novos', 'pagamento_id') }}
),

tipado as (
    select
        pagamento_id,
        nf_id,
        lower(metodo) as metodo,
        valor_pago_cent,
        data_pagamento as data_pagamento_em,
        {{ data_fiscal('data_pagamento') }} as data_pagamento,
        coalesce(split_payment.aplicado, false) as split_aplicado,
        coalesce(split_payment.cbs_retido_cent, 0) as cbs_retido_cent,
        coalesce(split_payment.ibs_retido_cent, 0) as ibs_retido_cent,
        split_payment.data_repasse as data_repasse,
        lower(split_payment.modalidade) as split_modalidade,
        parcela,
        total_parcelas,
        _emitted_at,
        _ingerido_em
    from origem
)

select *
from tipado
{% if is_incremental() %}
{# ver stg_itens_nota: versão atrasada não pode sobrescrever a mais nova #}
where not exists (
    select 1
    from {{ this }} as atual
    where atual.pagamento_id = tipado.pagamento_id
      and atual._emitted_at > tipado._emitted_at
)
{% endif %}
