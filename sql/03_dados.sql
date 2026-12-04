-- Carga de demonstração: execute uma vez, como administrador, após 01 e 02.
BEGIN;
SET search_path = reservas, public;
SET TIME ZONE 'America/Fortaleza';
INSERT INTO usuario(nome, matricula, email) VALUES
('Ana Souza', '2026001', 'ana@exemplo.edu'),
('Bruno Lima', '2026002', 'bruno@exemplo.edu'),
('Carla Santos', '2026003', 'carla@exemplo.edu');
INSERT INTO usuario(nome, matricula, email)
SELECT 'Aluno ' || g, 'MAT' || g, 'aluno' || g || '@exemplo.edu'
FROM generate_series(4, 100) g;
INSERT INTO sala(nome, tipo, capacidade) VALUES
('Sala 101', 'SALA', 30), ('Sala 102', 'SALA', 40),
('Laboratório 1', 'LABORATORIO', 20), ('Laboratório 2', 'LABORATORIO', 25),
('Sala 201', 'SALA', 50), ('Sala 202', 'SALA', 35),
('Sala 203', 'SALA', 30), ('Sala 204', 'SALA', 30),
('Sala 205', 'SALA', 40), ('Sala 206', 'SALA', 40);
INSERT INTO recurso(nome) VALUES ('Projetor'), ('Computador'), ('Quadro');
INSERT INTO sala_recurso(sala_id, recurso_id, quantidade)
SELECT id, 3, 1 FROM sala;
INSERT INTO sala_recurso(sala_id, recurso_id, quantidade) VALUES
(1, 1, 1), (2, 1, 1), (3, 1, 1), (3, 2, 20), (4, 2, 25);

-- 10 salas x 250 dias x 4 horários = 10.000 reservas sem sobreposição.
-- Datas passadas: só o administrador faz a carga; a função pública exige futuro.
SELECT setseed(0.42);
INSERT INTO reserva(usuario_id, sala_id, periodo, participantes, finalidade, status)
SELECT 1 + floor(random() * 100)::integer, s.id,
       tstzrange(
           (current_date - 250 + d + time '08:00') + h * interval '3 hours',
           (current_date - 250 + d + time '10:00') + h * interval '3 hours', '[)'),
       1 + floor(random() * s.capacidade)::integer,
       CASE WHEN s.tipo = 'LABORATORIO' THEN 'Aula prática' ELSE 'Grupo de estudo' END,
       CASE WHEN random() < 0.10 THEN 'CANCELADA'::status_reserva
            ELSE 'ATIVA'::status_reserva END
FROM sala s CROSS JOIN generate_series(0, 249) d CROSS JOIN generate_series(0, 3) h;

-- Reserva futura pequena para o menu da apresentação.
SELECT criar_reserva(1, 1, (current_date + 1 + time '09:00') AT TIME ZONE 'America/Fortaleza',
    (current_date + 1 + time '10:00') AT TIME ZONE 'America/Fortaleza', 5, 'Estudo de banco de dados');
REFRESH MATERIALIZED VIEW mv_ocupacao_mensal;
COMMIT;

