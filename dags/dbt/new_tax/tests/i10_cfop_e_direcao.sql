select nf_id
from {{ ref('int_notas_contexto') }}
where left(cfop, 1) <> case
        when tipo = 'entrada' then case when uf_origem = uf_destino then '1' else '2' end
        else case when uf_origem = uf_destino then '5' else '6' end
    end
   or (tipo = 'entrada' and (emitente_tipo <> 'fornecedor' or destinatario_tipo <> 'proprio'))
   or (tipo = 'saida' and (emitente_tipo <> 'proprio' or destinatario_tipo <> 'cliente'))
