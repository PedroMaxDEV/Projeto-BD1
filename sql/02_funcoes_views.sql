BEGIN;
SET search_path = reservas, public;
SET TIME ZONE 'America/Fortaleza';

-- SECURITY DEFINER permite executar com a permissão do dono, sem liberar tabelas.
-- search_path fixo evita que objetos de outros schemas sejam usados por engano.
CREATE FUNCTION criar_reserva(
    p_usuario integer, p_sala integer, p_inicio timestamptz,
    p_fim timestamptz, p_participantes integer, p_finalidade text
) RETURNS bigint
LANGUAGE plpgsql SECURITY DEFINER SET search_path = reservas, pg_temp AS $$
DECLARE nova_id bigint;
BEGIN
    IF p_inicio IS NULL OR p_fim IS NULL OR NOT isfinite(p_inicio)
       OR NOT isfinite(p_fim) OR p_fim <= p_inicio THEN
        RAISE EXCEPTION 'Informe início e fim válidos, com fim posterior ao início.';
    END IF;
    IF p_inicio <= current_timestamp THEN
        RAISE EXCEPTION 'A nova reserva deve começar no futuro.';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM usuario WHERE id = p_usuario) THEN
        RAISE EXCEPTION 'Aluno não encontrado.';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM sala WHERE id = p_sala) THEN
        RAISE EXCEPTION 'Sala não encontrada.';
    END IF;
    IF p_participantes IS NULL OR p_participantes <= 0 THEN
        RAISE EXCEPTION 'Informe uma quantidade positiva de participantes.';
    END IF;
    IF p_finalidade IS NULL OR length(trim(p_finalidade)) NOT BETWEEN 1 AND 200 THEN
        RAISE EXCEPTION 'A finalidade deve ter entre 1 e 200 caracteres.';
    END IF;
    INSERT INTO reserva(usuario_id, sala_id, periodo, participantes, finalidade)
    VALUES (p_usuario, p_sala, tstzrange(p_inicio, p_fim, '[)'),
            p_participantes, trim(p_finalidade)) RETURNING id INTO nova_id;
    RETURN nova_id;
EXCEPTION WHEN exclusion_violation THEN
    RAISE EXCEPTION 'A sala já tem uma reserva ativa nesse horário.';
END;
$$;

CREATE FUNCTION cancelar_reserva(p_reserva bigint, p_usuario integer)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER
SET search_path = reservas, pg_temp AS $$
DECLARE atual reserva%ROWTYPE;
BEGIN
    SELECT * INTO atual FROM reserva WHERE id = p_reserva FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Reserva não encontrada.'; END IF;
    IF p_usuario IS NULL OR atual.usuario_id <> p_usuario THEN
        RAISE EXCEPTION 'A reserva pertence a outro aluno.';
    END IF;
    IF atual.status = 'CANCELADA' THEN RAISE EXCEPTION 'A reserva já está cancelada.'; END IF;
    UPDATE reserva SET status = 'CANCELADA' WHERE id = p_reserva;
END;
$$;

-- Todos os horários apresentados e os meses são do fuso America/Fortaleza.
CREATE VIEW v_agenda_dia AS
SELECT r.id AS reserva_id, r.sala_id, s.nome AS sala, u.nome AS aluno,
       lower(r.periodo) AS inicio, upper(r.periodo) AS fim,
       r.participantes, r.finalidade
FROM reserva r JOIN sala s ON s.id = r.sala_id
JOIN usuario u ON u.id = r.usuario_id WHERE r.status = 'ATIVA';

CREATE VIEW v_reservas_usuario AS
SELECT r.id AS reserva_id, r.usuario_id, u.nome AS aluno,
       s.nome AS sala, lower(r.periodo) AS inicio, upper(r.periodo) AS fim,
       r.status, r.finalidade
FROM reserva r JOIN usuario u ON u.id = r.usuario_id
JOIN sala s ON s.id = r.sala_id;

-- Função exata: limita cada reserva ao trecho que pertence ao mês consultado.
-- Denominador: 24h por dia, todos os dias do mês (não há expediente no enunciado).
CREATE FUNCTION taxa_ocupacao(p_sala integer, p_mes date)
RETURNS numeric LANGUAGE plpgsql SECURITY DEFINER
SET search_path = reservas, pg_temp SET TimeZone = 'America/Fortaleza' AS $$
DECLARE inicio_mes timestamptz; fim_mes timestamptz; horas numeric;
BEGIN
    IF p_mes IS NULL THEN RAISE EXCEPTION 'Informe o mês.'; END IF;
    IF NOT EXISTS (SELECT 1 FROM sala WHERE id = p_sala) THEN
        RAISE EXCEPTION 'Sala não encontrada.';
    END IF;
    inicio_mes := date_trunc('month', p_mes::timestamp) AT TIME ZONE 'America/Fortaleza';
    fim_mes := inicio_mes + interval '1 month';
    SELECT COALESCE(sum(extract(epoch FROM (
        least(upper(periodo), fim_mes) - greatest(lower(periodo), inicio_mes)
    ))) / 3600, 0) INTO horas
    FROM reserva WHERE sala_id = p_sala AND status = 'ATIVA'
      AND periodo && tstzrange(inicio_mes, fim_mes, '[)');
    RETURN round(100 * horas / (extract(epoch FROM (fim_mes - inicio_mes))/3600), 2);
END;
$$;

-- Snapshot: carga histórica, mês atual e próximo mês, incluindo salas vazias.
-- Não presume que uma reserva inteira pertence ao mês do seu início.
CREATE MATERIALIZED VIEW mv_ocupacao_mensal AS
WITH limites AS (
    SELECT least(COALESCE(min(lower(periodo)), current_timestamp), current_timestamp) AS menor,
           greatest(COALESCE(max(upper(periodo)), current_timestamp),
                    current_timestamp + interval '1 month') AS maior FROM reserva
), meses AS (
    SELECT g AS inicio, g + interval '1 month' AS fim
    FROM limites, LATERAL generate_series(
        date_trunc('month', menor AT TIME ZONE 'America/Fortaleza') AT TIME ZONE 'America/Fortaleza',
        date_trunc('month', maior AT TIME ZONE 'America/Fortaleza') AT TIME ZONE 'America/Fortaleza',
        interval '1 month') g
), totais AS (
    SELECT s.id AS sala_id, s.nome AS sala,
       (m.inicio AT TIME ZONE 'America/Fortaleza')::date AS mes,
       count(r.id) AS quantidade_reservas,
       COALESCE(sum(extract(epoch FROM (
           least(upper(r.periodo), m.fim) - greatest(lower(r.periodo), m.inicio)
       ))) / 3600, 0) AS horas_ocupadas,
       extract(epoch FROM (m.fim - m.inicio)) / 3600 AS horas_disponiveis
    FROM sala s CROSS JOIN meses m LEFT JOIN reserva r
      ON r.sala_id = s.id AND r.status = 'ATIVA'
      AND r.periodo && tstzrange(m.inicio, m.fim, '[)')
    GROUP BY s.id, s.nome, m.inicio, m.fim
)
SELECT *, round(100 * horas_ocupadas / horas_disponiveis, 2) AS taxa_percentual
FROM totais WITH NO DATA;

-- A consulta do relatório usa uma view sempre atualizada.
-- A materialized view é mantida para análise histórica e comparação.
CREATE VIEW v_ocupacao_mensal AS
SELECT s.id AS sala_id, s.nome AS sala, m::date AS mes,
       taxa_ocupacao(s.id, m::date) AS taxa_percentual
FROM sala s CROSS JOIN generate_series(
    date_trunc('month', current_timestamp AT TIME ZONE 'America/Fortaleza') - interval '24 months',
    date_trunc('month', current_timestamp AT TIME ZONE 'America/Fortaleza') + interval '24 months',
    interval '1 month') m;
COMMIT;

