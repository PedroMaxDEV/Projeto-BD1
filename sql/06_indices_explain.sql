-- Execute como administrador após a carga; rodar novamente só recria estes índices.
-- GiST da EXCLUDE permanece: ele é obrigatório para integridade, não é um dos dois abaixo.
SET search_path = reservas, public;
SET TIME ZONE 'America/Fortaleza';
DROP INDEX IF EXISTS idx_reserva_usuario;
DROP INDEX IF EXISTS idx_reserva_inicio;
ANALYZE reserva;
\echo ANTES - historico do aluno
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, periodo, status FROM reserva WHERE usuario_id = 42;
\echo ANTES - reservas do dia
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, sala_id FROM reserva
WHERE lower(periodo) >= current_date - 200
  AND lower(periodo) < current_date - 199;

CREATE INDEX idx_reserva_usuario ON reserva(usuario_id);
CREATE INDEX idx_reserva_inicio ON reserva((lower(periodo)));
ANALYZE reserva;
\echo DEPOIS - historico do aluno
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, periodo, status FROM reserva WHERE usuario_id = 42;
\echo DEPOIS - reservas do dia
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, sala_id FROM reserva
WHERE lower(periodo) >= current_date - 200
  AND lower(periodo) < current_date - 199;

