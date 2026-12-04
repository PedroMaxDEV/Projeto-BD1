-- Execute no segundo terminal enquanto A ainda não fez COMMIT.
BEGIN;
SET LOCAL TIME ZONE 'America/Fortaleza';
SELECT reservas.criar_reserva(2, 8,
    (current_date + 20 + time '10:00') AT TIME ZONE 'America/Fortaleza',
    (current_date + 20 + time '11:00') AT TIME ZONE 'America/Fortaleza',
    5, 'Concorrência manual B');
-- Fica aguardando. Após COMMIT em A: erro de conflito. Digite ROLLBACK; aqui.
-- Se A fizer ROLLBACK, B pode criar: uma transação desfeita não ocupa a sala.

