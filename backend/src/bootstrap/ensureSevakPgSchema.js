import db from '../config/db.js'

// PG (paying guest) renters for the Sevak Library panel. Applied on every boot
// because this deployment does not auto-run migrations.
//
// Money rules the schema mirrors:
//   deposit  -> collected once, when the renter joins (incoming)
//   rent     -> collected every month (incoming), one payment per month
//   refund   -> the deposit handed back when the renter leaves (outgoing)
// All three live in sevak_pg_payments so the renter ledger is a single table
// and the deposit balance is always `deposit collected - deposit refunded`.

const STATEMENTS = [
  `CREATE TABLE IF NOT EXISTS public.sevak_pg_renters (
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
   )`,
  `CREATE INDEX IF NOT EXISTS sevak_pg_renters_status
     ON public.sevak_pg_renters (status, join_date DESC)`,
  `CREATE TABLE IF NOT EXISTS public.sevak_pg_payments (
     id           BIGSERIAL PRIMARY KEY,
     renter_id    BIGINT NOT NULL REFERENCES public.sevak_pg_renters (id) ON DELETE CASCADE,
     kind         TEXT NOT NULL CHECK (kind IN ('deposit', 'rent', 'deposit_refund')),
     direction    TEXT NOT NULL CHECK (direction IN ('in', 'out')),
     amount       NUMERIC(12, 2) NOT NULL CHECK (amount >= 0),
     period_month DATE,
     paid_on      DATE NOT NULL DEFAULT CURRENT_DATE,
     note         TEXT,
     created_at   TIMESTAMPTZ NOT NULL DEFAULT now()
   )`,
  `CREATE INDEX IF NOT EXISTS sevak_pg_payments_renter
     ON public.sevak_pg_payments (renter_id, paid_on DESC, id DESC)`,
  // One deposit, one refund, and one rent payment per calendar month per renter.
  // The service reports a friendly 409 before hitting these, but the indexes
  // keep the rule true even if two requests race.
  `CREATE UNIQUE INDEX IF NOT EXISTS sevak_pg_one_deposit
     ON public.sevak_pg_payments (renter_id) WHERE kind = 'deposit'`,
  `CREATE UNIQUE INDEX IF NOT EXISTS sevak_pg_one_refund
     ON public.sevak_pg_payments (renter_id) WHERE kind = 'deposit_refund'`,
  `CREATE UNIQUE INDEX IF NOT EXISTS sevak_pg_rent_once_per_month
     ON public.sevak_pg_payments (renter_id, period_month) WHERE kind = 'rent'`,
]

export async function ensureSevakPgSchema() {
  for (const statement of STATEMENTS) {
    try {
      await db._pool.query(statement)
    } catch (err) {
      console.warn('[sevak pg schema] skip:', err?.message || String(err))
    }
  }
}
