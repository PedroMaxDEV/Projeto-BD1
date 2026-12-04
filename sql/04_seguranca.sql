-- Administrador é dono dos objetos. app_reservas NÃO é dona de tabelas/funções.
BEGIN;
DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'app_reservas') THEN
        CREATE ROLE app_reservas LOGIN;
    END IF;
END $$;
REVOKE ALL ON SCHEMA reservas FROM PUBLIC;
GRANT USAGE ON SCHEMA reservas TO app_reservas;
REVOKE ALL ON ALL TABLES IN SCHEMA reservas FROM PUBLIC, app_reservas;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA reservas FROM PUBLIC, app_reservas;
REVOKE EXECUTE ON ALL FUNCTIONS IN SCHEMA reservas FROM PUBLIC, app_reservas;
GRANT SELECT ON reservas.v_agenda_dia, reservas.v_reservas_usuario,
    reservas.v_ocupacao_mensal, reservas.mv_ocupacao_mensal TO app_reservas;
GRANT EXECUTE ON FUNCTION reservas.criar_reserva(integer, integer, timestamptz, timestamptz, integer, text),
    reservas.cancelar_reserva(bigint, integer), reservas.taxa_ocupacao(integer, date) TO app_reservas;
ALTER DEFAULT PRIVILEGES IN SCHEMA reservas REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC;
-- Configurar a senha por \password app_reservas no psql. Não há senha no código.
COMMIT;

