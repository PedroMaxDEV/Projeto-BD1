SET search_path = reservas, public;
SET TIME ZONE 'America/Fortaleza';

-- 1. JOIN: recursos disponíveis em cada sala. Inclui sala sem recurso.
SELECT s.nome AS sala, r.nome AS recurso, sr.quantidade
FROM sala s LEFT JOIN sala_recurso sr ON sr.sala_id = s.id
LEFT JOIN recurso r ON r.id = sr.recurso_id ORDER BY s.nome, r.nome;

-- 2. GROUP BY e HAVING: alunos com 80 ou mais reservas ativas na carga.
SELECT u.nome, count(*) AS total
FROM usuario u JOIN reserva r ON r.usuario_id = u.id
WHERE r.status = 'ATIVA'
GROUP BY u.id, u.nome HAVING count(*) >= 80 ORDER BY total DESC, u.nome;

-- 3. Subconsulta correlacionada: salas com mais reservas que a média das salas.
SELECT s.nome, (SELECT count(*) FROM reserva r WHERE r.sala_id = s.id AND r.status = 'ATIVA') AS total
FROM sala s WHERE
    (SELECT count(*) FROM reserva r WHERE r.sala_id = s.id AND r.status = 'ATIVA') >
    (SELECT count(*)::numeric / nullif((SELECT count(*) FROM sala), 0)
     FROM reserva WHERE status = 'ATIVA') ORDER BY total DESC;

-- 4. CTE: total de horas ativas por tipo de ambiente.
WITH horas_por_sala AS (
    SELECT sala_id, sum(extract(epoch FROM (upper(periodo) - lower(periodo))))/3600 AS horas
    FROM reserva WHERE status = 'ATIVA' GROUP BY sala_id
)
SELECT s.tipo, round(sum(COALESCE(h.horas, 0)), 2) AS horas
FROM sala s LEFT JOIN horas_por_sala h ON h.sala_id = s.id GROUP BY s.tipo;

-- 5. Window function: ranking das salas no último mês fechado.
SELECT sala, mes, horas_ocupadas, taxa_percentual,
       rank() OVER (ORDER BY horas_ocupadas DESC) AS posicao
FROM mv_ocupacao_mensal
WHERE mes = (date_trunc('month', current_date) - interval '1 month')::date
ORDER BY posicao, sala;

