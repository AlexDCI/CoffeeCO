CREATE TABLE public.customers (
  customer_id   BIGSERIAL PRIMARY KEY,
  name          text NOT NULL,
  email         text UNIQUE,
  country       text,
  created_at    timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE public.products (
  product_id    BIGSERIAL PRIMARY KEY,
  name          text NOT NULL,
  category      text
);

CREATE TABLE public.orders (
  order_id      BIGSERIAL PRIMARY KEY,
  customer_id   bigint NOT NULL REFERENCES public.customers(customer_id),
  order_date    timestamptz NOT NULL DEFAULT now(),
  status        text NOT NULL CHECK (status IN ('pending','paid','cancelled','refunded')),
  total_amount  numeric(12,2) NOT NULL CHECK (total_amount >= 0)
);

CREATE TABLE public.order_items (
  order_item_id BIGSERIAL PRIMARY KEY,
  order_id      bigint NOT NULL REFERENCES public.orders(order_id) ON DELETE CASCADE,
  product_id    bigint NOT NULL REFERENCES public.products(product_id),
  qty           int NOT NULL CHECK (qty > 0),
  unit_price    numeric(12,2) NOT NULL CHECK (unit_price >= 0)
);

CREATE TABLE public.payments (
  payment_id    BIGSERIAL PRIMARY KEY,
  order_id      bigint NOT NULL REFERENCES public.orders(order_id) ON DELETE CASCADE,
  paid_at       timestamptz NOT NULL DEFAULT now(),
  method        text NOT NULL CHECK (method IN ('card','paypal','cash','bank')),
  amount        numeric(12,2) NOT NULL CHECK (amount >= 0)
);

-- Индексы
CREATE INDEX idx_orders_customer_id      ON public.orders(customer_id);
CREATE INDEX idx_orders_order_date       ON public.orders(order_date);
CREATE INDEX idx_order_items_order_id    ON public.order_items(order_id);
CREATE INDEX idx_order_items_product_id  ON public.order_items(product_id);
CREATE INDEX idx_payments_order_id       ON public.payments(order_id);