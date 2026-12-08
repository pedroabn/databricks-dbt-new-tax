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
    from {{ source('bronze', 'pagamentos') }}
    {% if is_incremental() %}
    where _ingerido_em > (select coalesce(max(_ingerido_em), timestamp'1900-01-01') from {{ this }})
    {% endif %}
),

origem as (
    {{ dedupe('novos', 'pagamento_id') }}
)

select
    cast(pagamento_id as string) as pagamento_id,
    cast(nf_id as string) as nf_id,
    lower(metodo) as metodo,
    cast(valor_pago_cent as bigint) as valor_pago_cent,
    cast(data_pagamento as timestamp) as data_pagamento_em,
    cast(data_pagamento as date) as data_pagamento,
    coalesce(cast(split_payment.aplicado as boolean), false) as split_aplicado,
    cast(coalesce(split_payment.cbs_retido_cent, 0) as bigint) as cbs_retido_cent,
    cast(coalesce(split_payment.ibs_retido_cent, 0) as bigint) as ibs_retido_cent,
    cast(split_payment.data_repasse as date) as data_repasse,
    lower(split_payment.modalidade) as split_modalidade,
    cast(parcela as int) as parcela,
    cast(total_parcelas as int) as total_parcelas,
    _ingerido_em
from origem
