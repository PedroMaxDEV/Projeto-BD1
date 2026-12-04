"""Menu simples. As regras ficam no PostgreSQL; aqui só há entrada e saída."""
import getpass
import os

import psycopg


def mostrar(cursor):
    colunas = [coluna.name for coluna in cursor.description]
    linhas = cursor.fetchall()
    if not linhas:
        print("Nenhum resultado.")
        return
    print(" | ".join(colunas))
    for linha in linhas:
        print(" | ".join(str(valor) for valor in linha))


def main():
    print("RESERVA DE SALAS E LABORATÓRIOS")
    print("Horários de Fortaleza. Informe datas como AAAA-MM-DD HH:MM.")
    print("Amostra: alunos 1=Ana, 2=Bruno, 3=Carla; salas 1 a 10 (ver README.md).")
    # DATABASE_URL é opcional. Por padrão, pede a senha sem exibi-la.
    conexao = os.getenv("DATABASE_URL")
    if conexao:
        banco = psycopg.connect(conexao)
    else:
        banco = psycopg.connect(
            host=os.getenv("PGHOST", "localhost"),
            port=os.getenv("PGPORT", "5432"),
            dbname=os.getenv("PGDATABASE", "reservas_db"),
            user="app_reservas", password=getpass.getpass("Senha de app_reservas: "),
        )
    with banco:
        # A conexão padrão usa a role app_reservas.
        with banco.cursor() as cur:
            cur.execute("SET TIME ZONE 'America/Fortaleza'")
        banco.commit()
        while True:
            print("\n1 - Agenda de uma sala em um dia")
            print("2 - Criar reserva")
            print("3 - Cancelar reserva")
            print("4 - Ocupação das salas no mês")
            print("0 - Sair")
            opcao = input("Opção: ").strip()
            if opcao == "0":
                break
            try:
                # Cada operação é uma transação: sucesso confirma, erro desfaz.
                with banco.transaction():
                    with banco.cursor() as cur:
                        if opcao == "1":
                            sala = int(input("ID da sala: "))
                            dia = input("Dia (AAAA-MM-DD): ")
                            # Interseção inclui reservas que atravessam meia-noite.
                            cur.execute("""
                                SELECT * FROM reservas.v_agenda_dia
                                WHERE sala_id = %s AND inicio < (%s::date + 1)::timestamptz
                                  AND fim > %s::date::timestamptz ORDER BY inicio
                            """, (sala, dia, dia))
                            mostrar(cur)
                        elif opcao == "2":
                            aluno = int(input("ID do aluno: "))
                            sala = int(input("ID da sala: "))
                            inicio = input("Início (AAAA-MM-DD HH:MM): ")
                            fim = input("Fim (AAAA-MM-DD HH:MM): ")
                            quantidade = int(input("Participantes: "))
                            finalidade = input("Finalidade: ")
                            cur.execute("""
                                SELECT reservas.criar_reserva(
                                    %s, %s, %s::timestamptz, %s::timestamptz, %s, %s)
                            """, (aluno, sala, inicio, fim, quantidade, finalidade))
                            print("Reserva criada. ID:", cur.fetchone()[0])
                        elif opcao == "3":
                            reserva = int(input("ID da reserva: "))
                            aluno = int(input("ID do aluno responsável: "))
                            cur.execute("SELECT reservas.cancelar_reserva(%s, %s)", (reserva, aluno))
                            print("Reserva cancelada.")
                        elif opcao == "4":
                            mes = input("Mês (AAAA-MM): ") + "-01"
                            # A view calcula no banco a taxa atual, sem snapshot desatualizado.
                            cur.execute("""
                                SELECT sala_id, sala, mes, taxa_percentual
                                FROM reservas.v_ocupacao_mensal
                                WHERE mes = %s::date ORDER BY sala_id
                            """, (mes,))
                            mostrar(cur)
                            print("Relatório disponível de 24 meses atrás a 24 meses à frente.")
                        else:
                            print("Opção inválida.")
            except psycopg.Error as erro:
                print("Banco:", erro.diag.message_primary or str(erro))
            except ValueError:
                print("Os identificadores e a quantidade devem ser números inteiros.")


if __name__ == "__main__":
    try:
        main()
    except psycopg.Error as erro:
        print("Não foi possível acessar o banco:", erro.diag.message_primary or str(erro))
    except (KeyboardInterrupt, EOFError):
        print("\nPrograma encerrado.")
