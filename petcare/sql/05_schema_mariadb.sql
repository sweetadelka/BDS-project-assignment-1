-- =====================================================================
--  PetCare - DDL skript upravený pro MariaDB 11 (a MySQL 8)
--  Spuštění:  mariadb -u root -p petcare < 05_schema_mariadb.sql
-- ---------------------------------------------------------------------
--  Rozdíly oproti PostgreSQL verzi (01_schema.sql):
--   * SERIAL / BIGSERIAL      -> INT / BIGINT AUTO_INCREMENT
--   * TIMESTAMP DEFAULT now() -> DATETIME DEFAULT CURRENT_TIMESTAMP
--                                (TIMESTAMP v MySQL má rozsah jen 1970-2038)
--   * cizí klíče jako samostatná klauzule FOREIGN KEY (MySQL inline
--     REFERENCES u sloupce tiše ignoruje)
--   * ENGINE=InnoDB (jen InnoDB podporuje cizí klíče a transakce)
--   * utf8mb4 kvůli češtině; BOOLEAN je interně TINYINT(1)
--   * bez CREATE EXTENSION pgcrypto (hash hesla počítá aplikace)
-- =====================================================================
SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 1;

CREATE TABLE address (
    address_id    INT          NOT NULL AUTO_INCREMENT PRIMARY KEY,
    street        VARCHAR(100) NOT NULL,
    house_number  VARCHAR(10)  NOT NULL,
    city          VARCHAR(60)  NOT NULL,
    zip_code      VARCHAR(10)  NOT NULL,
    country       VARCHAR(60)  NOT NULL DEFAULT 'Česká republika'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE person (
    person_id   BIGINT       NOT NULL AUTO_INCREMENT PRIMARY KEY,
    first_name  VARCHAR(50)  NOT NULL,
    last_name   VARCHAR(50)  NOT NULL,
    email       VARCHAR(120) NOT NULL UNIQUE,
    phone       VARCHAR(20),
    birth_date  DATE,
    address_id  INT,
    created_at  DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (address_id) REFERENCES address (address_id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE user_account (
    user_account_id BIGINT       NOT NULL AUTO_INCREMENT PRIMARY KEY,
    person_id       BIGINT       NOT NULL UNIQUE,
    username        VARCHAR(40)  NOT NULL UNIQUE,
    password_hash   VARCHAR(100) NOT NULL,
    is_active       BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at      DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    last_login_at   DATETIME,
    FOREIGN KEY (person_id) REFERENCES person (person_id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE role (
    role_id     INT          NOT NULL AUTO_INCREMENT PRIMARY KEY,
    name        VARCHAR(30)  NOT NULL UNIQUE,
    description VARCHAR(200)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE user_role (
    user_account_id BIGINT   NOT NULL,
    role_id         INT      NOT NULL,
    assigned_at     DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (user_account_id, role_id),
    FOREIGN KEY (user_account_id) REFERENCES user_account (user_account_id) ON DELETE CASCADE,
    FOREIGN KEY (role_id)         REFERENCES role (role_id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE clinic_branch (
    clinic_branch_id INT          NOT NULL AUTO_INCREMENT PRIMARY KEY,
    name             VARCHAR(80)  NOT NULL UNIQUE,
    address_id       INT          NOT NULL,
    phone            VARCHAR(20)  NOT NULL,
    email            VARCHAR(120) NOT NULL,
    opened_at        DATE         NOT NULL,
    FOREIGN KEY (address_id) REFERENCES address (address_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE position (
    position_id INT           NOT NULL AUTO_INCREMENT PRIMARY KEY,
    name        VARCHAR(60)   NOT NULL UNIQUE,
    min_salary  DECIMAL(10,2) NOT NULL,
    max_salary  DECIMAL(10,2) NOT NULL,
    CHECK (min_salary > 0 AND max_salary >= min_salary)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE employee (
    employee_id      INT           NOT NULL AUTO_INCREMENT PRIMARY KEY,
    person_id        BIGINT        NOT NULL UNIQUE,
    position_id      INT           NOT NULL,
    clinic_branch_id INT           NOT NULL,
    salary           DECIMAL(10,2) NOT NULL CHECK (salary > 0),
    hire_date        DATE          NOT NULL,
    bank_account     VARCHAR(34),
    is_active        BOOLEAN       NOT NULL DEFAULT TRUE,
    FOREIGN KEY (person_id)        REFERENCES person (person_id),
    FOREIGN KEY (position_id)      REFERENCES position (position_id),
    FOREIGN KEY (clinic_branch_id) REFERENCES clinic_branch (clinic_branch_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE species (
    species_id INT         NOT NULL AUTO_INCREMENT PRIMARY KEY,
    name       VARCHAR(40) NOT NULL UNIQUE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE breed (
    breed_id   INT         NOT NULL AUTO_INCREMENT PRIMARY KEY,
    species_id INT         NOT NULL,
    name       VARCHAR(60) NOT NULL,
    UNIQUE (species_id, name),
    FOREIGN KEY (species_id) REFERENCES species (species_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE pet (
    pet_id      BIGINT       NOT NULL AUTO_INCREMENT PRIMARY KEY,
    owner_id    BIGINT       NOT NULL,
    breed_id    INT          NOT NULL,
    name        VARCHAR(40)  NOT NULL,
    birth_date  DATE,
    weight_kg   DECIMAL(5,2) CHECK (weight_kg > 0),
    is_neutered BOOLEAN      NOT NULL DEFAULT FALSE,
    chip_number VARCHAR(15)  UNIQUE,
    created_at  DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (owner_id) REFERENCES person (person_id),
    FOREIGN KEY (breed_id) REFERENCES breed (breed_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE room (
    room_id          INT         NOT NULL AUTO_INCREMENT PRIMARY KEY,
    clinic_branch_id INT         NOT NULL,
    room_number      VARCHAR(10) NOT NULL,
    room_type        VARCHAR(30) NOT NULL,
    UNIQUE (clinic_branch_id, room_number),
    FOREIGN KEY (clinic_branch_id) REFERENCES clinic_branch (clinic_branch_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE appointment (
    appointment_id BIGINT       NOT NULL AUTO_INCREMENT PRIMARY KEY,
    pet_id         BIGINT       NOT NULL,
    employee_id    INT          NOT NULL,
    room_id        INT,
    scheduled_at   DATETIME     NOT NULL,
    status         VARCHAR(20)  NOT NULL DEFAULT 'planned'
                   CHECK (status IN ('planned', 'completed', 'cancelled', 'no_show')),
    reason         VARCHAR(200) NOT NULL,
    note           VARCHAR(500),
    created_at     DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (pet_id)      REFERENCES pet (pet_id),
    FOREIGN KEY (employee_id) REFERENCES employee (employee_id),
    FOREIGN KEY (room_id)     REFERENCES room (room_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE diagnosis (
    diagnosis_id INT          NOT NULL AUTO_INCREMENT PRIMARY KEY,
    code         VARCHAR(10)  NOT NULL UNIQUE,
    name         VARCHAR(100) NOT NULL,
    description  VARCHAR(300)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE appointment_diagnosis (
    appointment_id BIGINT NOT NULL,
    diagnosis_id   INT    NOT NULL,
    PRIMARY KEY (appointment_id, diagnosis_id),
    FOREIGN KEY (appointment_id) REFERENCES appointment (appointment_id) ON DELETE CASCADE,
    FOREIGN KEY (diagnosis_id)   REFERENCES diagnosis (diagnosis_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE service (
    service_id   INT           NOT NULL AUTO_INCREMENT PRIMARY KEY,
    name         VARCHAR(100)  NOT NULL UNIQUE,
    base_price   DECIMAL(10,2) NOT NULL CHECK (base_price >= 0),
    duration_min INT           NOT NULL CHECK (duration_min > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE appointment_service (
    appointment_id BIGINT        NOT NULL,
    service_id     INT           NOT NULL,
    quantity       INT           NOT NULL DEFAULT 1 CHECK (quantity > 0),
    unit_price     DECIMAL(10,2) NOT NULL CHECK (unit_price >= 0),
    PRIMARY KEY (appointment_id, service_id),
    FOREIGN KEY (appointment_id) REFERENCES appointment (appointment_id) ON DELETE CASCADE,
    FOREIGN KEY (service_id)     REFERENCES service (service_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE medication (
    medication_id         INT           NOT NULL AUTO_INCREMENT PRIMARY KEY,
    name                  VARCHAR(100)  NOT NULL UNIQUE,
    active_substance      VARCHAR(100)  NOT NULL,
    unit_price            DECIMAL(10,2) NOT NULL CHECK (unit_price >= 0),
    stock_quantity        INT           NOT NULL DEFAULT 0 CHECK (stock_quantity >= 0),
    requires_prescription BOOLEAN       NOT NULL DEFAULT TRUE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE prescription (
    prescription_id BIGINT       NOT NULL AUTO_INCREMENT PRIMARY KEY,
    appointment_id  BIGINT       NOT NULL,
    medication_id   INT          NOT NULL,
    dosage          VARCHAR(100) NOT NULL,
    duration_days   INT          NOT NULL CHECK (duration_days > 0),
    quantity        INT          NOT NULL DEFAULT 1 CHECK (quantity > 0),
    FOREIGN KEY (appointment_id) REFERENCES appointment (appointment_id) ON DELETE CASCADE,
    FOREIGN KEY (medication_id)  REFERENCES medication (medication_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE invoice (
    invoice_id     BIGINT        NOT NULL AUTO_INCREMENT PRIMARY KEY,
    appointment_id BIGINT        NOT NULL UNIQUE,
    invoice_number VARCHAR(20)   NOT NULL UNIQUE,
    issued_at      DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
    due_date       DATE          NOT NULL,
    total_amount   DECIMAL(10,2) NOT NULL CHECK (total_amount >= 0),
    is_paid        BOOLEAN       NOT NULL DEFAULT FALSE,
    FOREIGN KEY (appointment_id) REFERENCES appointment (appointment_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE payment (
    payment_id BIGINT        NOT NULL AUTO_INCREMENT PRIMARY KEY,
    invoice_id BIGINT        NOT NULL,
    paid_at    DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
    amount     DECIMAL(10,2) NOT NULL CHECK (amount > 0),
    method     VARCHAR(20)   NOT NULL CHECK (method IN ('cash', 'card', 'bank_transfer')),
    FOREIGN KEY (invoice_id) REFERENCES invoice (invoice_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE vaccination (
    vaccination_id BIGINT      NOT NULL AUTO_INCREMENT PRIMARY KEY,
    pet_id         BIGINT      NOT NULL,
    employee_id    INT         NOT NULL,
    vaccine_name   VARCHAR(80) NOT NULL,
    batch_number   VARCHAR(30) NOT NULL,
    vaccinated_at  DATE        NOT NULL,
    valid_until    DATE        NOT NULL,
    CHECK (valid_until > vaccinated_at),
    FOREIGN KEY (pet_id)      REFERENCES pet (pet_id) ON DELETE CASCADE,
    FOREIGN KEY (employee_id) REFERENCES employee (employee_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
