-- PG (paying guest) renters for the Sevak Library tab.
-- Deposit is collected once on joining, rent every month, and the deposit is
-- refunded when the renter leaves. Kept in sync with
-- backend/src/bootstrap/ensureSevakPgSchema.js.

CREATE TABLE IF NOT EXISTS public.sevak_pg_renters (
  id             BIGSERIAL PRIMARY KEY,
  name           TEXT NOT NULL,
  phone          TEXT,
  room           TEXT,
  monthly_rent   NUMERIC(12, 2) NOT NULL DEFAULT 0,
  deposit_amount NUMERIC(12, 2) NOT NULL DEFAULT 0,
  join_date      DATE NOT NULL DEFAULT CURRENT_DATE,
  status         TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'left')),
  left_on        DATE,
  notes          TEXT,
  created_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at     TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS sevak_pg_renters_status
  ON public.sevak_pg_renters (status, join_date DESC);

CREATE TABLE IF NOT EXISTS public.sevak_pg_payments (
  id           BIGSERIAL PRIMARY KEY,
  renter_id    BIGINT NOT NULL REFERENCES public.sevak_pg_renters (id) ON DELETE CASCADE,
  kind         TEXT NOT NULL CHECK (kind IN ('deposit', 'rent', 'deposit_refund')),
  direction    TEXT NOT NULL CHECK (direction IN ('in', 'out')),
  amount       NUMERIC(12, 2) NOT NULL CHECK (amount >= 0),
  period_month DATE,
  paid_on      DATE NOT NULL DEFAULT CURRENT_DATE,
  note         TEXT,
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS sevak_pg_payments_renter
  ON public.sevak_pg_payments (renter_id, paid_on DESC, id DESC);

CREATE UNIQUE INDEX IF NOT EXISTS sevak_pg_one_deposit
  ON public.sevak_pg_payments (renter_id) WHERE kind = 'deposit';

CREATE UNIQUE INDEX IF NOT EXISTS sevak_pg_one_refund
  ON public.sevak_pg_payments (renter_id) WHERE kind = 'deposit_refund';

CREATE UNIQUE INDEX IF NOT EXISTS sevak_pg_rent_once_per_month
  ON public.sevak_pg_payments (renter_id, period_month) WHERE kind = 'rent';
