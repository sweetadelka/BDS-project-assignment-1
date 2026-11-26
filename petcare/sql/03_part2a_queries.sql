-- =====================================================================
--  PetCare - Část 2A: SQL dotazy (úlohy 1-23)
--  Spouští se po 01_schema.sql a 02_data.sql, v pořadí úloh.
-- =====================================================================

-- ---------------------------------------------------------------- Úloha 1
-- Dotaz, který vrátí jen vybrané sloupce z tabulky.
SELECT name, birth_date, weight_kg
FROM pet
ORDER BY name
LIMIT 8;

-- ---------------------------------------------------------------- Úloha 2
-- Dotaz, který najde uživatele/osobu podle e-mailu.
-- Vyhledání osoby podle e-mailu:
SELECT person_id, first_name, last_name, phone
FROM person
WHERE email = 'pavel.seda@email.cz';

-- Totéž, jak to dělá přihlašování - ověří se i heslo proti uloženému hashi:
SELECT ua.username, ua.is_active,
       (ua.password_hash = crypt('Heslo123!', ua.password_hash)) AS password_ok
FROM user_account ua
JOIN person p ON p.person_id = ua.person_id
WHERE p.email = 'pavel.seda@email.cz';

-- ---------------------------------------------------------------- Úloha 3
-- Aspoň jeden dotaz UPDATE, INSERT, DELETE a ALTER TABLE.
-- INSERT - nové zvíře (RETURNING vrátí vložený řádek):
INSERT INTO pet (owner_id, breed_id, name, birth_date, weight_kg, is_neutered, chip_number)
VALUES (91, 2, 'Benny', DATE '2023-05-14', 28.40, TRUE, '203999000000001')
RETURNING pet_id, name, owner_id;

-- UPDATE - zdražení léků bez předpisu o 5 %:
UPDATE medication
SET unit_price = round(unit_price * 1.05, 2)
WHERE requires_prescription = FALSE
RETURNING name, unit_price;

-- DELETE - smazání starých zrušených termínů (bez faktury):
DELETE FROM appointment
WHERE status = 'cancelled'
  AND scheduled_at < now() - INTERVAL '90 days'
RETURNING appointment_id, scheduled_at::date;

-- ALTER TABLE - nový sloupec (použije ho trigger v úloze 21):
ALTER TABLE pet ADD COLUMN updated_at TIMESTAMP;

-- ---------------------------------------------------------------- Úloha 4a
-- WHERE; WHERE s AND; WHERE s OR; WHERE s BETWEEN.
-- WHERE - aktivní zaměstnanci:
SELECT employee_id, person_id, hire_date FROM employee WHERE is_active = TRUE LIMIT 5;

-- WHERE + AND - vykastrovaná zvířata těžší než 25 kg:
SELECT name, weight_kg FROM pet WHERE is_neutered = TRUE AND weight_kg > 25 LIMIT 5;

-- WHERE + OR - návštěvy zrušené nebo nedostavené:
SELECT appointment_id, status FROM appointment
WHERE status = 'cancelled' OR status = 'no_show' LIMIT 5;

-- WHERE + BETWEEN - úkony s cenou 500 až 1000 Kč:
SELECT name, base_price FROM service WHERE base_price BETWEEN 500 AND 1000;

-- ---------------------------------------------------------------- Úloha 4b
-- LIKE; NOT LIKE.
-- LIKE - osoby, jejichž příjmení začíná na „Nov“:
SELECT first_name, last_name FROM person WHERE last_name LIKE 'Nov%' LIMIT 5;

-- NOT LIKE - léky, jejichž název neobsahuje číslo s „mg“:
SELECT name FROM medication WHERE name NOT LIKE '%mg%';

-- ---------------------------------------------------------------- Úloha 4c
-- SUBSTRING; TRIM; CONCAT; COALESCE.
SELECT CONCAT(first_name, ' ', last_name)            AS full_name,
       SUBSTRING(phone FROM 1 FOR 4)                 AS country_code,
       TRIM('  ' || email || '  ')                   AS trimmed_email,
       COALESCE(phone, 'telefon neuveden')           AS phone_or_default
FROM person
WHERE person_id IN (1, 2, 93);

-- ---------------------------------------------------------------- Úloha 4d
-- SUM; MIN; MAX; AVG.
SELECT COUNT(*)                    AS invoices,
       SUM(total_amount)           AS total_revenue,
       MIN(total_amount)           AS cheapest,
       MAX(total_amount)           AS most_expensive,
       ROUND(AVG(total_amount), 2) AS average_invoice
FROM invoice;

-- ---------------------------------------------------------------- Úloha 4e
-- GROUP BY; GROUP BY a HAVING; GROUP BY, HAVING a WHERE.
-- GROUP BY - počet návštěv podle stavu:
SELECT status, COUNT(*) AS cnt FROM appointment GROUP BY status ORDER BY cnt DESC;

-- GROUP BY + HAVING - plemena s více než 6 zvířaty:
SELECT breed_id, COUNT(*) AS pets FROM pet GROUP BY breed_id HAVING COUNT(*) > 6 ORDER BY pets DESC;

-- WHERE + GROUP BY + HAVING - majitelé s více zvířaty těžšími než 5 kg:
SELECT owner_id, COUNT(*) AS heavy_pets
FROM pet
WHERE weight_kg > 5
GROUP BY owner_id
HAVING COUNT(*) >= 2
ORDER BY heavy_pets DESC, owner_id
LIMIT 5;

-- ---------------------------------------------------------------- Úloha 4f
-- UNION ALL / UNION; DISTINCT; COUNT; EXCEPT; INTERSECT.
-- UNION vs. UNION ALL - města osob a poboček:
SELECT 'UNION'     AS op, COUNT(*) FROM (
    SELECT a.city FROM person p JOIN address a ON a.address_id = p.address_id
    UNION
    SELECT a.city FROM clinic_branch b JOIN address a ON a.address_id = b.address_id) t
UNION ALL
SELECT 'UNION ALL' AS op, COUNT(*) FROM (
    SELECT a.city FROM person p JOIN address a ON a.address_id = p.address_id
    UNION ALL
    SELECT a.city FROM clinic_branch b JOIN address a ON a.address_id = b.address_id) t;

-- DISTINCT a COUNT - kolik různých majitelů má zvířata:
SELECT COUNT(*) AS pets, COUNT(DISTINCT owner_id) AS distinct_owners FROM pet;

-- EXCEPT - klienti (majitelé zvířat), kteří nemají uživatelský účet:
SELECT owner_id AS person_id FROM pet
EXCEPT
SELECT person_id FROM user_account
ORDER BY person_id LIMIT 5;

-- INTERSECT - osoby, které jsou zaměstnanci a zároveň majitelé zvířete:
SELECT person_id FROM employee
INTERSECT
SELECT owner_id FROM pet
ORDER BY person_id;

-- ---------------------------------------------------------------- Úloha 4g
-- LEFT JOIN; RIGHT JOIN; FULL OUTER JOIN; NATURAL JOIN.
-- LEFT JOIN - osoby a počet jejich zvířat (i osoby bez zvířat):
SELECT p.person_id, p.last_name, COUNT(pt.pet_id) AS pets
FROM person p
LEFT JOIN pet pt ON pt.owner_id = p.person_id
GROUP BY p.person_id, p.last_name
ORDER BY p.person_id
LIMIT 5;

-- RIGHT JOIN - všechny místnosti, i ty, kde nebyla žádná návštěva:
SELECT r.room_id, r.room_number, r.room_type, COUNT(a.appointment_id) AS visits
FROM appointment a
RIGHT JOIN room r ON r.room_id = a.room_id
GROUP BY r.room_id, r.room_number, r.room_type
ORDER BY visits, r.room_id
LIMIT 6;

-- FULL OUTER JOIN - návštěvy bez místnosti (výjezdy) i místnosti bez návštěv:
SELECT a.appointment_id, r.room_id, r.room_type
FROM appointment a
FULL OUTER JOIN room r ON r.room_id = a.room_id
WHERE (a.appointment_id IS NULL OR r.room_id IS NULL)
  AND COALESCE(a.appointment_id, 0) < 100        -- jen kvůli délce výpisu
ORDER BY a.appointment_id NULLS LAST, r.room_id;

-- NATURAL JOIN - role a jejich přiřazení (spojí se podle stejně pojmenovaného role_id):
SELECT name AS role, COUNT(*) AS users
FROM role NATURAL JOIN user_role
GROUP BY name
ORDER BY users DESC;

-- ---------------------------------------------------------------- Úloha 5
-- Vysvětlete rozdíl mezi UNION a UNION ALL.
-- Ukázka na malých datech:
SELECT x FROM (VALUES (1), (2), (2)) a(x)
UNION
SELECT x FROM (VALUES (2), (3)) b(x)
ORDER BY x;

SELECT x FROM (VALUES (1), (2), (2)) a(x)
UNION ALL
SELECT x FROM (VALUES (2), (3)) b(x)
ORDER BY x;

-- ---------------------------------------------------------------- Úloha 6
-- Vysvětlete rozdíl mezi LEFT JOIN, RIGHT JOIN, FULL OUTER JOIN, JOIN a NATURAL JOIN.
-- Počet řádků jednotlivých typů spojení místností a návštěv:
SELECT 'JOIN (INNER)'    AS join_type, COUNT(*) FROM appointment a JOIN room r            ON r.room_id = a.room_id
UNION ALL
SELECT 'LEFT JOIN',                    COUNT(*) FROM appointment a LEFT JOIN room r       ON r.room_id = a.room_id
UNION ALL
SELECT 'RIGHT JOIN',                   COUNT(*) FROM appointment a RIGHT JOIN room r      ON r.room_id = a.room_id
UNION ALL
SELECT 'FULL OUTER JOIN',              COUNT(*) FROM appointment a FULL OUTER JOIN room r ON r.room_id = a.room_id;

-- ---------------------------------------------------------------- Úloha 7
-- V jednom dotazu: LEFT JOIN, GROUP BY, HAVING, ORDER BY, AVG a DISTINCT.
-- Veterináři: počet různých ošetřených zvířat a průměrná faktura:
SELECT p.first_name || ' ' || p.last_name  AS veterinarian,
       COUNT(DISTINCT a.pet_id)            AS distinct_pets,
       ROUND(AVG(i.total_amount), 2)       AS avg_invoice
FROM employee e
JOIN person p          ON p.person_id = e.person_id
LEFT JOIN appointment a ON a.employee_id = e.employee_id
LEFT JOIN invoice i     ON i.appointment_id = a.appointment_id
WHERE e.position_id IN (1, 2)
GROUP BY p.first_name, p.last_name
HAVING COUNT(DISTINCT a.pet_id) > 40
ORDER BY avg_invoice DESC;

-- ---------------------------------------------------------------- Úloha 8
-- Dotaz s agregační funkcí, GROUP BY a HAVING.
-- Tržby podle úkonu, jen úkony s tržbou nad 20 000 Kč:
SELECT s.name, SUM(asv.quantity * asv.unit_price) AS revenue
FROM appointment_service asv
JOIN service s ON s.service_id = asv.service_id
GROUP BY s.name
HAVING SUM(asv.quantity * asv.unit_price) > 20000
ORDER BY revenue DESC;

-- ---------------------------------------------------------------- Úloha 9
-- Spojení aspoň tří tabulek s GROUP BY, COUNT a HAVING.
-- Počet dokončených návštěv podle druhu zvířete (species → breed → pet → appointment):
SELECT s.name AS species, COUNT(a.appointment_id) AS completed_visits
FROM species s
JOIN breed b       ON b.species_id = s.species_id
JOIN pet p         ON p.breed_id = b.breed_id
JOIN appointment a ON a.pet_id = p.pet_id
WHERE a.status = 'completed'
GROUP BY s.name
HAVING COUNT(a.appointment_id) >= 20
ORDER BY completed_visits DESC;

-- ---------------------------------------------------------------- Úloha 10
-- Data za posledních 36 hodin (1 den + 12 hodin) bez napevno zadaného data.
SELECT appointment_id, scheduled_at, status, reason
FROM appointment
WHERE scheduled_at >= now() - INTERVAL '1 day 12 hours'
  AND scheduled_at <= now()
ORDER BY scheduled_at;

-- ---------------------------------------------------------------- Úloha 11
-- Data za předchozí měsíc (od prvního do posledního dne).
SELECT date_trunc('month', now()) - INTERVAL '1 month' AS from_incl,
       date_trunc('month', now())                      AS to_excl,
       COUNT(*)                                        AS appointments,
       SUM(i.total_amount)                             AS invoiced
FROM appointment a
LEFT JOIN invoice i ON i.appointment_id = a.appointment_id
WHERE a.scheduled_at >= date_trunc('month', now()) - INTERVAL '1 month'
  AND a.scheduled_at <  date_trunc('month', now());

-- ---------------------------------------------------------------- Úloha 12
-- SELECT, který z řetězce odstraní diakritiku (např. „Šeda“ → „Seda“).
-- Zapnutí rozšíření a ukázka funkce:
CREATE EXTENSION IF NOT EXISTS unaccent;
SELECT unaccent('Šeda Žluťoučký kůň') AS without_accents;

-- Vyhledávání: zadání „Seda“ najde „Šeda“, „Šedová“ i „Seda“:
SELECT first_name, last_name
FROM person
WHERE unaccent(lower(last_name)) LIKE unaccent(lower('Seda')) || '%'
ORDER BY last_name, first_name;

-- ---------------------------------------------------------------- Úloha 13
-- Stránkování (LIMIT a OFFSET).
-- 3. stránka seznamu zvířat po 5 záznamech:
SELECT pet_id, name, weight_kg
FROM pet
ORDER BY name, pet_id
LIMIT 5 OFFSET 10;          -- OFFSET = (cislo_stranky - 1) * velikost_stranky

-- ---------------------------------------------------------------- Úloha 14
-- Poddotaz v klauzuli FROM.
-- Průměrná tržba na návštěvu podle pobočky:
SELECT branch, ROUND(AVG(invoice_total), 2) AS avg_per_visit, COUNT(*) AS invoices
FROM (
    SELECT cb.name AS branch, i.total_amount AS invoice_total
    FROM invoice i
    JOIN appointment a    ON a.appointment_id = i.appointment_id
    JOIN employee e       ON e.employee_id = a.employee_id
    JOIN clinic_branch cb ON cb.clinic_branch_id = e.clinic_branch_id
) AS branch_invoices
GROUP BY branch
ORDER BY avg_per_visit DESC;

-- ---------------------------------------------------------------- Úloha 15
-- Poddotaz v klauzuli WHERE.
-- Psi těžší než průměrný pes:
SELECT p.name, p.weight_kg
FROM pet p
WHERE p.weight_kg > (SELECT AVG(p2.weight_kg)
                     FROM pet p2 JOIN breed b ON b.breed_id = p2.breed_id
                     WHERE b.species_id = 1)
  AND p.breed_id IN (SELECT breed_id FROM breed WHERE species_id = 1)
ORDER BY p.weight_kg DESC
LIMIT 5;

-- ---------------------------------------------------------------- Úloha 16
-- Dotaz spojující aspoň pět tabulek.
-- Detail faktur: faktura, návštěva, zvíře, plemeno, druh, majitel a veterinář (8 tabulek):
SELECT i.invoice_number,
       a.scheduled_at::date              AS visit_date,
       pt.name                           AS pet,
       s.name || ' / ' || b.name         AS species_breed,
       o.first_name || ' ' || o.last_name AS owner,
       v.last_name                       AS vet,
       i.total_amount
FROM invoice i
JOIN appointment a ON a.appointment_id = i.appointment_id
JOIN pet pt        ON pt.pet_id = a.pet_id
JOIN breed b       ON b.breed_id = pt.breed_id
JOIN species s     ON s.species_id = b.species_id
JOIN person o      ON o.person_id = pt.owner_id
JOIN employee e    ON e.employee_id = a.employee_id
JOIN person v      ON v.person_id = e.person_id
ORDER BY a.scheduled_at DESC
LIMIT 6;

-- ---------------------------------------------------------------- Úloha 17
-- Posílení integritních omezení + (a) kaskádová pravidla cizích klíčů.
-- Kontrola formátu e-mailu, telefonu a zkrácení délky VARCHAR:
ALTER TABLE person
    ADD CONSTRAINT chk_person_email_format CHECK (email ~* '^[^@\s]+@[^@\s]+\.[a-z]{2,}$'),
    ADD CONSTRAINT chk_person_phone_format CHECK (phone ~ '^\+?[0-9 ]{9,17}$');
ALTER TABLE species ALTER COLUMN name TYPE VARCHAR(30);
ALTER TABLE appointment
    ADD CONSTRAINT chk_appointment_created CHECK (created_at <= scheduled_at + INTERVAL '1 day');

-- Test - neplatný e-mail databáze odmítne:
INSERT INTO person (first_name, last_name, email) VALUES ('Test', 'Chybný', 'neni-email');

-- (a) Kaskádová pravidla - platby se nesmí smazat spolu s fakturou, majitele se zvířaty nelze smazat:
ALTER TABLE payment
    DROP CONSTRAINT payment_invoice_id_fkey,
    ADD  CONSTRAINT payment_invoice_id_fkey FOREIGN KEY (invoice_id)
         REFERENCES invoice (invoice_id) ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE pet
    DROP CONSTRAINT pet_owner_id_fkey,
    ADD  CONSTRAINT pet_owner_id_fkey FOREIGN KEY (owner_id)
         REFERENCES person (person_id) ON DELETE RESTRICT ON UPDATE CASCADE;

-- Test - pokus smazat majitele, který má zvíře:
DELETE FROM person WHERE person_id = 91;

-- Test - CASCADE: smazání zvířete smaže i jeho očkování (zvíře 121 z úlohy 3 nemá návštěvy):
INSERT INTO vaccination (pet_id, employee_id, vaccine_name, batch_number, vaccinated_at, valid_until)
VALUES (121, 2, 'Nobivac Rabies', 'L999999', current_date, current_date + 365);
DELETE FROM pet WHERE pet_id = 121;
SELECT COUNT(*) AS remaining_vaccinations FROM vaccination WHERE pet_id = 121;

-- ---------------------------------------------------------------- Úloha 18
-- Indexy: (a) EXPLAIN před a po vytvoření indexu, (b) zdůvodnění, (c) výhody a rizika.
-- Příprava: archiv historických návštěv (300 000 řádků), aby byl rozdíl měřitelný:
CREATE TABLE appointment_archive AS
SELECT g AS archive_id,
       1 + (g * 37) % 120                                  AS pet_id,
       now() - (g % 2000) * INTERVAL '1 day'               AS scheduled_at,
       (ARRAY['completed','cancelled','no_show'])[1 + g % 3] AS status
FROM generate_series(1, 300000) AS g;
ANALYZE appointment_archive;

-- (a) Dotaz BEZ indexu - Seq Scan přes celou tabulku:
EXPLAIN ANALYZE
SELECT * FROM appointment_archive WHERE pet_id = 42 AND scheduled_at > now() - INTERVAL '30 days';

-- Vytvoření indexu a stejný dotaz znovu - Index Scan:
CREATE INDEX idx_appointment_archive_pet_date ON appointment_archive (pet_id, scheduled_at);
EXPLAIN ANALYZE
SELECT * FROM appointment_archive WHERE pet_id = 42 AND scheduled_at > now() - INTERVAL '30 days';

-- Indexy pro hlavní schéma (cizí klíče a často filtrované sloupce):
CREATE INDEX idx_pet_owner_id              ON pet (owner_id);
CREATE INDEX idx_appointment_pet_id        ON appointment (pet_id);
CREATE INDEX idx_appointment_employee_date ON appointment (employee_id, scheduled_at);
CREATE INDEX idx_appointment_scheduled_at  ON appointment (scheduled_at);
CREATE INDEX idx_payment_invoice_id        ON payment (invoice_id);
CREATE INDEX idx_vaccination_pet_id        ON vaccination (pet_id);
DROP TABLE appointment_archive;

-- ---------------------------------------------------------------- Úloha 19
-- Uložená procedura pro realistický případ užití.
-- Procedura book_appointment - objednání návštěvy s kontrolami:
CREATE OR REPLACE PROCEDURE book_appointment(
    p_pet_id      BIGINT,
    p_employee_id INT,
    p_at          TIMESTAMP,
    p_reason      VARCHAR
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF p_at < now() THEN
        RAISE EXCEPTION 'Termín % je v minulosti', p_at;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM employee
                   WHERE employee_id = p_employee_id AND position_id IN (1, 2) AND is_active) THEN
        RAISE EXCEPTION 'Zaměstnanec % není aktivní veterinář', p_employee_id;
    END IF;
    IF EXISTS (SELECT 1 FROM appointment
               WHERE employee_id = p_employee_id AND status = 'planned'
                 AND scheduled_at > p_at - INTERVAL '30 minutes'
                 AND scheduled_at < p_at + INTERVAL '30 minutes') THEN
        RAISE EXCEPTION 'Veterinář má v tomto čase jiný termín';
    END IF;

    INSERT INTO appointment (pet_id, employee_id, scheduled_at, status, reason)
    VALUES (p_pet_id, p_employee_id, p_at, 'planned', p_reason);
    RAISE NOTICE 'Termín pro zvíře % vytvořen na %', p_pet_id, p_at;
END;
$$;

-- Volání - úspěšné objednání a pokus o kolizní termín:
CALL book_appointment(5, 2, (date_trunc('day', now()) + INTERVAL '30 days 10 hours')::timestamp, 'Kontrola kůže');
CALL book_appointment(6, 2, (date_trunc('day', now()) + INTERVAL '30 days 10 hours 15 minutes')::timestamp, 'Očkování');

-- ---------------------------------------------------------------- Úloha 20
-- Uživatelem definovaná funkce pro realistický případ užití.
-- Funkce outstanding_balance - kolik klient dluží za nezaplacené faktury:
CREATE OR REPLACE FUNCTION outstanding_balance(p_person_id BIGINT)
RETURNS DECIMAL(10,2)
LANGUAGE sql
STABLE
AS $$
    SELECT COALESCE(SUM(i.total_amount - COALESCE(paid.amount, 0)), 0)
    FROM pet p
    JOIN appointment a ON a.pet_id = p.pet_id
    JOIN invoice i     ON i.appointment_id = a.appointment_id
    LEFT JOIN (SELECT invoice_id, SUM(amount) AS amount
               FROM payment GROUP BY invoice_id) paid ON paid.invoice_id = i.invoice_id
    WHERE p.owner_id = p_person_id
      AND NOT i.is_paid;
$$;

-- Použití funkce v dotazu - klienti s největším dluhem:
SELECT person_id, first_name, last_name, outstanding_balance(person_id) AS debt
FROM person
WHERE outstanding_balance(person_id) > 0
ORDER BY debt DESC
LIMIT 5;

-- ---------------------------------------------------------------- Úloha 21
-- Vlastní databázový trigger.
-- Trigger 1: při předepsání léku se sníží stav skladu; při nedostatku se předpis odmítne:
CREATE OR REPLACE FUNCTION trg_prescription_stock()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE medication
    SET stock_quantity = stock_quantity - NEW.quantity
    WHERE medication_id = NEW.medication_id
      AND stock_quantity >= NEW.quantity;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Lék % není skladem v požadovaném množství', NEW.medication_id;
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER prescription_stock
BEFORE INSERT ON prescription
FOR EACH ROW EXECUTE FUNCTION trg_prescription_stock();

-- Trigger 2: automatické vyplnění pet.updated_at (sloupec přidaný v úloze 3):
CREATE OR REPLACE FUNCTION trg_set_updated_at()
RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    NEW.updated_at := now();
    RETURN NEW;
END;
$$;
CREATE TRIGGER pet_set_updated_at
BEFORE UPDATE ON pet
FOR EACH ROW EXECUTE FUNCTION trg_set_updated_at();

-- Test:
SELECT name, stock_quantity FROM medication WHERE medication_id = 6;
INSERT INTO prescription (appointment_id, medication_id, dosage, duration_days, quantity)
VALUES (2, 6, '1 tableta ráno', 14, 3);
SELECT name, stock_quantity FROM medication WHERE medication_id = 6;
INSERT INTO prescription (appointment_id, medication_id, dosage, duration_days, quantity)
VALUES (2, 6, '1 tableta ráno', 14, 500);
UPDATE pet SET weight_kg = weight_kg + 0.5 WHERE pet_id = 1 RETURNING name, weight_kg, updated_at;

-- ---------------------------------------------------------------- Úloha 22
-- Komplexní databázový pohled (view).
CREATE OR REPLACE VIEW v_appointment_overview AS
SELECT a.appointment_id,
       a.scheduled_at,
       a.status,
       cb.name                                   AS branch,
       COALESCE(r.room_number, 'výjezd')         AS room,
       pt.name                                   AS pet,
       s.name                                    AS species,
       o.first_name || ' ' || o.last_name        AS owner,
       v.first_name || ' ' || v.last_name        AS veterinarian,
       (SELECT string_agg(d.name, ', ' ORDER BY d.name)
          FROM appointment_diagnosis ad JOIN diagnosis d ON d.diagnosis_id = ad.diagnosis_id
         WHERE ad.appointment_id = a.appointment_id) AS diagnoses,
       i.total_amount,
       CASE WHEN i.invoice_id IS NULL THEN 'bez faktury'
            WHEN i.is_paid            THEN 'zaplaceno'
            ELSE 'nezaplaceno' END               AS payment_state
FROM appointment a
JOIN pet pt            ON pt.pet_id = a.pet_id
JOIN breed b           ON b.breed_id = pt.breed_id
JOIN species s         ON s.species_id = b.species_id
JOIN person o          ON o.person_id = pt.owner_id
JOIN employee e        ON e.employee_id = a.employee_id
JOIN person v          ON v.person_id = e.person_id
JOIN clinic_branch cb  ON cb.clinic_branch_id = e.clinic_branch_id
LEFT JOIN room r       ON r.room_id = a.room_id
LEFT JOIN invoice i    ON i.appointment_id = a.appointment_id;

-- Použití pohledu jako běžné tabulky:
SELECT scheduled_at::date AS day, pet, species, veterinarian, diagnoses, payment_state
FROM v_appointment_overview
WHERE status = 'completed'
ORDER BY scheduled_at DESC
LIMIT 5;

-- ---------------------------------------------------------------- Úloha 23
-- Materializovaný pohled (více JOINů, agregace, GROUP BY s HAVING, složitá WHERE). Proč je potřeba?
CREATE MATERIALIZED VIEW mv_branch_monthly_revenue AS
SELECT cb.name                              AS branch,
       date_trunc('month', i.issued_at)::date AS month,
       COUNT(DISTINCT a.appointment_id)     AS visits,
       COUNT(DISTINCT pt.owner_id)          AS clients,
       SUM(i.total_amount)                  AS revenue,
       ROUND(AVG(i.total_amount), 2)        AS avg_invoice
FROM invoice i
JOIN appointment a    ON a.appointment_id = i.appointment_id
JOIN pet pt           ON pt.pet_id = a.pet_id
JOIN employee e       ON e.employee_id = a.employee_id
JOIN clinic_branch cb ON cb.clinic_branch_id = e.clinic_branch_id
WHERE a.status = 'completed'
  AND i.issued_at >= date_trunc('month', now()) - INTERVAL '12 months'
  AND (i.is_paid OR i.due_date >= current_date)          -- zaplacené nebo ještě ne po splatnosti
GROUP BY cb.name, date_trunc('month', i.issued_at)
HAVING SUM(i.total_amount) > 5000
WITH DATA;

CREATE UNIQUE INDEX ON mv_branch_monthly_revenue (branch, month);

-- Dotaz nad materializovaným pohledem a jeho obnovení:
SELECT * FROM mv_branch_monthly_revenue ORDER BY month DESC, revenue DESC LIMIT 6;
REFRESH MATERIALIZED VIEW CONCURRENTLY mv_branch_monthly_revenue;

