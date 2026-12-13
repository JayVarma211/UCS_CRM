import db from '../config/db.js';

// Sevak Library verification discounts — adds the discount_amount column on
// boot via ADD COLUMN IF NOT EXISTS (migrations are not auto-run, same
// rationale as ensureSevakRenewalSchema). verifyPayment() writes the reduction
// alongside the discounted membership_fee, so the column must exist.

const COLUMN_STEPS = [
  `ALTER TABLE public.applications ADD COLUMN IF NOT EXISTS discount_amount NUMERIC NOT NULL DEFAULT 0`,
];

async function tableExists(name) {
  const r = await db._pool.query(
    `SELECT 1 FROM information_schema.tables WHERE table_schema='public' AND table_name=$1`,
    [name],
  );
  return r.rows.length > 0;
}

export async function ensureSevakDiscountSchema() {
  if (!(await tableExists('applications'))) return;

  for (const sqlText of COLUMN_STEPS) {
    try {
      await db._pool.query(sqlText);
    } catch (e) {
      // Lost a race with a parallel boot, or the role cannot ALTER. Not fatal:
      // the verify endpoint reports a clear error if the column is missing.
      console.warn('[sevak discount schema] skip:', e?.message || String(e));
    }
  }
}
