-- Execute em um banco NOVO, como administrador. Não apaga dados existentes.
BEGIN;
CREATE EXTENSION IF NOT EXISTS btree_gist;
CREATE SCHEMA reservas;
SET search_path = reservas, public;
SET TIME ZONE 'America/Fortaleza';

CREATE TYPE status_reserva AS ENUM ('ATIVA', 'CANCELADA');

CREATE TABLE usuario (
    id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nome text NOT NULL CHECK (length(trim(nome)) > 0),
    matricula varchar(20) NOT NULL UNIQUE,
    email text NOT NULL UNIQUE
);
CREATE TABLE sala (
    id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nome text NOT NULL UNIQUE,
    tipo text NOT NULL CHECK (tipo IN ('SALA', 'LABORATORIO')),
    capacidade integer NOT NULL CHECK (capacidade > 0)
);
CREATE TABLE recurso (
    id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nome text NOT NULL UNIQUE
);
CREATE TABLE sala_recurso (
    sala_id integer REFERENCES sala(id) ON DELETE CASCADE,
    recurso_id integer REFERENCES recurso(id) ON DELETE RESTRICT,
    quantidade integer NOT NULL CHECK (quantidade > 0),
    PRIMARY KEY (sala_id, recurso_id)
);
CREATE TABLE reserva (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    usuario_id integer NOT NULL REFERENCES usuario(id) ON DELETE RESTRICT,
    sala_id integer NOT NULL REFERENCES sala(id) ON DELETE RESTRICT,
    periodo tstzrange NOT NULL,
    participantes integer NOT NULL CHECK (participantes > 0),
    finalidade text NOT NULL CHECK (length(trim(finalidade)) BETWEEN 1 AND 200),
    status status_reserva NOT NULL DEFAULT 'ATIVA',
    criada_em timestamptz NOT NULL DEFAULT current_timestamp,
    CONSTRAINT periodo_valido CHECK (
        NOT isempty(periodo) AND NOT lower_inf(periodo) AND NOT upper_inf(periodo)
        AND isfinite(lower(periodo)) AND isfinite(upper(periodo))
        AND lower_inc(periodo) AND NOT upper_inc(periodo)
        AND lower(periodo) < upper(periodo)
    ),
    CONSTRAINT sem_conflito EXCLUDE USING gist (
        sala_id WITH =, periodo WITH &&
    ) WHERE (status = 'ATIVA')
);
CREATE TABLE log_reserva (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    reserva_id bigint NOT NULL REFERENCES reserva(id) ON DELETE RESTRICT,
    operacao text NOT NULL CHECK (operacao IN ('INSERCAO', 'ALTERACAO', 'CANCELAMENTO')),
    ocorrido_em timestamptz NOT NULL DEFAULT clock_timestamp(),
    autor_banco text NOT NULL DEFAULT session_user,
    dados_antes jsonb,
    dados_depois jsonb NOT NULL
);

-- Regra escolhida: duração máxima de 4 horas. Capacidade também fica no banco.
CREATE FUNCTION validar_reserva() RETURNS trigger
LANGUAGE plpgsql SET search_path = reservas, pg_temp AS $$
DECLARE capacidade_sala integer;
BEGIN
    IF NEW.status = 'ATIVA' THEN
        IF upper(NEW.periodo) - lower(NEW.periodo) > interval '4 hours' THEN
            RAISE EXCEPTION 'A reserva pode durar no máximo 4 horas.';
        END IF;
        SELECT capacidade INTO capacidade_sala FROM sala WHERE id = NEW.sala_id;
        IF capacidade_sala IS NULL THEN
            RAISE EXCEPTION 'Sala não encontrada.';
        END IF;
        IF NEW.participantes > capacidade_sala THEN
            RAISE EXCEPTION 'A sala comporta no máximo % participantes.', capacidade_sala;
        END IF;
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_validar_reserva BEFORE INSERT OR UPDATE ON reserva
FOR EACH ROW EXECUTE FUNCTION validar_reserva();

CREATE FUNCTION auditar_reserva() RETURNS trigger
LANGUAGE plpgsql SET search_path = reservas, pg_temp AS $$
DECLARE acao text;
BEGIN
    IF TG_OP = 'INSERT' THEN
        acao := 'INSERCAO';
    ELSIF OLD.status <> NEW.status AND NEW.status = 'CANCELADA' THEN
        acao := 'CANCELAMENTO';
    ELSE
        acao := 'ALTERACAO';
    END IF;
    INSERT INTO log_reserva(reserva_id, operacao, dados_antes, dados_depois)
    VALUES (NEW.id, acao,
        CASE WHEN TG_OP = 'UPDATE' THEN to_jsonb(OLD) ELSE NULL END, to_jsonb(NEW));
    RETURN NEW;
END;
$$;
CREATE TRIGGER trg_auditar_reserva AFTER INSERT OR UPDATE ON reserva
FOR EACH ROW EXECUTE FUNCTION auditar_reserva();
COMMIT;

