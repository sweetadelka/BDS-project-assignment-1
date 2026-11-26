-- =====================================================================
--  PetCare - testovací data
--  Spouští se po 01_schema.sql.  Data jsou generovaná deterministicky
--  (setseed), časové údaje se počítají relativně k now(), aby dotazy
--  typu "posledních 36 hodin" vždy něco vrátily.
-- =====================================================================
SELECT setseed(0.42);

-- ---------------------------------------------------------------------
-- ADRESY (60 záznamů)
-- ---------------------------------------------------------------------
INSERT INTO address (street, house_number, city, zip_code)
SELECT (ARRAY['Údolní','Kounicova','Masarykova','Lidická','Bayerova','Křenová',
              'Purkyňova','Technická','Vídeňská','Palackého','Husova','Mánesova'])[1 + i % 12],
       (1 + (i * 37) % 180)::text,
       c.city,
       c.zip
FROM generate_series(1, 60) AS i
CROSS JOIN LATERAL (
    SELECT (ARRAY['Brno','Brno','Brno','Praha','Olomouc','Zlín','Jihlava','Blansko'])[1 + i % 8] AS city,
           (ARRAY['602 00','612 00','616 00','110 00','779 00','760 01','586 01','678 01'])[1 + i % 8] AS zip
) AS c;

-- ---------------------------------------------------------------------
-- POBOČKY (5)
-- ---------------------------------------------------------------------
INSERT INTO clinic_branch (name, address_id, phone, email, opened_at) VALUES
('PetCare Brno-střed',        1, '+420 541 000 111', 'brno-stred@petcare.cz', DATE '2012-03-01'),
('PetCare Brno-Královo Pole', 2, '+420 541 000 222', 'brno-kp@petcare.cz',    DATE '2016-09-15'),
('PetCare Olomouc',           3, '+420 585 000 333', 'olomouc@petcare.cz',    DATE '2020-05-04'),
('PetCare Praha-Vinohrady',   4, '+420 222 000 444', 'praha@petcare.cz',      DATE '2022-01-10'),
('PetCare Zlín',              5, '+420 577 000 555', 'zlin@petcare.cz',       DATE '2024-06-03');

-- ---------------------------------------------------------------------
-- OSOBY (90 generovaných + 3 ručně pro ukázku hledání bez diakritiky)
--   osoby 1-12 budou zaměstnanci, ostatní klienti
-- ---------------------------------------------------------------------
INSERT INTO person (first_name, last_name, email, phone, birth_date, address_id, created_at)
SELECT n.first_name,
       n.last_name,
       translate(lower(n.first_name || '.' || n.last_name),
                 'áčďéěíňóřšťúůýž', 'acdeeinorstuuyz') || i || '@email.cz',
       '+420 7' || lpad(((i * 7919) % 100000000)::text, 8, '0'),
       DATE '1955-01-01' + floor(random() * 18000)::int,
       CASE WHEN i % 9 = 0 THEN NULL ELSE 6 + i % 55 END,
       now() - random() * INTERVAL '3 years'
FROM generate_series(1, 90) AS i
CROSS JOIN LATERAL (
    SELECT CASE WHEN i % 2 = 0
                THEN (ARRAY['Adéla','Jana','Eva','Lucie','Kateřina','Tereza','Petra','Marie','Veronika','Zuzana'])[1 + (i / 2 * 3 + i / 30) % 10]
                ELSE (ARRAY['Petr','Tomáš','Lukáš','Jan','Martin','Jiří','Ondřej','Pavel','David','Michal'])[1 + (i / 2 * 3 + i / 30) % 10]
           END AS first_name,
           CASE WHEN i % 2 = 0
                THEN (ARRAY['Nováková','Svobodová','Dvořáková','Černá','Procházková','Kučerová','Veselá','Horáková',
                            'Němcová','Šedová','Růžičková','Křížová','Pokorná','Marková','Pospíšilová'])[1 + (i / 2 * 7 + i / 30) % 15]
                ELSE (ARRAY['Novák','Svoboda','Dvořák','Černý','Procházka','Kučera','Veselý','Horák',
                            'Němec','Šeda','Růžička','Kříž','Pokorný','Marek','Pospíšil'])[1 + (i / 2 * 7 + i / 30) % 15]
           END AS last_name
) AS n;

INSERT INTO person (first_name, last_name, email, phone, birth_date, address_id) VALUES
('Pavel',  'Šeda',   'pavel.seda@email.cz',   '+420 777 123 456', DATE '1990-04-12', 10),
('Martin', 'Seda',   'martin.seda@email.cz',  '+420 777 654 321', DATE '1985-11-02', 11),
('Žaneta', 'Šťastná','zaneta.stastna@email.cz', NULL,             DATE '1999-07-30', 12),
('Hana',   'Šedová', 'hana.sedova@email.cz',  '+420 603 111 222', DATE '1978-02-19', 13);

-- ---------------------------------------------------------------------
-- ROLE (5) a UŽIVATELSKÉ ÚČTY (pro osoby 1-75 a 91-93)
--   heslo všech testovacích účtů je 'Heslo123!' - uloží se jen bcrypt hash
-- ---------------------------------------------------------------------
INSERT INTO role (name, description) VALUES
('admin',        'Správce systému a vedení kliniky'),
('veterinarian', 'Veterinární lékař - diagnózy, předpisy, úkony'),
('nurse',        'Veterinární sestra - očkování, asistence'),
('receptionist', 'Recepce - objednávání, faktury, platby'),
('client',       'Majitel zvířete - klientský portál');

INSERT INTO user_account (person_id, username, password_hash, is_active, created_at, last_login_at)
SELECT p.person_id,
       translate(lower(p.first_name), 'áčďéěíňóřšťúůýž', 'acdeeinorstuuyz') || p.person_id,
       crypt('Heslo123!', gen_salt('bf', 6)),
       p.person_id % 17 <> 0,
       p.created_at,
       CASE WHEN p.person_id % 5 = 0 THEN NULL
            ELSE now() - random() * INTERVAL '60 days' END
FROM person p
WHERE p.person_id <= 75 OR p.person_id > 90;

-- ---------------------------------------------------------------------
-- POZICE (5) a ZAMĚSTNANCI (osoby 1-12)
-- ---------------------------------------------------------------------
INSERT INTO position (name, min_salary, max_salary) VALUES
('Vedoucí kliniky',     70000, 110000),
('Veterinární lékař',   48000,  90000),
('Veterinární sestra',  32000,  45000),
('Recepční',            28000,  38000),
('Laborant',            30000,  42000);

INSERT INTO employee (person_id, position_id, clinic_branch_id, salary, hire_date, bank_account, is_active)
SELECT i,
       CASE WHEN i = 1 THEN 1 WHEN i <= 6 THEN 2 WHEN i <= 9 THEN 3 WHEN i <= 11 THEN 4 ELSE 5 END,
       1 + (i - 1) % 5,
       1,                                                 -- doplní se níže podle pozice
       DATE '2012-03-01' + (i * 211) % 4500,
       'CZ' || lpad(((i * 97) % 90 + 10)::text, 2, '0') || '0800'
            || lpad(((i * 982451653::bigint) % 10000000000000000)::text, 16, '0'),
       i <> 12
FROM generate_series(1, 12) AS i;

UPDATE employee e
SET salary = round(p.min_salary + (p.max_salary - p.min_salary) * ((e.employee_id * 37) % 100) / 100.0, -2)
FROM position p
WHERE p.position_id = e.position_id;

-- role uživatelů (M:N) - osoba 1 je zároveň admin i veterinář
INSERT INTO user_role (user_account_id, role_id, assigned_at)
SELECT ua.user_account_id,
       CASE WHEN e.position_id IS NULL THEN 5            -- klient
            WHEN e.position_id IN (1, 2) THEN 2          -- veterinář
            WHEN e.position_id IN (3, 5) THEN 3          -- sestra / laborant
            ELSE 4 END,                                  -- recepční
       ua.created_at
FROM user_account ua
LEFT JOIN employee e ON e.person_id = ua.person_id;

INSERT INTO user_role (user_account_id, role_id)
SELECT user_account_id, 1 FROM user_account WHERE person_id = 1;

-- zaměstnanci 3, 4, 5 mají i vlastní zvíře -> potřebují i roli klient
INSERT INTO user_role (user_account_id, role_id)
SELECT user_account_id, 5 FROM user_account WHERE person_id IN (3, 4, 5);

-- ---------------------------------------------------------------------
-- DRUHY (6) a PLEMENA (22)
-- ---------------------------------------------------------------------
INSERT INTO species (name) VALUES
('Pes'), ('Kočka'), ('Králík'), ('Morče'), ('Papoušek'), ('Fretka');

INSERT INTO breed (species_id, name) VALUES
(1, 'Kříženec'), (1, 'Labradorský retrívr'), (1, 'Německý ovčák'), (1, 'Jezevčík'),
(1, 'Border kolie'), (1, 'Bígl'), (1, 'Yorkshirský teriér'), (1, 'Český fousek'),
(2, 'Kříženec'), (2, 'Britská krátkosrstá'), (2, 'Mainská mývalí'), (2, 'Perská'), (2, 'Sphynx'),
(3, 'Kříženec'), (3, 'Zakrslý beran'), (3, 'Hermelín'),
(4, 'Kříženec'), (4, 'Rozeta'),
(5, 'Kříženec'), (5, 'Andulka'), (5, 'Žako'),
(6, 'Kříženec');

-- ---------------------------------------------------------------------
-- ZVÍŘATA (120)
-- ---------------------------------------------------------------------
INSERT INTO pet (owner_id, breed_id, name, birth_date, is_neutered, chip_number, created_at)
SELECT CASE WHEN i % 40 = 0 THEN 2 + i / 40 ELSE 13 + (i * 7) % 78 END,
       1 + (i * 13) % 22,
       (ARRAY['Rex','Bella','Max','Luna','Charlie','Micka','Rocky','Daisy','Toby','Molly',
              'Bobík','Ťapka','Jessie','Ořech','Šmudla','Fifinka','Bruno','Lízinka','Ares','Čiperka',
              'Kuba','Žofka','Bára','Matýsek','Sněhurka'])[1 + (i * 7) % 25],
       current_date - (100 + floor(random() * 5000))::int,
       random() < 0.55,
       (203000000000000 + i * 7919)::text,
       now() - random() * INTERVAL '2 years'
FROM generate_series(1, 120) AS i;

-- váha podle druhu, ptáci nemají čip
UPDATE pet p
SET weight_kg = round((CASE s.name
                         WHEN 'Pes'      THEN 4 + random() * 36
                         WHEN 'Kočka'    THEN 2.5 + random() * 5
                         WHEN 'Králík'   THEN 1 + random() * 3
                         WHEN 'Morče'    THEN 0.6 + random() * 0.8
                         WHEN 'Papoušek' THEN 0.03 + random() * 0.4
                         ELSE 0.6 + random() * 1.4 END)::numeric, 2),
    chip_number = CASE WHEN s.name = 'Papoušek' THEN NULL ELSE p.chip_number END
FROM breed b JOIN species s ON s.species_id = b.species_id
WHERE b.breed_id = p.breed_id;

-- ---------------------------------------------------------------------
-- MÍSTNOSTI (16) - každá pobočka má aspoň 3
-- ---------------------------------------------------------------------
INSERT INTO room (clinic_branch_id, room_number, room_type) VALUES
(1, '101', 'ordinace'), (1, '102', 'ordinace'), (1, '103', 'operační sál'), (1, '104', 'RTG'),
(2, '1',   'ordinace'), (2, '2',   'ordinace'), (2, '3',   'operační sál'),
(3, 'A',   'ordinace'), (3, 'B',   'ordinace'), (3, 'C',   'laboratoř'),
(4, '10',  'ordinace'), (4, '11',  'ordinace'), (4, '12',  'RTG'),
(5, 'Z1',  'ordinace'), (5, 'Z2',  'ordinace'), (5, 'Z3',  'operační sál');

-- ---------------------------------------------------------------------
-- DIAGNÓZY (10), ÚKONY (10), LÉKY (10)
-- ---------------------------------------------------------------------
INSERT INTO diagnosis (code, name, description) VALUES
('D001', 'Zdravé zvíře',            'Preventivní prohlídka bez nálezu'),
('D002', 'Otitida',                 'Zánět zevního zvukovodu'),
('D003', 'Gastroenteritida',        'Zánět žaludku a střev, zvracení, průjem'),
('D004', 'Dermatitida',             'Zánět kůže, svědění'),
('D005', 'Parazitóza',              'Napadení vnitřními nebo vnějšími parazity'),
('D006', 'Zubní kámen',             'Nadměrný zubní kámen, gingivitida'),
('D007', 'Obezita',                 'Nadváha nad 20 % ideální hmotnosti'),
('D008', 'Poranění tlapy',          'Řezná nebo tržná rána na tlapě'),
('D009', 'Konjunktivitida',         'Zánět spojivek'),
('D010', 'Artróza',                 'Degenerativní onemocnění kloubů');

INSERT INTO service (name, base_price, duration_min) VALUES
('Preventivní prohlídka', 450,  20),
('Očkování',              350,  15),
('Kastrace',             3500,  90),
('RTG snímek',            900,  30),
('Krevní testy',          800,  20),
('Čištění zubů',         1500,  60),
('Odčervení',             200,  10),
('Ošetření rány',         600,  30),
('Ultrazvuk',            1200,  30),
('Čipování',              500,  10);

INSERT INTO medication (name, active_substance, unit_price, stock_quantity, requires_prescription) VALUES
('Otomax kapky',      'gentamicin',          420, 35, TRUE),
('Synulox 250 mg',    'amoxicilin',          310, 60, TRUE),
('Metacam 1.5 mg/ml', 'meloxikam',           380, 40, TRUE),
('Drontal Plus',      'praziquantel',        150, 120, FALSE),
('Frontline Spot-On', 'fipronil',            290, 80, FALSE),
('Apoquel 16 mg',     'oclacitinib',         890, 25, TRUE),
('Enterogelan',       'montmorillonit',      180, 50, FALSE),
('Tobrex oční kapky', 'tobramycin',          210, 30, TRUE),
('Rimadyl 50 mg',     'karprofen',           540, 45, TRUE),
('Hill''s i/d',       'dietní krmivo',       650, 20, FALSE);

-- ---------------------------------------------------------------------
-- NÁVŠTĚVY (400) - rozložené od 120 dní zpět do ~13 dní dopředu
--   ošetřují veterináři = zaměstnanci 1-6
-- ---------------------------------------------------------------------
INSERT INTO appointment (pet_id, employee_id, scheduled_at, status, reason, note, created_at)
SELECT 1 + (i * 37 + i / 7) % 120,
       1 + (i + i / 11) % 6,
       t.ts,
       CASE WHEN t.ts > now()   THEN 'planned'
            WHEN i % 17 = 0     THEN 'cancelled'
            WHEN i % 23 = 0     THEN 'no_show'
            ELSE 'completed' END,
       (ARRAY['Preventivní prohlídka','Očkování','Zvracení a průjem','Kulhání','Svědění kůže',
              'Kontrola po operaci','Kastrace','Problémy s ušima','Zápach z tlamy','Kontrola váhy'])[1 + i % 10],
       CASE WHEN i % 4 = 0 THEN 'Majitel žádá telefonické potvrzení.' END,
       t.ts - INTERVAL '3 days'
FROM generate_series(1, 400) AS i
CROSS JOIN LATERAL (
    SELECT date_trunc('day', now() - INTERVAL '120 days' + i * INTERVAL '8 hours')
           + INTERVAL '8 hours' + (i % 9) * INTERVAL '1 hour' + (i % 2) * INTERVAL '30 minutes' AS ts
) AS t;

-- místnost podle pobočky veterináře; každá 15. návštěva je výjezd (bez místnosti)
UPDATE appointment a
SET room_id = (SELECT r.room_id FROM room r
               WHERE r.clinic_branch_id = e.clinic_branch_id
               ORDER BY r.room_id OFFSET a.appointment_id % 3 LIMIT 1)
FROM employee e
WHERE e.employee_id = a.employee_id
  AND a.appointment_id % 15 <> 0;

-- ---------------------------------------------------------------------
-- DIAGNÓZY, ÚKONY a PŘEDPISY u dokončených návštěv
-- ---------------------------------------------------------------------
INSERT INTO appointment_diagnosis (appointment_id, diagnosis_id)
SELECT appointment_id, 1 + appointment_id % 10 FROM appointment WHERE status = 'completed'
UNION
SELECT appointment_id, 1 + (appointment_id + 4) % 10 FROM appointment
WHERE status = 'completed' AND appointment_id % 3 = 0;

INSERT INTO appointment_service (appointment_id, service_id, quantity, unit_price)
SELECT a.appointment_id, s.service_id, 1, s.base_price
FROM appointment a JOIN service s ON s.service_id = 1 + a.appointment_id % 10
WHERE a.status = 'completed'
UNION ALL
SELECT a.appointment_id, s.service_id, 1 + a.appointment_id % 2, s.base_price
FROM appointment a JOIN service s ON s.service_id = 1 + (a.appointment_id + 3) % 10
WHERE a.status = 'completed' AND a.appointment_id % 2 = 0;

INSERT INTO prescription (appointment_id, medication_id, dosage, duration_days, quantity)
SELECT appointment_id,
       1 + appointment_id % 10,
       (ARRAY['1x denně','2x denně','3 kapky 2x denně','1 tableta ráno','dle návodu'])[1 + appointment_id % 5],
       5 + appointment_id % 10,
       1 + appointment_id % 2
FROM appointment
WHERE status = 'completed' AND appointment_id % 3 <> 0;

-- ---------------------------------------------------------------------
-- FAKTURY (ke každé dokončené návštěvě) a PLATBY
-- ---------------------------------------------------------------------
INSERT INTO invoice (appointment_id, invoice_number, issued_at, due_date, total_amount)
SELECT a.appointment_id,
       'PC' || to_char(a.scheduled_at, 'YYYY') || '-' || lpad(a.appointment_id::text, 5, '0'),
       a.scheduled_at + INTERVAL '1 hour',
       (a.scheduled_at + INTERVAL '14 days')::date,
       COALESCE((SELECT SUM(s.quantity * s.unit_price) FROM appointment_service s
                 WHERE s.appointment_id = a.appointment_id), 0)
     + COALESCE((SELECT SUM(p.quantity * m.unit_price) FROM prescription p
                 JOIN medication m ON m.medication_id = p.medication_id
                 WHERE p.appointment_id = a.appointment_id), 0)
FROM appointment a
WHERE a.status = 'completed';

-- většina faktur zaplacená najednou, každá 5. ve dvou splátkách, každá 7. nezaplacená
INSERT INTO payment (invoice_id, paid_at, amount, method)
SELECT invoice_id, issued_at + INTERVAL '10 minutes', total_amount,
       (ARRAY['cash','card','bank_transfer'])[1 + invoice_id % 3]
FROM invoice WHERE invoice_id % 7 <> 0 AND invoice_id % 5 <> 0
UNION ALL
SELECT invoice_id, issued_at + INTERVAL '10 minutes', round(total_amount / 2, 2), 'card'
FROM invoice WHERE invoice_id % 7 <> 0 AND invoice_id % 5 = 0
UNION ALL
SELECT invoice_id, issued_at + INTERVAL '9 days', total_amount - round(total_amount / 2, 2), 'bank_transfer'
FROM invoice WHERE invoice_id % 7 <> 0 AND invoice_id % 5 = 0;

UPDATE invoice i
SET is_paid = (SELECT COALESCE(SUM(amount), 0) FROM payment p WHERE p.invoice_id = i.invoice_id) >= i.total_amount;

-- ---------------------------------------------------------------------
-- OČKOVÁNÍ (80)
-- ---------------------------------------------------------------------
INSERT INTO vaccination (pet_id, employee_id, vaccine_name, batch_number, vaccinated_at, valid_until)
SELECT p.pet_id,
       1 + i % 6,
       CASE s.name WHEN 'Pes'    THEN (ARRAY['Nobivac DHPPi+L','Nobivac Rabies','Versican Plus'])[1 + i % 3]
                   WHEN 'Kočka'  THEN (ARRAY['Purevax RCP','Nobivac Tricat'])[1 + i % 2]
                   WHEN 'Králík' THEN 'Nobivac Myxo-RHD'
                   ELSE 'Nobivac Rabies' END,
       'L' || lpad(((i * 4513) % 100000)::text, 6, '0'),
       v.vdate,
       v.vdate + 365
FROM generate_series(1, 80) AS i
JOIN pet p     ON p.pet_id = 1 + (i * 3) % 120
JOIN breed b   ON b.breed_id = p.breed_id
JOIN species s ON s.species_id = b.species_id
CROSS JOIN LATERAL (SELECT current_date - (i * 9) % 700 AS vdate) AS v;
