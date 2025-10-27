Project summary

CoffeeCo Orders Analytics is a small PostgreSQL project to practice SQL joins and analytics.
You model a simple commerce domain (Customers → Orders → Order Items → Products → Payments), load sample data, and answer questions using well-structured queries (filters, grouping, window functions).

Files

schema.sql — Creates the database schema: 5 tables (customers, orders, order_items, products, payments) with keys, constraints, and indexes.

insert.sql — Seeds sample data (50+ rows per table) using generate_series() and random values.

queries.sql — Example analyses: INNER/LEFT/RIGHT/FULL joins, anti-joins, 3–5 table reports, and window functions.


task.txt — The original assignment/requirements you’re solving.

How to run (super short)

Create a DB (e.g., CfeeCo).

Run schema.sql (create tables + indexes).

Run insert.sql (load sample data).

Explore with queries.sql.

ER Diagram

erDiagram
  CUSTOMERS ||--o{ ORDERS : places
  ORDERS    ||--o{ ORDER_ITEMS : contains
  PRODUCTS  ||--o{ ORDER_ITEMS : referenced_by
  ORDERS    ||--o{ PAYMENTS : paid_by

  CUSTOMERS { bigint customer_id PK
              text   name
              text   email UNIQUE
              text   country
              timestamptz created_at }

  PRODUCTS  { bigint product_id PK
              text   name
              text   category }

  ORDERS    { bigint order_id PK
              bigint customer_id FK
              timestamptz order_date
              text   status
              numeric(12,2) total_amount }

  ORDER_ITEMS { bigint order_item_id PK
                bigint order_id FK
                bigint product_id FK
                int    qty
                numeric(12,2) unit_price }

  PAYMENTS   { bigint payment_id PK
               bigint order_id FK
               timestamptz paid_at
               text   method
               numeric(12,2) amount }
# CoffeeCO
