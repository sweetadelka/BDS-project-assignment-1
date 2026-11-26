-- =====================================================================
--  PetCare - Část 2B: Bezpečnost (úlohy 24-32)
--  SQL příkazy spouštět jako superuživatel postgres (pokud není uvedeno jinak).
--  Příkazy shellu a konfigurační soubory jsou uvedeny v komentářích.
-- =====================================================================

-- ---------------------------------------------------------------- Úloha 24
-- Schéma bds: (a) přesun dat z public, (b) odebrání práva CREATE, (c) přínosy.
-- Vytvoření schématu:
CREATE SCHEMA bds AUTHORIZATION postgres;

-- (a) Přesun všech tabulek, pohledů, funkcí a procedur z public do bds (sekvence SERIAL sloupců se přesunou automaticky s tabulkou):
DO $$
DECLARE r record;
BEGIN
    FOR r IN SELECT c.relname, c.relkind
             FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
             WHERE n.nspname = 'public' AND c.relkind IN ('r', 'v', 'm')
    LOOP
        EXECUTE format('ALTER %s public.%I SET SCHEMA bds',
                       CASE r.relkind WHEN 'r' THEN 'TABLE' WHEN 'v' THEN 'VIEW'
                                      ELSE 'MATERIALIZED VIEW' END, r.relname);
    END LOOP;
    -- vlastní funkce a procedury (ne ty, které patří rozšířením pgcrypto/unaccent)
    FOR r IN SELECT p.oid::regprocedure AS sig, p.prokind
             FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
             WHERE n.nspname = 'public'
               AND NOT EXISTS (SELECT 1 FROM pg_depend d
                               WHERE d.objid = p.oid AND d.deptype = 'e')
    LOOP
        EXECUTE format('ALTER %s %s SET SCHEMA bds',
                       CASE r.prokind WHEN 'p' THEN 'PROCEDURE' ELSE 'FUNCTION' END, r.sig);
    END LOOP;
END $$;

-- výchozí cesta hledání objektů, aby fungovaly i nekvalifikované názvy
ALTER DATABASE petcare SET search_path = bds, public;

-- Kontrola - v public nezůstala žádná tabulka, v bds jsou všechny:
SELECT schemaname, COUNT(*) AS tables
FROM pg_tables
WHERE schemaname IN ('public', 'bds')
GROUP BY schemaname;

-- (b) Odebrání práva CREATE ve schématu public všem uživatelům (role PUBLIC):
REVOKE CREATE ON SCHEMA public FROM PUBLIC;
SELECT nspname, nspacl FROM pg_namespace WHERE nspname IN ('public', 'bds');

-- ---------------------------------------------------------------- Úloha 25
-- Role bds-app a bds-script: (a) DML práva bez citlivých sloupců, (b) sekvence, (c) připojení, (d) bds-script jen čtení.
-- Vytvoření rolí (název s pomlčkou musí být v uvozovkách):
CREATE ROLE "bds-app"    LOGIN PASSWORD 'BdsApp#2026';
CREATE ROLE "bds-script" LOGIN PASSWORD 'BdsScript#2026';

-- (a) bds-app: SELECT, INSERT, UPDATE, DELETE na tabulky v bds; z tabulky employee nesmí vidět plat ani účet:
GRANT USAGE ON SCHEMA bds TO "bds-app";
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA bds TO "bds-app";

-- sloupcová práva: nejdřív vše odebrat, pak povolit jen bezpečné sloupce
REVOKE ALL ON bds.employee FROM "bds-app";
GRANT SELECT (employee_id, person_id, position_id, clinic_branch_id, hire_date, is_active)
      ON bds.employee TO "bds-app";
REVOKE ALL ON bds.position FROM "bds-app";
GRANT SELECT (position_id, name) ON bds.position TO "bds-app";

-- tabulky vytvořené v budoucnu dostanou práva automaticky
ALTER DEFAULT PRIVILEGES IN SCHEMA bds
    GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO "bds-app";

-- (b) bds-app: plná práva na všechny sekvence v bds (nutné pro INSERT do SERIAL sloupců):
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA bds TO "bds-app";
ALTER DEFAULT PRIVILEGES IN SCHEMA bds GRANT ALL ON SEQUENCES TO "bds-app";

-- (c) Oprávnění k připojení: nikdo kromě vyjmenovaných rolí, omezení počtu spojení:
REVOKE CONNECT, TEMPORARY ON DATABASE petcare FROM PUBLIC;
GRANT CONNECT ON DATABASE petcare TO "bds-app", "bds-script";
ALTER ROLE "bds-app"    CONNECTION LIMIT 50;
ALTER ROLE "bds-script" CONNECTION LIMIT 2;
ALTER ROLE "bds-app"    SET search_path = bds;
ALTER ROLE "bds-script" SET search_path = bds;

-- (d) bds-script: jen čtení vybraných číselníků:
GRANT USAGE ON SCHEMA bds TO "bds-script";
GRANT SELECT ON bds.species, bds.breed, bds.service, bds.medication, bds.diagnosis TO "bds-script";

-- Test jako bds-app - povolené sloupce projdou, plat ne: (připojeno jako bds-app)
SELECT employee_id, person_id, hire_date FROM bds.employee LIMIT 3;
SELECT employee_id, salary FROM bds.employee LIMIT 3;

-- Test jako bds-script - čtení číselníku projde, zápis a jiné tabulky ne: (připojeno jako bds-script)
SELECT COUNT(*) AS medications FROM bds.medication;
UPDATE bds.medication SET unit_price = 0;
SELECT COUNT(*) FROM bds.person;

-- ---------------------------------------------------------------- Úloha 26
-- Šifrování vybraných sloupců rozšířením pgcrypto + dešifrovací SELECT.
-- Zašifrování čísla účtu zaměstnance a smazání nešifrovaného sloupce:
-- klíč se v praxi předává z aplikace (proměnná prostředí / trezor tajemství), ne v SQL souboru
SET app.encryption_key = 'PetCare-Demo-Key-2026';

ALTER TABLE bds.employee ADD COLUMN bank_account_enc BYTEA;
UPDATE bds.employee
SET bank_account_enc = pgp_sym_encrypt(bank_account, current_setting('app.encryption_key'));
ALTER TABLE bds.employee DROP COLUMN bank_account;

SELECT employee_id, left(encode(bank_account_enc, 'hex'), 48) || '…' AS stored_value
FROM bds.employee ORDER BY employee_id LIMIT 3;

-- Dešifrování (jen kdo zná klíč a má právo na sloupec):
SET app.encryption_key = 'PetCare-Demo-Key-2026';
SELECT employee_id,
       pgp_sym_decrypt(bank_account_enc, current_setting('app.encryption_key')) AS bank_account
FROM bds.employee ORDER BY employee_id LIMIT 3;

-- Špatný klíč = data nejsou čitelná:
SELECT pgp_sym_decrypt(bank_account_enc, 'spatny-klic') FROM bds.employee LIMIT 1;

-- ---------------------------------------------------------------- Úloha 27
-- Ukázka Row Level Security.
-- Klient vidí a mění jen svá zvířata, aktivní zaměstnanec vidí všechna:
ALTER TABLE bds.pet ENABLE ROW LEVEL SECURITY;

-- aplikace po přihlášení nastaví: SET app.current_person_id = '<id přihlášené osoby>'
CREATE POLICY pet_owner_read ON bds.pet
    FOR SELECT TO "bds-app"
    USING (owner_id = NULLIF(current_setting('app.current_person_id', true), '')::bigint);

CREATE POLICY pet_owner_update ON bds.pet
    FOR UPDATE TO "bds-app"
    USING      (owner_id = NULLIF(current_setting('app.current_person_id', true), '')::bigint)
    WITH CHECK (owner_id = NULLIF(current_setting('app.current_person_id', true), '')::bigint);

CREATE POLICY pet_staff_all ON bds.pet
    FOR ALL TO "bds-app"
    USING (EXISTS (SELECT 1 FROM bds.employee e
                   WHERE e.person_id = NULLIF(current_setting('app.current_person_id', true), '')::bigint
                     AND e.is_active));

-- Test jako bds-app: (připojeno jako bds-app)
-- nikdo přihlášený = nic
SELECT COUNT(*) AS visible_without_login FROM bds.pet;

-- přihlášený klient 17
SET app.current_person_id = '17';
SELECT pet_id, name, owner_id FROM bds.pet ORDER BY pet_id;
UPDATE bds.pet SET weight_kg = weight_kg WHERE owner_id <> 17;   -- cizí zvířata: 0 řádků

-- přihlášená veterinářka (osoba 2)
SET app.current_person_id = '2';
SELECT COUNT(*) AS visible_for_vet FROM bds.pet;

-- Vlastník tabulky (postgres) RLS obchází, proto aplikace nikdy nepoužívá superuživatele:
SELECT COUNT(*) AS visible_for_owner FROM bds.pet;
SELECT policyname, cmd, roles FROM pg_policies WHERE tablename = 'pet';

-- ---------------------------------------------------------------- Úloha 28
-- pg_hba.conf: (a) funkce a konfigurace, (b) omezení připojení pro bds-app, bds-script a postgres.
-- Kde je soubor a jak vypadal výchozí stav (Docker image):
-- $ SHOW hba_file;   -- v psql
-- $ grep -v '^#' /var/lib/postgresql/data/pg_hba.conf

-- (b) Nový pg_hba.conf:
-- soubor /var/lib/postgresql/data/pg_hba.conf:
--   # PetCare - pg_hba.conf (úloha 28)
--   # Pravidla se vyhodnocují shora dolů, použije se PRVNÍ vyhovující řádek.
--   # TYPE    DATABASE   USER         ADDRESS          METHOD
--   # superuživatel postgres: jen přes lokální unixový socket, ověření podle OS uživatele
--   local     all        postgres                      peer
--   # aplikace: localhost + aplikační server 10.0.5.20
--   host      petcare    bds-app      127.0.0.1/32     scram-sha-256
--   host      petcare    bds-app      ::1/128          scram-sha-256
--   host      petcare    bds-app      10.0.5.20/32     scram-sha-256
--   # skripty: výhradně z localhostu
--   host      petcare    bds-script   127.0.0.1/32     scram-sha-256
--   host      petcare    bds-script   ::1/128          scram-sha-256
--   # vše ostatní výslovně odmítnout
--   local     all        all                           reject
--   host      all        all          0.0.0.0/0        reject
--   host      all        all          ::/0             reject

-- Načtení změn bez restartu a kontrola, jak server soubor pochopil:
SELECT pg_reload_conf();
SELECT line_number AS line, type, database, user_name, address, auth_method, error
FROM pg_hba_file_rules ORDER BY line_number;

-- Test: bds-app i bds-script z localhostu projdou; z jiné adresy (IP kontejneru) jsou odmítnuti:
-- $ psql -h 127.0.0.1 -U bds-app    -d petcare -c 'SELECT current_user'
-- $ psql -h 127.0.0.1 -U bds-script -d petcare -c 'SELECT current_user'
-- $ psql -h $(hostname -i) -U bds-script -d petcare     # jiná IP adresa
-- $ psql -h $(hostname -i) -U bds-app    -d petcare     # není aplikační server

-- ---------------------------------------------------------------- Úloha 29
-- Audit: auditní tabulka, trigger pro INSERT/UPDATE/DELETE, výhody a omezení; pgaudit.
-- Auditní tabulka a obecná triggerová funkce:
CREATE TABLE bds.audit_log (
    audit_id    BIGSERIAL   PRIMARY KEY,
    table_name  VARCHAR(63) NOT NULL,
    operation   VARCHAR(10) NOT NULL,
    record_id   TEXT,
    changed_by  VARCHAR(63) NOT NULL DEFAULT session_user,
    changed_at  TIMESTAMP   NOT NULL DEFAULT now(),
    old_values  JSONB,
    new_values  JSONB
);
-- auditní záznamy nesmí aplikace číst ani měnit (default privileges by je jinak přidělily)
REVOKE ALL ON bds.audit_log FROM "bds-app";

CREATE OR REPLACE FUNCTION bds.audit_trigger()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER                       -- zapisuje s právy vlastníka, ne aplikace
SET search_path = bds, pg_temp
AS $$
DECLARE
    v_old JSONB := CASE WHEN TG_OP IN ('UPDATE', 'DELETE') THEN to_jsonb(OLD) END;
    v_new JSONB := CASE WHEN TG_OP IN ('INSERT', 'UPDATE') THEN to_jsonb(NEW) END;
BEGIN
    INSERT INTO audit_log (table_name, operation, record_id, old_values, new_values)
    VALUES (TG_TABLE_NAME, TG_OP,
            COALESCE(v_new, v_old) ->> (TG_ARGV[0]),     -- název PK sloupce z parametru
            v_old, v_new);
    RETURN COALESCE(NEW, OLD);
END;
$$;

CREATE TRIGGER pet_audit     AFTER INSERT OR UPDATE OR DELETE ON bds.pet
    FOR EACH ROW EXECUTE FUNCTION bds.audit_trigger('pet_id');
CREATE TRIGGER invoice_audit AFTER INSERT OR UPDATE OR DELETE ON bds.invoice
    FOR EACH ROW EXECUTE FUNCTION bds.audit_trigger('invoice_id');
CREATE TRIGGER payment_audit AFTER INSERT OR UPDATE OR DELETE ON bds.payment
    FOR EACH ROW EXECUTE FUNCTION bds.audit_trigger('payment_id');

-- Aplikace provede změny (jako bds-app, přihlášená veterinářka): (připojeno jako bds-app)
SET app.current_person_id = '2';
INSERT INTO pet (owner_id, breed_id, name, weight_kg) VALUES (17, 9, 'Mourek', 4.2) RETURNING pet_id;
UPDATE pet SET weight_kg = 4.6 WHERE name = 'Mourek';
DELETE FROM pet WHERE name = 'Mourek';

-- Výpis auditu (jako postgres) a pokus aplikace audit číst:
SELECT audit_id, table_name, operation, record_id, changed_by,
       old_values ->> 'weight_kg' AS old_weight, new_values ->> 'weight_kg' AS new_weight
FROM bds.audit_log ORDER BY audit_id;

SELECT COUNT(*) FROM bds.audit_log;

-- pgaudit - instalace balíčku a načtení knihovny při startu serveru:
-- $ apt-get install -y postgresql-17-pgaudit
-- $ psql -c "ALTER SYSTEM SET shared_preload_libraries = 'pgaudit';"
-- $ restart PostgreSQL

-- Zapnutí pgaudit: logovat zápisy, DDL a změny rolí:
CREATE EXTENSION IF NOT EXISTS pgaudit;
ALTER SYSTEM SET pgaudit.log = 'write, ddl, role';
ALTER SYSTEM SET pgaudit.log_relation = on;
SELECT pg_reload_conf();

SET app.current_person_id = '2';
UPDATE pet SET weight_kg = weight_kg WHERE pet_id = 1;

-- Záznam v logu serveru:
-- $ grep AUDIT postgresql.log

-- ---------------------------------------------------------------- Úloha 30
-- Hardening: (a) logování přes ALTER SYSTEM, (b) SSL/TLS.
-- (a) Nastavení logování (ukládá se do postgresql.auto.conf):
ALTER SYSTEM SET log_destination            = 'stderr';
ALTER SYSTEM SET logging_collector          = on;
ALTER SYSTEM SET log_filename               = 'postgresql-%Y-%m-%d_%H%M%S.log';
ALTER SYSTEM SET log_file_mode              = '0640';
ALTER SYSTEM SET log_truncate_on_rotation   = off;
ALTER SYSTEM SET log_min_messages           = 'warning';
ALTER SYSTEM SET log_min_error_statement    = 'error';
ALTER SYSTEM SET log_connections            = on;
ALTER SYSTEM SET log_disconnections         = on;
ALTER SYSTEM SET log_statement              = 'ddl';

-- Po restartu (logging_collector vyžaduje restart) - kontrola hodnot:
SELECT name, setting, context
FROM pg_settings
WHERE name IN ('log_destination','logging_collector','log_filename','log_file_mode',
               'log_truncate_on_rotation','log_min_messages','log_min_error_statement',
               'log_connections','log_disconnections','log_statement')
ORDER BY name;

-- Obsah postgresql.auto.conf a vzniklý soubor logu:
-- $ cat $PGDATA/postgresql.auto.conf
-- $ ls -l $PGDATA/log/
-- $ tail $PGDATA/log/postgresql-*.log

-- (b) SSL: vytvoření certifikátu (zde self-signed; v produkci od certifikační autority):
-- $ openssl req -new -x509 -days 365 -nodes -subj '/CN=db.petcare.local' \
-- $         -keyout $PGDATA/server.key -out $PGDATA/server.crt
-- $ chmod 600 $PGDATA/server.key

-- Zapnutí SSL a minimální verze TLS:
ALTER SYSTEM SET ssl = on;
ALTER SYSTEM SET ssl_cert_file = 'server.crt';
ALTER SYSTEM SET ssl_key_file  = 'server.key';
ALTER SYSTEM SET ssl_min_protocol_version = 'TLSv1.2';
SELECT pg_reload_conf();

-- pg_hba.conf: aplikace se smí připojit jen šifrovaně (hostssl místo host):
-- soubor /var/lib/postgresql/data/pg_hba.conf:
--   # PetCare - pg_hba.conf (úloha 28 + 30b: aplikace jen přes SSL)
--   # Pravidla se vyhodnocují shora dolů, použije se PRVNÍ vyhovující řádek.
--   # TYPE    DATABASE   USER         ADDRESS          METHOD
--   # superuživatel postgres: jen přes lokální unixový socket, ověření podle OS uživatele
--   local     all        postgres                      peer
--   # aplikace: localhost + aplikační server 10.0.5.20
--   hostssl   petcare    bds-app      127.0.0.1/32     scram-sha-256
--   hostssl   petcare    bds-app      ::1/128          scram-sha-256
--   hostssl   petcare    bds-app      10.0.5.20/32     scram-sha-256
--   # skripty: výhradně z localhostu
--   host      petcare    bds-script   127.0.0.1/32     scram-sha-256
--   host      petcare    bds-script   ::1/128          scram-sha-256
--   # vše ostatní výslovně odmítnout
--   local     all        all                           reject
--   host      all        all          0.0.0.0/0        reject
--   host      all        all          ::/0             reject

-- Test: připojení s SSL projde, bez SSL je odmítnuto:
-- $ psql "host=127.0.0.1 dbname=petcare user=bds-app sslmode=require" \
-- $      -c 'SELECT ssl, version, cipher FROM pg_stat_ssl WHERE pid = pg_backend_pid()'
-- $ psql "host=127.0.0.1 dbname=petcare user=bds-app sslmode=disable"

-- ---------------------------------------------------------------- Úloha 31
-- Datový adresář na samostatném úložišti (/data/postgres), PGDATA, tablespaces.
-- Aktuální umístění dat a konfigurace:
SHOW data_directory;
SHOW config_file;

-- Ukázka 1 - PGDATA: nový server s daty v /data/postgres (svazek = samostatné úložiště):
-- $ docker volume create petcare_storage
-- $ docker run -d --name petcare-pg-data -e POSTGRES_PASSWORD=*** \
-- $     -e PGDATA=/data/postgres -v petcare_storage:/data postgres:17
-- $ psql -c 'SHOW data_directory'

-- Ukázka 2 - tablespace: tabulka návštěv na rychlejším disku (/mnt/fast_storage):
-- $ mkdir -p /mnt/fast_storage/petcare && chown postgres:postgres /mnt/fast_storage/petcare

CREATE TABLESPACE fast_storage LOCATION '/mnt/fast_storage/petcare';
ALTER TABLE bds.appointment SET TABLESPACE fast_storage;
ALTER INDEX bds.idx_appointment_scheduled_at SET TABLESPACE fast_storage;

SELECT spcname, pg_tablespace_location(oid) AS location,
       pg_size_pretty(pg_tablespace_size(oid)) AS size
FROM pg_tablespace ORDER BY spcname;
SELECT tablename, tablespace FROM pg_tables WHERE schemaname = 'bds' AND tablespace IS NOT NULL;

-- ---------------------------------------------------------------- Úloha 32
-- Optimalizace výkonu: (a) konfigurace z pgtune (PG 17, Linux, Web, 32 GB, 4 CPU, 150 spojení, HDD), (b) vysvětlení.
-- (a) Výstup pgtune.leopard.in.ua pro zadané parametry (soubor config/postgresql_pgtune.conf):
-- soubor /etc/postgresql/postgresql_pgtune.conf:
--   # DB Version: 17
--   # OS Type: linux
--   # DB Type: web
--   # Total Memory (RAM): 32 GB
--   # CPUs num: 4
--   # Connections num: 150
--   # Data Storage: hdd
--   
--   max_connections = 150                     # restart required
--   shared_buffers = 8GB                      # restart required
--   effective_cache_size = 24GB
--   maintenance_work_mem = 2GB
--   wal_buffers = 16MB                        # restart required
--   random_page_cost = 4
--   effective_io_concurrency = 2
--   maintenance_io_concurrency = 2
--   work_mem = 53MB
--   huge_pages = try
--   min_wal_size = 1GB
--   max_wal_size = 4GB                        # needs free disk space
--   max_worker_processes = 8                  # restart required
--   max_parallel_workers_per_gather = 2
--   max_parallel_workers = 4
--   max_parallel_maintenance_workers = 2
--   jit = off
--   wal_compression = lz4
--   autovacuum_work_mem = 1GB

