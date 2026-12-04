# Reserva de Salas e Laboratórios

Banco de Dados 1 - 2026.2  
Integrantes: Pedro Max Lima da Silva e Carlos Eduardo dos Santos Rocha.

Programa no terminal para consultar agenda, criar e cancelar reservas e ver a ocupação mensal. As regras ficam no PostgreSQL.

## Como executar

Requisitos: Python 3.10 ou superior e PostgreSQL 17 com `btree_gist`.

Instale a dependência Python:

```powershell
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
```

Abra o SQL Shell (psql) como administrador, na pasta do projeto, e execute:

```sql
CREATE DATABASE reservas_db WITH TEMPLATE template0 ENCODING 'UTF8';
\c reservas_db
\set ON_ERROR_STOP on
\i sql/01_estrutura.sql
\i sql/02_funcoes_views.sql
\i sql/03_dados.sql
\i sql/04_seguranca.sql
\i sql/06_indices_explain.sql
\password app_reservas
\q
```

Use um banco novo. Os arquivos de estrutura e carga devem ser executados uma vez. No psql, `\cd 'C:/caminho/da/pasta/do/projeto'` permite ajustar a pasta antes de usar `\i`.

Depois, no PowerShell, execute e informe a senha de `app_reservas`:

```powershell
.\.venv\Scripts\python.exe app.py
```

Padrão de conexão: localhost, porta 5432, banco reservas_db. Para mudar, use as variáveis PGHOST, PGPORT e PGDATABASE.

## Demonstração

Alunos: 1 = Ana, 2 = Bruno, 3 = Carla. Sala 1: capacidade 30; sala 2: capacidade 40. A carga tem uma reserva para amanhã na sala 1, das 09h às 10h. Datas: AAAA-MM-DD HH:MM; mês: AAAA-MM; horário de Fortaleza.

O [relatório](relatorio.pdf) reúne os dois DER, a 3FN, as explicações e as evidências. As cinco consultas estão no SQL 05. Os SQL 07 e 08 contêm o roteiro da disputa de horário em duas sessões.
