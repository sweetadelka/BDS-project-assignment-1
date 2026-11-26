# PetCare – Informační systém veterinárních klinik

**Předmět:** BPC-BDS
**Projekt:** Project Assignment 1  
**Autor:** Adéla Svobodová (283557)

---

## 1. Popis projektu

PetCare je návrh databázového řešení pro informační systém sítě veterinárních klinik. Cílem projektu je vytvořit centralizovanou databázi, která umožní evidenci klientů, jejich zvířat, zaměstnanců, poboček, návštěv, diagnóz, léčebných úkonů, léků, očkování, faktur a plateb.

Systém je navržen pro několik skupin uživatelů – klienty, recepční, veterináře, veterinární sestry a vedení kliniky. Jednotlivým rolím jsou přiřazena odpovídající oprávnění pro práci s daty.

Důležitou součástí návrhu je také zabezpečení osobních a citlivých údajů, zachování integrity dat a optimalizace databázových operací.

## 2. Použité technologie

- **PostgreSQL 17** – hlavní databázový systém.
- **SQL** – tvorba databázového schématu, manipulace s daty a databázové objekty.
- **Docker** – spuštění databázového prostředí.
- **pgAdmin** – správa a kontrola databáze.
- **MariaDB 11.8** – alternativní varianta databázového schématu.

## 3. Struktura projektu

Projekt je rozdělen do následujících složek:

- `sql/` – SQL skripty pro vytvoření databáze, vložení testovacích dat a jednotlivé úlohy.
- `diagrams/` – databázové diagramy, ERD a další schémata.
- `config/` – konfigurační soubory databázového serveru a nastavení jeho zabezpečení.

## 4. Návrh databáze

Databázový model je vytvořen pomocí ERD diagramu v Crow's Foot notaci a normalizován do třetí normální formy (3NF).

Databáze obsahuje celkem **22 tabulek**, které pokrývají následující oblasti:

- Evidence osob, uživatelských účtů a uživatelských rolí.
- Evidence zaměstnanců, pracovních pozic a poboček kliniky.
- Evidence zvířat, jejich druhů, plemen a majitelů.
- Správa ordinací, návštěv, diagnóz a provedených úkonů.
- Evidence léků, předpisů a očkování.
- Vystavování faktur a evidence plateb.

Databázové vazby využívají primární a cizí klíče, unikátní omezení a další integritní pravidla.

## 5. SQL a zabezpečení

Druhá část projektu se zaměřuje na praktické využití SQL a bezpečnostní mechanismy databáze.

Zpracované oblasti zahrnují:

- Základní SQL dotazy a manipulaci s daty (SELECT, INSERT, UPDATE, DELETE, ALTER TABLE).
- Filtrování, řazení a agregaci dat.
- Spojování tabulek pomocí JOIN.
- Poddotazy, množinové operace a práci s časovými údaji.
- Ukládání a optimalizaci dotazů pomocí indexů.
- Uložené procedury, uživatelsky definované funkce a triggery.
- Pohledy a materializované pohledy.
- Správu databázových schémat, rolí a oprávnění.
- Šifrování citlivých údajů pomocí rozšíření pgcrypto.
- Row Level Security (RLS).
- Auditování změn v databázi.
- Zabezpečení připojení pomocí SSL/TLS a konfiguraci pg_hba.conf.
- Optimalizaci výkonu a správu datového úložiště.

## 6. Databázové zabezpečení

Při návrhu databáze byl kladen důraz na ochranu osobních a citlivých údajů.

Implementované bezpečnostní mechanismy zahrnují:

- Hashování hesel pomocí bcrypt.
- Šifrování vybraných citlivých údajů pomocí pgcrypto.
- Omezení přístupu k citlivým sloupcům podle databázových rolí.
- Row Level Security pro oddělení dat jednotlivých klientů.
- Auditování změn v důležitých tabulkách.
- Omezení databázových připojení a zabezpečení komunikace pomocí SSL/TLS.

## 7. Spuštění databáze

Pro vytvoření databázového schématu v PostgreSQL 17 je k dispozici SQL skript:

`sql/01_schema.sql`

Skript lze spustit například pomocí nástroje `psql`:

```bash
psql -U postgres -d petcare -f sql/01_schema.sql
```

Další SQL skripty obsahují testovací data, jednotlivé databázové úlohy a konfiguraci potřebnou pro praktické ověření funkcionality.

Pro alternativní databázový systém MariaDB je připravena upravená verze schématu:

`sql/05_schema_mariadb.sql`

## 8. Autor

**Adéla Svobodová**  
VUT v Brně  
Předmět BPC-BDS

---

Projekt byl vytvořen v rámci předmětu BPC-BDS jako Project Assignment 1.
