select i.item_id
from {{ ref('int_itens_tributados') }} as i
where i.valor_total_item_cent <>
    i.valor_liquido_cent + i.icms_st_cent + i.ipi_cent
    + case
        when i.data_emissao >= date'2027-01-01' and i.emitente_regular
            then i.cbs_cent + i.ibs_uf_cent + i.ibs_mun_cent + i.is_cent
        else 0
    end
