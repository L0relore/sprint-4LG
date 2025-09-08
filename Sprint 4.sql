CREATE DATABASE ventas_DB;


CREATE TABLE credit_cards (
       id varchar(50) PRIMARY KEY,
       user_id varchar(50),
       iban varchar (50),
       pan varchar (50),
       pin varchar(4),
       cvv varchar(4),
       track1 varchar(100),
       track2 varchar(100),
       expiring_date varchar(20)
       
);


LOAD DATA INFILE '/usr/local/mysql-files/credit_cards.csv' 
INTO TABLE credit_cards
FIELDS TERMINATED BY ','
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;


CREATE TABLE companies (
       company_id varchar(15) PRIMARY KEY,
       company_name varchar(250),
       phone varchar(15),
       email varchar(100),
       country varchar(100),
       website varchar(150)
       
);

ALTER TABLE companies
MODIFY COLUMN company_id varchar(50);

LOAD DATA INFILE '/usr/local/mysql-files/companies.csv' 
INTO TABLE companies
FIELDS TERMINATED BY ','
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;



CREATE TABLE users (
       id varchar(50) PRIMARY KEY,
       name varchar(150),
       surname varchar(150),
       phone varchar(150),
       email varchar(150),
       birth_date varchar(150),
       country varchar(150),
       city varchar(150),
       postal_code varchar(100),
       address varchar(225));
 
 
LOAD DATA INFILE '/usr/local/mysql-files/american_users.csv' 
INTO TABLE users
FIELDS TERMINATED BY ',' 
OPTIONALLY ENCLOSED BY '"'  
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;

LOAD DATA INFILE '/usr/local/mysql-files/european_users.csv' 
INTO TABLE users
FIELDS TERMINATED BY ',' 
OPTIONALLY ENCLOSED BY '"' 
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;     



CREATE TABLE transactions (
       id varchar(250) PRIMARY KEY,
       card_id varchar(50),
       business_id varchar(50),
	   timestamp timestamp,
       amount decimal(10,2), 
       declined boolean,
       product_ids varchar(50),
       user_id varchar(50),
       lat float,
       longitude float,
       FOREIGN KEY (user_id) REFERENCES users(id),
  
       FOREIGN KEY (card_id) REFERENCES credit_cards(id),

       FOREIGN KEY (business_id) REFERENCES companies(company_id)
       );       


LOAD DATA LOCAL INFILE '/usr/local/mysql-files/transactions.csv' 
INTO TABLE transactions 
FIELDS TERMINATED BY ';'  
OPTIONALLY ENCLOSED BY '"' 
LINES TERMINATED BY '\n' 
IGNORE 1 ROWS;



select * from transactions;

-- Exercici 1

-- Realitza una subconsulta que mostri tots els usuaris amb més de 80 transaccions utilitzant almenys 2 taules.

SELECT u.id AS Usuarios, u.name AS Nombre, u.surname AS Apellido from users u
WHERE u.id IN (
    SELECT t.user_id
    FROM transactions t
    WHERE declined = 0
    GROUP BY t.user_id
    HAVING COUNT(t.id) > 80
);

-- Exercici 2

-- Mostra la mitjana d'amount per IBAN de les targetes de crèdit a la companyia Donec Ltd, 
-- utilitza almenys 2 taules.
 
 SELECT cc.iban AS IBAN, ROUND(AVG(t.amount), 2) AS Mitjana, c.company_name AS Companya
 FROM transactions t
 JOIN credit_cards cc ON t.user_id = cc.user_id
 JOIN companies c ON t.business_id = c.company_id
 WHERE c.company_name = 'Donec Ltd' AND t.declined = 0
 GROUP BY cc.iban, c.company_name;
 
 -- Nivell 2  -- Nivell 2  -- Nivell 2  -- Nivell 2

-- Crea una nova taula que reflecteixi l'estat de les targetes de crèdit basat en si les últimes tres 
-- transaccions van ser declinades i genera la següent consulta:


CREATE TABLE estado_tarjetas as
SELECT
t.card_id,
CASE
WHEN sum(t. declined) = 3 THEN 'no active'
ELSE 'active'
END as status
FROM(
SELECT
card_id,
declined,
ROW_NUMBER() OVER(partition by card_id order by timestamp DESC) AS rownumber
FROM transactions
)t
WHERE t.rownumber<=3
GROUP BY t.card_id;


ALTER TABLE estado_tarjetas
ADD FOREIGN KEY (card_id) REFERENCES credit_cards(id);


-- Exercici 1-- Quantes targetes estan actives?

SELECT COUNT(*) AS targetes_actives
FROM estado_tarjetas
WHERE status = 'Active';

-- Nivell 3

-- Crea una taula amb la qual puguem unir les dades del nou arxiu products.csv amb la base de dades creada, 
-- tenint en compte que des de transaction tens product_ids. Genera la següent consulta:

CREATE TABLE products (
       id varchar(50) PRIMARY KEY,
       product_name varchar(150),
       price varchar(20),
       colour varchar(20),
       weight float,
       warehouse_id varchar(20)
      
      );
        
LOAD DATA INFILE '/usr/local/mysql-files/products.csv' 
INTO TABLE products
FIELDS TERMINATED BY ',' 
OPTIONALLY ENCLOSED BY '"' 
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;      

-- tabla intermedia 

CREATE TABLE transaction_products (
    id INT PRIMARY KEY AUTO_INCREMENT,
    transaction_id VARCHAR(50) NOT NULL,
    product_id VARCHAR(50) NOT NULL
);


INSERT INTO transaction_products (transaction_id, product_id)
SELECT id, TRIM(product_ids)
FROM transactions
WHERE product_ids IS NOT NULL 
  AND product_ids != ''
  AND product_ids NOT LIKE '%,%';


INSERT INTO transaction_products (transaction_id, product_id)
SELECT id, TRIM(SUBSTRING_INDEX(product_ids, ',', 1))
FROM transactions
WHERE product_ids LIKE '%,%';


INSERT INTO transaction_products (transaction_id, product_id)
SELECT id, 
       TRIM(SUBSTRING_INDEX(SUBSTRING_INDEX(product_ids, ',', 2), ',', -1))
FROM transactions
WHERE product_ids LIKE '%,%'
  AND LENGTH(product_ids) - LENGTH(REPLACE(product_ids, ',', '')) >= 1;


INSERT INTO transaction_products (transaction_id, product_id)
SELECT id, 
       TRIM(SUBSTRING_INDEX(SUBSTRING_INDEX(product_ids, ',', 3), ',', -1))
FROM transactions
WHERE product_ids LIKE '%,%'
  AND LENGTH(product_ids) - LENGTH(REPLACE(product_ids, ',', '')) >= 2;


INSERT INTO transaction_products (transaction_id, product_id)
SELECT id, 
       TRIM(SUBSTRING_INDEX(SUBSTRING_INDEX(product_ids, ',', 4), ',', -1))
FROM transactions
WHERE product_ids LIKE '%,%'
  AND LENGTH(product_ids) - LENGTH(REPLACE(product_ids, ',', '')) >= 3;

-- Registros con product_id null

DELETE FROM transaction_products 
WHERE id IN (
    SELECT id FROM (
        SELECT id FROM transaction_products 
        WHERE product_id IS NULL OR product_id = ''
    ) AS temp
);

ALTER TABLE transaction_products
ADD FOREIGN KEY (transaction_id) REFERENCES transactions(id),
ADD FOREIGN KEY (product_id) REFERENCES products(id);



-- Exercici 1

-- Necessitem conèixer el nombre de vegades que s'ha venut cada producte.

SELECT 
    p.id AS product_id,
    p.product_name AS nombre_producto,
    COUNT(tp.transaction_id) AS ventas_totales
FROM transaction_products tp
JOIN products p ON tp.product_id = p.id
GROUP BY p.id, p.product_name
ORDER BY ventas_totales DESC;  


 