DROP SCHEMA IF EXISTS library CASCADE;
CREATE SCHEMA library;
SET search_path TO library;

CREATE TABLE publishers (
    publisher_id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name         VARCHAR(200) NOT NULL UNIQUE,
    city         VARCHAR(100),
    country      VARCHAR(100) NOT NULL DEFAULT 'Россия'
);

CREATE TABLE authors (
    author_id  INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    full_name  VARCHAR(200) NOT NULL,
    birth_year SMALLINT CHECK (birth_year BETWEEN 1 AND 2100),
    country    VARCHAR(100),
    UNIQUE (full_name, birth_year)
);

CREATE TABLE categories (
    category_id        INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name               VARCHAR(100) NOT NULL UNIQUE,
    parent_category_id INT REFERENCES categories(category_id) ON DELETE SET NULL,
    CHECK (parent_category_id IS NULL OR parent_category_id <> category_id)
);

CREATE TABLE books (
    book_id          INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    isbn             VARCHAR(20)  NOT NULL UNIQUE,
    title            VARCHAR(300) NOT NULL,
    publisher_id     INT NOT NULL REFERENCES publishers(publisher_id),
    category_id      INT NOT NULL REFERENCES categories(category_id),
    publication_year SMALLINT NOT NULL CHECK (publication_year BETWEEN 1450 AND 2100),
    pages            SMALLINT CHECK (pages > 0),
    language         CHAR(2) NOT NULL DEFAULT 'ru'
);

CREATE TABLE book_authors (
    book_id      INT NOT NULL REFERENCES books(book_id)     ON DELETE CASCADE,
    author_id    INT NOT NULL REFERENCES authors(author_id) ON DELETE RESTRICT,
    author_order SMALLINT NOT NULL DEFAULT 1 CHECK (author_order > 0),
    PRIMARY KEY (book_id, author_id)
);

CREATE TABLE book_copies (
    copy_id          INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    book_id          INT NOT NULL REFERENCES books(book_id) ON DELETE RESTRICT,
    inventory_number VARCHAR(30) NOT NULL UNIQUE,
    shelf_location   VARCHAR(30),
    acquired_date    DATE NOT NULL DEFAULT CURRENT_DATE,
    price            NUMERIC(8,2) NOT NULL DEFAULT 0 CHECK (price >= 0),
    status           VARCHAR(15) NOT NULL DEFAULT 'available'
                     CHECK (status IN ('available','on_loan','reserved','lost','written_off'))
);

CREATE TABLE readers (
    reader_id       INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    library_card_no VARCHAR(20)  NOT NULL UNIQUE,
    full_name       VARCHAR(200) NOT NULL,
    email           VARCHAR(150) UNIQUE CHECK (email LIKE '%_@_%.__%'),
    phone           VARCHAR(20),
    birth_date      DATE CHECK (birth_date > DATE '1900-01-01'),
    registered_at   DATE NOT NULL DEFAULT CURRENT_DATE,
    is_active       BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE staff (
    staff_id  INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    full_name VARCHAR(200) NOT NULL,
    position  VARCHAR(100) NOT NULL,
    email     VARCHAR(150) UNIQUE,
    hired_at  DATE NOT NULL DEFAULT CURRENT_DATE
);

CREATE TABLE loans (
    loan_id     BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    copy_id     INT NOT NULL REFERENCES book_copies(copy_id),
    reader_id   INT NOT NULL REFERENCES readers(reader_id),
    staff_id    INT NOT NULL REFERENCES staff(staff_id),
    loan_date   DATE NOT NULL DEFAULT CURRENT_DATE,
    due_date    DATE NOT NULL,
    return_date DATE,
    CHECK (due_date >= loan_date),
    CHECK (return_date IS NULL OR return_date >= loan_date)
);

CREATE UNIQUE INDEX ux_loans_one_active_per_copy ON loans(copy_id) WHERE return_date IS NULL;

CREATE TABLE fines (
    fine_id   BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    loan_id   BIGINT NOT NULL REFERENCES loans(loan_id) ON DELETE CASCADE,
    amount    NUMERIC(8,2) NOT NULL CHECK (amount > 0),
    reason    VARCHAR(100) NOT NULL DEFAULT 'Просрочка',
    issued_at DATE NOT NULL DEFAULT CURRENT_DATE,
    paid_at   DATE,
    status    VARCHAR(10) NOT NULL DEFAULT 'unpaid' CHECK (status IN ('unpaid','paid','waived')),
    CHECK ((status = 'paid' AND paid_at IS NOT NULL) OR (status <> 'paid' AND paid_at IS NULL))
);

CREATE TABLE reservations (
    reservation_id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    book_id        INT NOT NULL REFERENCES books(book_id),
    reader_id      INT NOT NULL REFERENCES readers(reader_id),
    reserved_at    TIMESTAMP NOT NULL DEFAULT now(),
    expires_at     TIMESTAMP NOT NULL,
    status         VARCHAR(10) NOT NULL DEFAULT 'active'
                   CHECK (status IN ('active','fulfilled','cancelled','expired')),
    CHECK (expires_at > reserved_at)
);

CREATE INDEX idx_books_publisher    ON books(publisher_id);
CREATE INDEX idx_books_category     ON books(category_id);
CREATE INDEX idx_book_authors_author ON book_authors(author_id);
CREATE INDEX idx_copies_book        ON book_copies(book_id);
CREATE INDEX idx_loans_reader       ON loans(reader_id);
CREATE INDEX idx_loans_staff        ON loans(staff_id);
CREATE INDEX idx_fines_loan         ON fines(loan_id);
CREATE INDEX idx_resv_book          ON reservations(book_id);
CREATE INDEX idx_resv_reader        ON reservations(reader_id);
SET search_path TO library;

INSERT INTO publishers (name, city, country) VALUES
 ('Эксмо', 'Москва', 'Россия'), ('АСТ', 'Москва', 'Россия'),
 ('Росмэн', 'Москва', 'Россия'), ('Питер', 'Санкт-Петербург', 'Россия'),
 ('Penguin Books', 'London', 'UK');

INSERT INTO authors (full_name, birth_year, country) VALUES
 ('Толстой Лев Николаевич', 1828, 'Россия'), ('Достоевский Фёдор Михайлович', 1821, 'Россия'),
 ('Гаглоев Евгений Фронтикович', 1978, 'Россия'), ('Стругацкий Аркадий Натанович', 1925, 'Россия'),
 ('Стругацкий Борис Натанович', 1933, 'Россия'), ('Оруэлл Джордж', 1903, 'UK'),
 ('Мартин Роберт', 1952, 'США'), ('Хокинг Стивен', 1942, 'UK');

INSERT INTO categories (name) VALUES ('Классика'), ('Фантастика'), ('Программирование'), ('Фэнтези'), ('Научпоп');
INSERT INTO categories (name, parent_category_id)
 SELECT 'Антиутопия', category_id FROM categories WHERE name='Фантастика';

INSERT INTO books (isbn,title,publisher_id,category_id,publication_year,pages,language)
SELECT v.isbn, v.title, p.publisher_id, c.category_id, v.yr, v.pages, v.lang
FROM (VALUES
 ('978-5-04-000001-1','Война и мир','Эксмо','Классика',2018,1300,'ru'),
 ('978-5-04-000002-8','Преступление и наказание','Эксмо','Классика',2019,608,'ru'),
 ('978-5-17-000003-5','Зерцалия. Иллюзион','Росмэн','Фэнтези',2020,480,'ru'),
 ('978-5-17-000004-2','Пикник на обочине','АСТ','Фантастика',2017,224,'ru'),
 ('978-5-17-000005-9','Понедельник начинается в субботу','АСТ','Фантастика',2016,320,'ru'),
 ('978-0-14-000006-6','1984','Penguin Books','Антиутопия',2021,328,'en'),
 ('978-5-49-000007-3','Чистый код','Питер','Программирование',2022,464,'ru'),
 ('978-5-17-000008-0','Краткая история времени','АСТ','Научпоп',2019,256,'ru')
) AS v(isbn,title,pub,cat,yr,pages,lang)
JOIN publishers p ON p.name = v.pub
JOIN categories c ON c.name = v.cat;

INSERT INTO book_authors (book_id, author_id, author_order)
SELECT b.book_id, a.author_id, v.ord
FROM (VALUES
 ('978-5-04-000001-1','Толстой Лев Николаевич',1),
 ('978-5-04-000002-8','Достоевский Фёдор Михайлович',1),
 ('978-5-17-000003-5','Гаглоев Евгений Фронтикович',1),
 ('978-5-17-000004-2','Стругацкий Аркадий Натанович',1),
 ('978-5-17-000004-2','Стругацкий Борис Натанович',2),
 ('978-5-17-000005-9','Стругацкий Аркадий Натанович',1),
 ('978-5-17-000005-9','Стругацкий Борис Натанович',2),
 ('978-0-14-000006-6','Оруэлл Джордж',1),
 ('978-5-49-000007-3','Мартин Роберт',1),
 ('978-5-17-000008-0','Хокинг Стивен',1)
) AS v(isbn,author,ord)
JOIN books b ON b.isbn = v.isbn
JOIN authors a ON a.full_name = v.author;

-- по 5 экземпляров каждой книги
INSERT INTO book_copies (book_id, inventory_number, shelf_location, acquired_date, price)
SELECT b.book_id,
       'INV-' || lpad(b.book_id::text,4,'0') || '-' || g,
       'A-' || (b.book_id % 10),
       DATE '2023-01-01' + (b.book_id * g),
       300 + (b.book_id * 37) % 500
FROM books b CROSS JOIN generate_series(1,5) g;

INSERT INTO staff (full_name, position, email, hired_at) VALUES
 ('Иванова Анна Сергеевна','Библиотекарь','ivanova@lib.example','2020-03-01'),
 ('Мубаракшин Камиль Рафикович','Библиотекарь','kamill.mub.sh@lib.example','2021-09-15'),
 ('Смирнова Ольга Ивановна','Заведующая','smirnova@lib.example','2018-01-10');

INSERT INTO readers (library_card_no, full_name, email, phone, birth_date, registered_at)
SELECT 'LC-' || lpad(g::text,6,'0'),
       'Читатель №' || g,
       'reader' || g || '@example.com',
       '+7900' || lpad(g::text,7,'0'),
       DATE '1970-01-01' + (g * 37 % 12000),
       DATE '2023-01-01' + (g % 300)
FROM generate_series(1,500) g;

SELECT setseed(0.42);
INSERT INTO loans (copy_id, reader_id, staff_id, loan_date, due_date, return_date)
SELECT copy_id, reader_id, staff_id, ld, ld + 14, ld + dur
FROM (
  SELECT 1 + floor(random() * (SELECT count(*) FROM book_copies))::int AS copy_id,
         1 + floor(random() * 500)::int AS reader_id,
         1 + floor(random() * 3)::int   AS staff_id,
         DATE '2024-01-01' + floor(random() * 700)::int AS ld,
         3 + floor(random() * 30)::int  AS dur
  FROM generate_series(1, 20000)
) t;

-- Активные выдачи (книги на руках)
INSERT INTO loans (copy_id, reader_id, staff_id, loan_date, due_date, return_date)
SELECT g, g, 1 + g % 3, CURRENT_DATE - (g * 2), CURRENT_DATE - (g * 2) + 14, NULL
FROM generate_series(1, 15) g;
UPDATE book_copies SET status = 'on_loan'
WHERE copy_id IN (SELECT copy_id FROM loans WHERE return_date IS NULL);

-- Штраф за просрочку: 5 рублей в день
INSERT INTO fines (loan_id, amount, issued_at, status, paid_at)
SELECT loan_id, (return_date - due_date) * 5.00, return_date,
       CASE WHEN loan_id % 3 = 0 THEN 'paid' ELSE 'unpaid' END,
       CASE WHEN loan_id % 3 = 0 THEN return_date + 3 END
FROM loans WHERE return_date > due_date;

INSERT INTO reservations (book_id, reader_id, reserved_at, expires_at, status) VALUES
 (1, 10, now() - interval '1 day', now() + interval '2 days', 'active'),
 (3, 11, now() - interval '10 days', now() - interval '7 days', 'expired'),
 (6, 12, now() - interval '5 days', now() - interval '4 days', 'fulfilled');

ANALYZE;
-- 4. Запрос с CTE: самые востребованные книги с 2025 года,
--    у которых число выдач выше среднего по библиотеке.
SET search_path TO library;

SELECT (SELECT count(*) FROM books)        AS books,        -- ожидается 8
       (SELECT count(*) FROM book_authors) AS book_authors, -- ожидается 10
       (SELECT count(*) FROM book_copies)  AS copies;       -- ожидается 40

SELECT b.title, a.full_name
FROM books b
LEFT JOIN book_authors ba ON ba.book_id = b.book_id
LEFT JOIN authors a ON a.author_id = ba.author_id
WHERE a.author_id IS NULL;                                  -- ожидается 0 строк


WITH book_stats AS (                       -- CTE 1: статистика по книгам
    SELECT b.book_id,
           b.title,
           COUNT(*)                                   AS loans_cnt,
           ROUND(AVG(l.return_date - l.loan_date), 1) AS avg_days_on_hand
    FROM loans l
    JOIN book_copies bc ON bc.copy_id = l.copy_id
    JOIN books b        ON b.book_id  = bc.book_id
    WHERE l.loan_date >= DATE '2025-01-01'
    GROUP BY b.book_id, b.title
),
overall AS (                               -- CTE 2: среднее по всем книгам
    SELECT AVG(loans_cnt) AS avg_loans FROM book_stats
)
SELECT bs.title,
       bs.loans_cnt,
       bs.avg_days_on_hand,
       ROUND(bs.loans_cnt / o.avg_loans, 2) AS ratio_to_average
FROM book_stats bs
CROSS JOIN overall o
WHERE bs.loans_cnt > o.avg_loans           -- фильтр по агрегату из CTE
ORDER BY bs.loans_cnt DESC
LIMIT 5;
-- 5. JOIN: читатель + книга + статус выдачи + штраф (ноябрь 2025 – далее).
--    INNER JOIN: loans-readers-book_copies-books-staff; LEFT JOIN: fines (штраф есть не всегда).
SET search_path TO library;

SELECT r.full_name                          AS reader,
       b.title                              AS book,
       bc.inventory_number,
       s.full_name                          AS issued_by,
       l.loan_date, l.due_date, l.return_date,
       CASE WHEN l.return_date IS NULL AND l.due_date < CURRENT_DATE THEN 'просрочена, не возвращена'
            WHEN l.return_date IS NULL                              THEN 'на руках'
            WHEN l.return_date > l.due_date                         THEN 'возвращена с опозданием'
            ELSE 'возвращена вовремя' END   AS loan_state,
       COALESCE(f.amount, 0)                AS fine_amount,
       COALESCE(f.status, 'нет штрафа')     AS fine_status
FROM loans l
INNER JOIN readers r       ON r.reader_id = l.reader_id
INNER JOIN book_copies bc  ON bc.copy_id  = l.copy_id
INNER JOIN books b         ON b.book_id   = bc.book_id
INNER JOIN staff s         ON s.staff_id  = l.staff_id
LEFT  JOIN fines f         ON f.loan_id   = l.loan_id
WHERE l.loan_date >= DATE '2025-11-01'
ORDER BY l.loan_date DESC, r.full_name
LIMIT 50;

-- Книги, которые никогда не выдавались
SELECT b.title
FROM books b
LEFT JOIN book_copies bc ON bc.book_id = b.book_id
LEFT JOIN loans l        ON l.copy_id  = bc.copy_id
WHERE l.loan_id IS NULL
GROUP BY b.title;
-- 6. Оконные функции: динамика выдач по категориям по месяцам.
SET search_path TO library;

WITH monthly AS (
    SELECT c.name                                  AS category,
           date_trunc('month', l.loan_date)::date  AS month,
           COUNT(*)                                AS loans_cnt
    FROM loans l
    JOIN book_copies bc ON bc.copy_id = l.copy_id
    JOIN books b        ON b.book_id  = bc.book_id
    JOIN categories c   ON c.category_id = b.category_id
    GROUP BY c.name, date_trunc('month', l.loan_date)
)
SELECT category, month, loans_cnt,
       LAG(loans_cnt) OVER w                                   AS prev_month,
       loans_cnt - LAG(loans_cnt) OVER w                       AS diff_to_prev,
       SUM(loans_cnt) OVER (PARTITION BY category ORDER BY month) AS running_total,
       ROUND(AVG(loans_cnt) OVER (PARTITION BY category ORDER BY month
             ROWS BETWEEN 2 PRECEDING AND CURRENT ROW), 1)     AS moving_avg_3m,
       RANK() OVER (PARTITION BY month ORDER BY loans_cnt DESC) AS rank_in_month
FROM monthly
WINDOW w AS (PARTITION BY category ORDER BY month)
ORDER BY category, month;
SET search_path TO library;

DROP INDEX IF EXISTS idx_loans_loan_date;
DROP INDEX IF EXISTS idx_loans_copy;

EXPLAIN (ANALYZE, BUFFERS)
WITH book_stats AS (
    SELECT b.book_id, b.title, COUNT(*) AS loans_cnt,
           ROUND(AVG(l.return_date - l.loan_date), 1) AS avg_days_on_hand
    FROM loans l
    JOIN book_copies bc ON bc.copy_id = l.copy_id
    JOIN books b        ON b.book_id  = bc.book_id
    WHERE l.loan_date >= DATE '2025-11-01'
    GROUP BY b.book_id, b.title
),
overall AS (SELECT AVG(loans_cnt) AS avg_loans FROM book_stats)
SELECT bs.title, bs.loans_cnt, bs.avg_days_on_hand,
       ROUND(bs.loans_cnt / o.avg_loans, 2) AS ratio_to_average
FROM book_stats bs CROSS JOIN overall o
WHERE bs.loans_cnt > o.avg_loans
ORDER BY bs.loans_cnt DESC LIMIT 5;

CREATE INDEX idx_loans_loan_date ON loans(loan_date) INCLUDE (copy_id, return_date);
ANALYZE loans;

EXPLAIN (ANALYZE, BUFFERS)
WITH book_stats AS (
    SELECT b.book_id, b.title, COUNT(*) AS loans_cnt,
           ROUND(AVG(l.return_date - l.loan_date), 1) AS avg_days_on_hand
    FROM loans l
    JOIN book_copies bc ON bc.copy_id = l.copy_id
    JOIN books b        ON b.book_id  = bc.book_id
    WHERE l.loan_date >= DATE '2025-11-01'
    GROUP BY b.book_id, b.title
),
overall AS (SELECT AVG(loans_cnt) AS avg_loans FROM book_stats)
SELECT bs.title, bs.loans_cnt, bs.avg_days_on_hand,
       ROUND(bs.loans_cnt / o.avg_loans, 2) AS ratio_to_average
FROM book_stats bs CROSS JOIN overall o
WHERE bs.loans_cnt > o.avg_loans
ORDER BY bs.loans_cnt DESC LIMIT 5;

-- Индекс для поиска активных/просроченных выдач по экземпляру
CREATE INDEX idx_loans_copy ON loans(copy_id);
DROP SCHEMA IF EXISTS olap CASCADE;
CREATE SCHEMA olap;
SET search_path TO olap;

CREATE TABLE dim_date (
    date_key     INT PRIMARY KEY,           -- YYYYMMDD
    full_date    DATE NOT NULL UNIQUE,
    year         SMALLINT NOT NULL,
    quarter      SMALLINT NOT NULL,
    month        SMALLINT NOT NULL,
    month_name   VARCHAR(20) NOT NULL,
    day          SMALLINT NOT NULL,
    day_of_week  SMALLINT NOT NULL,         -- 1=пн … 7=вс
    is_weekend   BOOLEAN NOT NULL
);

CREATE TABLE dim_reader (
    reader_key      INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    reader_id       INT NOT NULL UNIQUE,    -- бизнес-ключ из OLTP
    library_card_no VARCHAR(20) NOT NULL,
    full_name       VARCHAR(200) NOT NULL,
    age_group       VARCHAR(10) NOT NULL,   -- '<18','18-35','36-60','60+'
    registered_year SMALLINT NOT NULL
);

CREATE TABLE dim_book (
    book_key         INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    book_id          INT NOT NULL UNIQUE,
    isbn             VARCHAR(20) NOT NULL,
    title            VARCHAR(300) NOT NULL,
    authors          TEXT,                  -- авторы строкой через запятую
    publisher        VARCHAR(200) NOT NULL,
    publisher_city   VARCHAR(100),
    category         VARCHAR(100) NOT NULL,
    parent_category  VARCHAR(100),
    publication_year SMALLINT NOT NULL,
    language         CHAR(2) NOT NULL
);

CREATE TABLE dim_staff (
    staff_key INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    staff_id  INT NOT NULL UNIQUE,
    full_name VARCHAR(200) NOT NULL,
    position  VARCHAR(100) NOT NULL
);

CREATE TABLE fact_loans (
    loan_id          BIGINT PRIMARY KEY,                    -- вырожденное измерение
    loan_date_key    INT NOT NULL REFERENCES dim_date(date_key),
    due_date_key     INT NOT NULL REFERENCES dim_date(date_key),
    return_date_key  INT REFERENCES dim_date(date_key),     -- NULL, если книга на руках
    reader_key       INT NOT NULL REFERENCES dim_reader(reader_key),
    book_key         INT NOT NULL REFERENCES dim_book(book_key),
    staff_key        INT NOT NULL REFERENCES dim_staff(staff_key),
    loans_cnt        SMALLINT NOT NULL DEFAULT 1,           -- аддитивная мера
    loan_days        INT,                                   -- фактический срок на руках
    overdue_days     INT NOT NULL DEFAULT 0,
    fine_amount      NUMERIC(10,2) NOT NULL DEFAULT 0       -- аддитивная мера
);
CREATE INDEX idx_fact_loan_date ON fact_loans(loan_date_key);
CREATE INDEX idx_fact_reader    ON fact_loans(reader_key);
CREATE INDEX idx_fact_book      ON fact_loans(book_key);
CREATE INDEX idx_fact_staff     ON fact_loans(staff_key);

INSERT INTO dim_date
SELECT to_char(d,'YYYYMMDD')::int, d, EXTRACT(year FROM d), EXTRACT(quarter FROM d),
       EXTRACT(month FROM d), to_char(d,'TMMonth'), EXTRACT(day FROM d),
       EXTRACT(isodow FROM d), EXTRACT(isodow FROM d) >= 6
FROM generate_series(DATE '2023-01-01', DATE '2027-12-31', interval '1 day') AS g(d);

INSERT INTO dim_reader (reader_id, library_card_no, full_name, age_group, registered_year)
SELECT reader_id, library_card_no, full_name,
       CASE WHEN birth_date IS NULL THEN '18-35'
            WHEN age(birth_date) < interval '18 years' THEN '<18'
            WHEN age(birth_date) < interval '36 years' THEN '18-35'
            WHEN age(birth_date) < interval '61 years' THEN '36-60'
            ELSE '60+' END,
       EXTRACT(year FROM registered_at)
FROM library.readers;

INSERT INTO dim_book (book_id, isbn, title, authors, publisher, publisher_city,
                      category, parent_category, publication_year, language)
SELECT b.book_id, b.isbn, b.title,
       (SELECT string_agg(a.full_name, ', ' ORDER BY ba.author_order)
          FROM library.book_authors ba JOIN library.authors a USING (author_id)
         WHERE ba.book_id = b.book_id),
       p.name, p.city, c.name, pc.name, b.publication_year, b.language
FROM library.books b
JOIN library.publishers p ON p.publisher_id = b.publisher_id
JOIN library.categories c ON c.category_id = b.category_id
LEFT JOIN library.categories pc ON pc.category_id = c.parent_category_id;

INSERT INTO dim_staff (staff_id, full_name, position)
SELECT staff_id, full_name, position FROM library.staff;

INSERT INTO fact_loans (loan_id, loan_date_key, due_date_key, return_date_key,
                        reader_key, book_key, staff_key, loan_days, overdue_days, fine_amount)
SELECT l.loan_id,
       to_char(l.loan_date,'YYYYMMDD')::int,
       to_char(l.due_date,'YYYYMMDD')::int,
       to_char(l.return_date,'YYYYMMDD')::int,
       dr.reader_key, db.book_key, ds.staff_key,
       l.return_date - l.loan_date,
       GREATEST(COALESCE(l.return_date, CURRENT_DATE) - l.due_date, 0),
       COALESCE(f.total_fine, 0)
FROM library.loans l
JOIN library.book_copies bc ON bc.copy_id = l.copy_id
JOIN olap.dim_reader dr ON dr.reader_id = l.reader_id
JOIN olap.dim_book   db ON db.book_id   = bc.book_id
JOIN olap.dim_staff  ds ON ds.staff_id  = l.staff_id
LEFT JOIN (SELECT loan_id, SUM(amount) AS total_fine FROM library.fines GROUP BY loan_id) f
       ON f.loan_id = l.loan_id;

-- Пример аналитического запроса по звезде: выдачи и штрафы по кварталам и категориям
SELECT d.year, d.quarter, b.category,
       SUM(f.loans_cnt) AS loans, ROUND(AVG(f.loan_days),1) AS avg_days, SUM(f.fine_amount) AS fines
FROM fact_loans f
JOIN dim_date d ON d.date_key = f.loan_date_key
JOIN dim_book b ON b.book_key = f.book_key
GROUP BY d.year, d.quarter, b.category
ORDER BY d.year, d.quarter, loans DESC;
