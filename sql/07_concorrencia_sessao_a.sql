-- Abra DOIS terminais psql conectados com app_reservas ao MESMO banco.
-- A: execute este arquivo, mas NÃO confirme ainda.
BEGIN;
SET LOCAL TIME ZONE 'America/Fortaleza';
SELECT reservas.criar_reserva(1, 8,
    (current_date + 20 + time '10:00') AT TIME ZONE 'America/Fortaleza',
    (current_date + 20 + time '11:00') AT TIME ZONE 'America/Fortaleza',
    5, 'Concorrência manual A');
-- Depois que a sessão B estiver aguardando, digite COMMIT; aqui.
-- Anote o ID acima. No final, cancele pela função para repetir a demonstração.

