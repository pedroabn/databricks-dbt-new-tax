{% macro contrato_schema(entidade) -%}
    {%- set evento = "_event_id STRING, _emitted_at TIMESTAMP" -%}
    {%- set schemas = {
        "produtos": evento ~ ", produto_id STRING, sku STRING, descricao STRING, ncm STRING, categoria STRING, unidade STRING, beneficio_ibs_cbs STRING, ativo BOOLEAN, atualizado_em TIMESTAMP",
        "participantes": evento ~ ", participante_id STRING, tipo STRING, cnpj STRING, razao_social STRING, uf STRING, municipio_ibge STRING, regime_tributario STRING, optante_ibs_cbs_regular BOOLEAN, vigencia_inicio DATE, atualizado_em TIMESTAMP",
        "precos": evento ~ ", preco_id STRING, produto_id STRING, uf STRING, custo_aquisicao_cent BIGINT, preco_venda_cent BIGINT, vigencia_inicio DATE, vigencia_fim DATE, motivo STRING",
        "notas_fiscais": evento ~ ", nf_id STRING, chave_acesso STRING, tipo STRING, emitente_id STRING, destinatario_id STRING, uf_origem STRING, uf_destino STRING, cfop STRING, data_emissao TIMESTAMP, valor_nf_cent BIGINT, valor_total_cent BIGINT, status STRING, status_em TIMESTAMP",
        "itens_nota": evento ~ ", item_id STRING, nf_id STRING, n_item INT, produto_id STRING, quantidade DECIMAL(18,4), valor_unitario_cent BIGINT, valor_bruto_cent BIGINT, desconto_cent BIGINT, valor_total_item_cent BIGINT, tributos_legado STRUCT<icms_aliq: DECIMAL(7,4), icms_cent: BIGINT, icms_st_cent: BIGINT, pis_cent: BIGINT, cofins_cent: BIGINT, ipi_cent: BIGINT>, tributos_novos STRUCT<cst_ibs_cbs: STRING, cclass_trib: STRING, vbc_cent: BIGINT, cbs_aliq: DECIMAL(7,4), cbs_cent: BIGINT, ibs_uf_aliq: DECIMAL(7,4), ibs_uf_cent: BIGINT, ibs_mun_aliq: DECIMAL(7,4), ibs_mun_cent: BIGINT, is_aliq: DECIMAL(7,4), is_cent: BIGINT, reducao_aliq_pct: INT>",
        "pagamentos": evento ~ ", pagamento_id STRING, nf_id STRING, metodo STRING, valor_pago_cent BIGINT, data_pagamento TIMESTAMP, parcela INT, total_parcelas INT, split_payment STRUCT<aplicado: BOOLEAN, cbs_retido_cent: BIGINT, ibs_retido_cent: BIGINT, data_repasse: DATE, modalidade: STRING>",
        "extincoes_debito": evento ~ ", extincao_id STRING, nf_id STRING, tributo STRING, valor_extinto_cent BIGINT, data_extincao DATE, modalidade STRING"
    } -%}
    {%- if entidade not in schemas -%}
        {{ exceptions.raise_compiler_error("Sem schema de contrato para " ~ entidade) }}
    {%- endif -%}
    {{ return(schemas[entidade]) }}
{%- endmacro %}

{% macro bronze_tipado(entidade) %}
with novos as (
    select bruto.*
    from {{ source('bronze_raw', entidade) }} as bruto
    {% if is_incremental() %}
    {#
        Incremento por arquivo, não por _ingerido_em. _ingerido_em vem de current_timestamp()
        no COPY INTO e pode repetir entre cargas; com "> max(_ingerido_em)" as linhas que
        empatassem com o máximo seriam puladas em silêncio. COPY INTO comita arquivo por
        arquivo, então "arquivo nunca visto" é o recorte exato e idempotente.
    #}
    left anti join (select distinct _arquivo_origem from {{ this }}) as visto
        on bruto._arquivo_origem = visto._arquivo_origem
    {% endif %}
),

parseado as (
    select
        from_json(_json, '{{ contrato_schema(entidade) }}') as r,
        _arquivo_origem,
        _ingerido_em
    from novos
    where trim(_json) <> ''
)

select
    r.*,
    _arquivo_origem,
    _ingerido_em
from parseado
{% endmacro %}
