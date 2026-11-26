-- =====================================================================
--  PetCare - informační systém sítě veterinárních klinik
--  Část 1: DDL skript pro PostgreSQL 17
--  Spuštění:  psql -U postgres -d petcare -f 01_schema.sql
-- =====================================================================
--  Pořadí vytváření: nejdřív tabulky, na které ostatní odkazují
--  (číselníky a "rodiče"), potom tabulky s cizími klíči ("děti").
-- =====================================================================

-- pgcrypto potřebujeme už teď kvůli hashování hesel (crypt + gen_salt)
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- ---------------------------------------------------------------------
-- 1) ADRESY
-- ---------------------------------------------------------------------
CREATE TABLE address (
    address_id    SERIAL       PRIMARY KEY,
    street        VARCHAR(100) NOT NULL,
    house_number  VARCHAR(10)  NOT NULL,
    city          VARCHAR(60)  NOT NULL,
    zip_code      VARCHAR(10)  NOT NULL,
    country       VARCHAR(60)  NOT NULL DEFAULT 'Česká republika'
);

-- ---------------------------------------------------------------------
-- 2) OSOBY - každý člověk v systému (klient i zaměstnanec)
-- ---------------------------------------------------------------------
CREATE TABLE person (
    person_id   BIGSERIAL    PRIMARY KEY,
    first_name  VARCHAR(50)  NOT NULL,
    last_name   VARCHAR(50)  NOT NULL,
    email       VARCHAR(120) NOT NULL UNIQUE,
    phone       VARCHAR(20),
    birth_date  DATE,
    address_id  INT          REFERENCES address (address_id)       -- volitelné (0..1)
                             ON DELETE SET NULL,
    created_at  TIMESTAMP    NOT NULL DEFAULT now()
);

-- ---------------------------------------------------------------------
-- 3) UŽIVATELSKÉ ÚČTY - přihlašování (vztah 1:1 s person)
-- ---------------------------------------------------------------------
CREATE TABLE user_account (
    user_account_id BIGSERIAL    PRIMARY KEY,
    person_id       BIGINT       NOT NULL UNIQUE                   -- UNIQUE = vztah 1:1
                                 REFERENCES person (person_id) ON DELETE CASCADE,
    username        VARCHAR(40)  NOT NULL UNIQUE,
    password_hash   VARCHAR(100) NOT NULL,                         -- jen hash, nikdy heslo
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at      TIMESTAMP    NOT NULL DEFAULT now(),
    last_login_at   TIMESTAMP
);

-- ---------------------------------------------------------------------
-- 4) ROLE a 5) VAZBA UŽIVATEL-ROLE (M:N)
-- ---------------------------------------------------------------------
CREATE TABLE role (
    role_id     SERIAL       PRIMARY KEY,
    name        VARCHAR(30)  NOT NULL UNIQUE,
    description VARCHAR(200)
);

CREATE TABLE user_role (
    user_account_id BIGINT    NOT NULL REFERENCES user_account (user_account_id) ON DELETE CASCADE,
    role_id         INT       NOT NULL REFERENCES role (role_id) ON DELETE RESTRICT,
    assigned_at     TIMESTAMP NOT NULL DEFAULT now(),
    PRIMARY KEY (user_account_id, role_id)
);

-- ---------------------------------------------------------------------
-- 6) POBOČKY KLINIKY
-- ---------------------------------------------------------------------
CREATE TABLE clinic_branch (
    clinic_branch_id SERIAL       PRIMARY KEY,
    name             VARCHAR(80)  NOT NULL UNIQUE,
    address_id       INT          NOT NULL REFERENCES address (address_id),
    phone            VARCHAR(20)  NOT NULL,
    email            VARCHAR(120) NOT NULL,
    opened_at        DATE         NOT NULL
);

-- ---------------------------------------------------------------------
-- 7) PRACOVNÍ POZICE a 8) ZAMĚSTNANCI (vztah 1:1 s person)
-- ---------------------------------------------------------------------
CREATE TABLE position (
    position_id SERIAL        PRIMARY KEY,
    name        VARCHAR(60)   NOT NULL UNIQUE,
    min_salary  DECIMAL(10,2) NOT NULL,
    max_salary  DECIMAL(10,2) NOT NULL,
    CHECK (min_salary > 0 AND max_salary >= min_salary)
);

CREATE TABLE employee (
    employee_id      SERIAL        PRIMARY KEY,
    person_id        BIGINT        NOT NULL UNIQUE REFERENCES person (person_id),
    position_id      INT           NOT NULL REFERENCES position (position_id),
    clinic_branch_id INT           NOT NULL REFERENCES clinic_branch (clinic_branch_id),
    salary           DECIMAL(10,2) NOT NULL CHECK (salary > 0),
    hire_date        DATE          NOT NULL,
    bank_account     VARCHAR(34),                                  -- IBAN, citlivý údaj
    is_active        BOOLEAN       NOT NULL DEFAULT TRUE
);

-- ---------------------------------------------------------------------
-- 9) DRUHY a 10) PLEMENA ZVÍŘAT
-- ---------------------------------------------------------------------
CREATE TABLE species (
    species_id SERIAL      PRIMARY KEY,
    name       VARCHAR(40) NOT NULL UNIQUE
);

CREATE TABLE breed (
    breed_id   SERIAL      PRIMARY KEY,
    species_id INT         NOT NULL REFERENCES species (species_id),
    name       VARCHAR(60) NOT NULL,
    UNIQUE (species_id, name)
);

-- ---------------------------------------------------------------------
-- 11) ZVÍŘATA (1 majitel : N zvířat)
--     Druh se nezapisuje přímo do pet - odvozuje se přes plemeno
--     (jinak by vznikla tranzitivní závislost a porušení 3NF).
--     Zvíře bez plemene má plemeno "Kříženec" daného druhu.
-- ---------------------------------------------------------------------
CREATE TABLE pet (
    pet_id      BIGSERIAL    PRIMARY KEY,
    owner_id    BIGINT       NOT NULL REFERENCES person (person_id),
    breed_id    INT          NOT NULL REFERENCES breed (breed_id),
    name        VARCHAR(40)  NOT NULL,
    birth_date  DATE,
    weight_kg   DECIMAL(5,2) CHECK (weight_kg > 0),
    is_neutered BOOLEAN      NOT NULL DEFAULT FALSE,
    chip_number VARCHAR(15)  UNIQUE,                               -- ne každé zvíře má čip
    created_at  TIMESTAMP    NOT NULL DEFAULT now()
);

-- ---------------------------------------------------------------------
-- 12) ORDINACE / MÍSTNOSTI
-- ---------------------------------------------------------------------
CREATE TABLE room (
    room_id          SERIAL      PRIMARY KEY,
    clinic_branch_id INT         NOT NULL REFERENCES clinic_branch (clinic_branch_id),
    room_number      VARCHAR(10) NOT NULL,
    room_type        VARCHAR(30) NOT NULL,
    UNIQUE (clinic_branch_id, room_number)
);

-- ---------------------------------------------------------------------
-- 13) NÁVŠTĚVY (TERMÍNY)
-- ---------------------------------------------------------------------
CREATE TABLE appointment (
    appointment_id BIGSERIAL    PRIMARY KEY,
    pet_id         BIGINT       NOT NULL REFERENCES pet (pet_id),
    employee_id    INT          NOT NULL REFERENCES employee (employee_id),
    room_id        INT          REFERENCES room (room_id),         -- volitelné (výjezd)
    scheduled_at   TIMESTAMP    NOT NULL,
    status         VARCHAR(20)  NOT NULL DEFAULT 'planned'
                   CHECK (status IN ('planned', 'completed', 'cancelled', 'no_show')),
    reason         VARCHAR(200) NOT NULL,
    note           VARCHAR(500),
    created_at     TIMESTAMP    NOT NULL DEFAULT now()
);

-- ---------------------------------------------------------------------
-- 14) DIAGNÓZY a 15) VAZBA NÁVŠTĚVA-DIAGNÓZA (M:N)
-- ---------------------------------------------------------------------
CREATE TABLE diagnosis (
    diagnosis_id SERIAL       PRIMARY KEY,
    code         VARCHAR(10)  NOT NULL UNIQUE,
    name         VARCHAR(100) NOT NULL,
    description  VARCHAR(300)
);

CREATE TABLE appointment_diagnosis (
    appointment_id BIGINT NOT NULL REFERENCES appointment (appointment_id) ON DELETE CASCADE,
    diagnosis_id   INT    NOT NULL REFERENCES diagnosis (diagnosis_id),
    PRIMARY KEY (appointment_id, diagnosis_id)
);

-- ---------------------------------------------------------------------
-- 16) ÚKONY (CENÍK) a 17) VAZBA NÁVŠTĚVA-ÚKON (M:N s atributy)
-- ---------------------------------------------------------------------
CREATE TABLE service (
    service_id   SERIAL        PRIMARY KEY,
    name         VARCHAR(100)  NOT NULL UNIQUE,
    base_price   DECIMAL(10,2) NOT NULL CHECK (base_price >= 0),
    duration_min INT           NOT NULL CHECK (duration_min > 0)
);

CREATE TABLE appointment_service (
    appointment_id BIGINT        NOT NULL REFERENCES appointment (appointment_id) ON DELETE CASCADE,
    service_id     INT           NOT NULL REFERENCES service (service_id),
    quantity       INT           NOT NULL DEFAULT 1 CHECK (quantity > 0),
    unit_price     DECIMAL(10,2) NOT NULL CHECK (unit_price >= 0),  -- cena v době úkonu
    PRIMARY KEY (appointment_id, service_id)
);

-- ---------------------------------------------------------------------
-- 18) LÉKY a 19) PŘEDPISY
-- ---------------------------------------------------------------------
CREATE TABLE medication (
    medication_id         SERIAL        PRIMARY KEY,
    name                  VARCHAR(100)  NOT NULL UNIQUE,
    active_substance      VARCHAR(100)  NOT NULL,
    unit_price            DECIMAL(10,2) NOT NULL CHECK (unit_price >= 0),
    stock_quantity        INT           NOT NULL DEFAULT 0 CHECK (stock_quantity >= 0),
    requires_prescription BOOLEAN       NOT NULL DEFAULT TRUE
);

CREATE TABLE prescription (
    prescription_id BIGSERIAL    PRIMARY KEY,
    appointment_id  BIGINT       NOT NULL REFERENCES appointment (appointment_id) ON DELETE CASCADE,
    medication_id   INT          NOT NULL REFERENCES medication (medication_id),
    dosage          VARCHAR(100) NOT NULL,
    duration_days   INT          NOT NULL CHECK (duration_days > 0),
    quantity        INT          NOT NULL DEFAULT 1 CHECK (quantity > 0)
);

-- ---------------------------------------------------------------------
-- 20) FAKTURY (vztah 1:1 s appointment) a 21) PLATBY (1 faktura : N plateb)
-- ---------------------------------------------------------------------
CREATE TABLE invoice (
    invoice_id     BIGSERIAL     PRIMARY KEY,
    appointment_id BIGINT        NOT NULL UNIQUE REFERENCES appointment (appointment_id),
    invoice_number VARCHAR(20)   NOT NULL UNIQUE,
    issued_at      TIMESTAMP     NOT NULL DEFAULT now(),
    due_date       DATE          NOT NULL,
    total_amount   DECIMAL(10,2) NOT NULL CHECK (total_amount >= 0),
    is_paid        BOOLEAN       NOT NULL DEFAULT FALSE
);

CREATE TABLE payment (
    payment_id BIGSERIAL     PRIMARY KEY,
    invoice_id BIGINT        NOT NULL REFERENCES invoice (invoice_id),
    paid_at    TIMESTAMP     NOT NULL DEFAULT now(),
    amount     DECIMAL(10,2) NOT NULL CHECK (amount > 0),
    method     VARCHAR(20)   NOT NULL CHECK (method IN ('cash', 'card', 'bank_transfer'))
);

-- ---------------------------------------------------------------------
-- 22) OČKOVÁNÍ
-- ---------------------------------------------------------------------
CREATE TABLE vaccination (
    vaccination_id BIGSERIAL   PRIMARY KEY,
    pet_id         BIGINT      NOT NULL REFERENCES pet (pet_id) ON DELETE CASCADE,
    employee_id    INT         NOT NULL REFERENCES employee (employee_id),
    vaccine_name   VARCHAR(80) NOT NULL,
    batch_number   VARCHAR(30) NOT NULL,
    vaccinated_at  DATE        NOT NULL,
    valid_until    DATE        NOT NULL,
    CHECK (valid_until > vaccinated_at)
);
