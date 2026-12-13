import db, { sql } from '../../config/db.js'
import { AppError } from '../middleware/errorHandler.js'

// PG (paying guest) renters.
//
// The money rules this module enforces:
//   • On joining, a renter pays the deposit AND the first month's rent (both
//     incoming). Deposit is only ever collected once.
//   • After that only rent is collected, one payment per calendar month.
//   • When the renter leaves, the deposit is handed back — an outgoing payment.
//
// Every rupee movement is a row in sevak_pg_payments, so the ledger is the
// single source of truth and the deposit still held is simply
// "deposits in - deposit refunds out".

const RENTER_SELECT = `
  SELECT
    r.id, r.name, r.phone, r.room,
    r.monthly_rent, r.deposit_amount, r.join_date,
    r.status, r.left_on, r.notes, r.created_at, r.updated_at,
    COALESCE(rent.total, 0)  AS rent_collected,
    COALESCE(rent.months, 0) AS rent_months_paid,
    COALESCE(dep.total, 0)   AS deposit_collected,
    COALESCE(ref.total, 0)   AS deposit_refunded_total,
    COALESCE(cur.total, 0)   AS rent_this_month,
    cur.paid_on              AS rent_paid_on_this_month
  FROM public.sevak_pg_renters r
  LEFT JOIN LATERAL (
    SELECT SUM(amount) AS total, COUNT(*)::int AS months
      FROM public.sevak_pg_payments p
     WHERE p.renter_id = r.id AND p.kind = 'rent'
  ) rent ON true
  LEFT JOIN LATERAL (
    SELECT SUM(amount) AS total
      FROM public.sevak_pg_payments p
     WHERE p.renter_id = r.id AND p.kind = 'deposit'
  ) dep ON true
  LEFT JOIN LATERAL (
    SELECT SUM(amount) AS total
      FROM public.sevak_pg_payments p
     WHERE p.renter_id = r.id AND p.kind = 'deposit_refund'
  ) ref ON true
  LEFT JOIN LATERAL (
    SELECT SUM(amount) AS total, MIN(paid_on) AS paid_on
      FROM public.sevak_pg_payments p
     WHERE p.renter_id = r.id
       AND p.kind = 'rent'
       AND p.period_month = date_trunc('month', CURRENT_DATE)::date
  ) cur ON true
`

const round2 = (n) => Math.round(Number(n) * 100) / 100

function text(value) {
  if (value == null) return null
  const s = String(value).trim()
  return s === '' ? null : s
}

function money(value, label) {
  if (value == null || value === '') return 0
  const n = Number(value)
  if (!Number.isFinite(n) || n < 0) throw new AppError(`${label} must be a non-negative number`, 400)
  return round2(n)
}

function isoDate(value, label) {
  if (value == null || value === '') return null
  const s = String(value).slice(0, 10)
  if (!/^\d{4}-\d{2}-\d{2}$/.test(s)) throw new AppError(`${label} must be a valid date`, 400)
  return s
}

// Accepts "2026-12", "2026-12-19" or a js Date/ISO timestamp and returns the
// first day of that month, which is how period_month is stored.
export function monthStart(value, label = 'Month') {
  if (value == null || value === '') return null
  const s = String(value).slice(0, 10)
  if (/^\d{4}-\d{2}$/.test(s)) return `${s}-01`
  if (/^\d{4}-\d{2}-\d{2}$/.test(s)) return `${s.slice(0, 7)}-01`
  throw new AppError(`${label} must be a valid month`, 400)
}

function todayLocal() {
  const now = new Date()
  return `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}-${String(now.getDate()).padStart(2, '0')}`
}

function currentMonthStart() {
  return `${todayLocal().slice(0, 7)}-01`
}

function mapRenter(row) {
  if (!row) return null
  const depositCollected = round2(row.deposit_collected || 0)
  const depositRefunded = round2(row.deposit_refunded_total || 0)
  const rentThisMonth = round2(row.rent_this_month || 0)
  return {
    ...row,
    monthly_rent: round2(row.monthly_rent || 0),
    deposit_amount: round2(row.deposit_amount || 0),
    rent_collected: round2(row.rent_collected || 0),
    rent_months_paid: Number(row.rent_months_paid || 0),
    deposit_collected: depositCollected,
    deposit_refunded_total: depositRefunded,
    deposit_held: round2(depositCollected - depositRefunded),
    rent_this_month: rentThisMonth,
    rent_paid_this_month: rentThisMonth > 0,
  }
}

export async function listRenters({ status = 'all', q } = {}) {
  const where = []
  const params = []
  if (status === 'active' || status === 'left') {
    params.push(status)
    where.push(`r.status = $${params.length}`)
  }
  const search = text(q)
  if (search) {
    params.push(`%${search}%`)
    where.push(`(r.name ILIKE $${params.length} OR r.phone ILIKE $${params.length} OR r.room ILIKE $${params.length})`)
  }
  const rows = await sql(
    `${RENTER_SELECT}
     ${where.length ? `WHERE ${where.join(' AND ')}` : ''}
     ORDER BY (r.status = 'active') DESC, r.join_date DESC, r.id DESC`,
    params,
  )
  return rows.map(mapRenter)
}

async function loadRenterRow(id) {
  const rows = await sql(`${RENTER_SELECT} WHERE r.id = $1`, [id])
  if (!rows.length) throw new AppError('Renter not found', 404)
  return mapRenter(rows[0])
}

export async function getRenter(id) {
  const renter = await loadRenterRow(id)
  const payments = await sql(
    `SELECT id, kind, direction, amount, period_month, paid_on, note, created_at
       FROM public.sevak_pg_payments
      WHERE renter_id = $1
      ORDER BY paid_on DESC, id DESC`,
    [id],
  )
  return {
    ...renter,
    payments: payments.map((p) => ({ ...p, amount: round2(p.amount || 0) })),
  }
}

async function insertJoinPayments(client, id, { deposit, monthlyRent, joinDate }) {
  // Joining payment: deposit once + first month's rent. Both are incoming.
  if (deposit > 0) {
    await client.query(
      `INSERT INTO public.sevak_pg_payments
         (renter_id, kind, direction, amount, paid_on, note)
       VALUES ($1, 'deposit', 'in', $2, $3, $4)`,
      [id, deposit, joinDate, 'Security deposit collected on joining'],
    )
  }
  if (monthlyRent > 0) {
    await client.query(
      `INSERT INTO public.sevak_pg_payments
         (renter_id, kind, direction, amount, period_month, paid_on, note)
       VALUES ($1, 'rent', 'in', $2, $3, $4, $5)`,
      [id, monthlyRent, monthStart(joinDate), joinDate, 'First month rent collected on joining'],
    )
  }
}

export async function createRenter(input = {}) {
  const name = text(input.name)
  if (!name) throw new AppError('Renter name is required', 400)

  const monthlyRent = money(input.monthlyRent, 'Monthly rent')
  const deposit = money(input.deposit, 'Deposit')
  const joinDate = isoDate(input.joinDate, 'Joining date') || todayLocal()
  const collectNow = input.collectNow !== false

  const client = await db._pool.connect()
  let id
  try {
    await client.query('BEGIN')
    const inserted = await client.query(
      `INSERT INTO public.sevak_pg_renters
         (name, phone, room, monthly_rent, deposit_amount, join_date, notes)
       VALUES ($1, $2, $3, $4, $5, $6, $7)
       RETURNING id`,
      [name, text(input.phone), text(input.room), monthlyRent, deposit, joinDate, text(input.notes)],
    )
    id = inserted.rows[0].id

    if (collectNow) {
      await insertJoinPayments(client, id, { deposit, monthlyRent, joinDate })
    }

    await client.query('COMMIT')
  } catch (err) {
    await client.query('ROLLBACK').catch(() => {})
    if (err?.code === '23505') {
      throw new AppError('A joining payment already exists for this renter', 409)
    }
    throw err
  } finally {
    client.release()
  }

  return getRenter(id)
}

// Batch import from the Excel/CSV sheet. Rows whose active renter already has
// the same name + phone are skipped, so re-uploading a sheet is safe.
export async function importRenters(rows = []) {
  if (!Array.isArray(rows) || rows.length === 0) throw new AppError('No rows to import', 400)
  if (rows.length > 2000) throw new AppError('Import at most 2000 rows at a time', 400)

  const client = await db._pool.connect()
  let imported = 0
  let skipped = 0
  try {
    await client.query('BEGIN')

    for (const input of rows) {
      const name = text(input?.name)
      if (!name) throw new AppError('Every row needs a renter name', 400)

      const phone = text(input.phone)
      const room = text(input.room)
      const monthlyRent = money(input.monthlyRent, 'Monthly rent')
      const deposit = money(input.deposit, 'Deposit')
      const joinDate = isoDate(input.joinDate, 'Joining date') || todayLocal()
      const collectNow = input.collectNow !== false

      const dup = await client.query(
        `SELECT 1
           FROM public.sevak_pg_renters
          WHERE lower(name) = lower($1)
            AND COALESCE(phone, '') = COALESCE($2, '')
            AND status = 'active'
          LIMIT 1`,
        [name, phone],
      )
      if (dup.rows.length) {
        skipped += 1
        continue
      }

      const inserted = await client.query(
        `INSERT INTO public.sevak_pg_renters
           (name, phone, room, monthly_rent, deposit_amount, join_date, notes)
         VALUES ($1, $2, $3, $4, $5, $6, $7)
         RETURNING id`,
        [name, phone, room, monthlyRent, deposit, joinDate, text(input.notes)],
      )

      if (collectNow) {
        await insertJoinPayments(client, inserted.rows[0].id, { deposit, monthlyRent, joinDate })
      }
      imported += 1
    }

    await client.query('COMMIT')
  } catch (err) {
    await client.query('ROLLBACK').catch(() => {})
    if (err?.code === '23505') {
      throw new AppError('One of the rows conflicts with an existing renter payment', 409)
    }
    throw err
  } finally {
    client.release()
  }

  return { imported, skipped }
}


export async function updateRenter(id, input = {}) {
  const current = await loadRenterRow(id)

  const name = input.name !== undefined ? text(input.name) : current.name
  if (!name) throw new AppError('Renter name is required', 400)

  const monthlyRent = input.monthlyRent !== undefined ? money(input.monthlyRent, 'Monthly rent') : current.monthly_rent
  const deposit = input.deposit !== undefined ? money(input.deposit, 'Deposit') : current.deposit_amount
  const joinDate = input.joinDate !== undefined ? isoDate(input.joinDate, 'Joining date') : current.join_date
  const phone = input.phone !== undefined ? text(input.phone) : current.phone
  const room = input.room !== undefined ? text(input.room) : current.room
  const notes = input.notes !== undefined ? text(input.notes) : current.notes

  const client = await db._pool.connect()
  try {
    await client.query('BEGIN')

    // If the deposit amount is corrected after it was collected, keep the
    // single deposit row in step so the held balance stays truthful. It can
    // never be edited below what has already been refunded.
    if (deposit !== current.deposit_amount) {
      const dep = await client.query(
        `SELECT id FROM public.sevak_pg_payments WHERE renter_id = $1 AND kind = 'deposit' LIMIT 1`,
        [id],
      )
      if (dep.rows.length) {
        const refunded = await client.query(
          `SELECT COALESCE(SUM(amount), 0) AS total
             FROM public.sevak_pg_payments
            WHERE renter_id = $1 AND kind = 'deposit_refund'`,
          [id],
        )
        if (deposit < round2(refunded.rows[0].total)) {
          throw new AppError('Deposit cannot be less than the amount already refunded', 400)
        }
        await client.query(
          `UPDATE public.sevak_pg_payments SET amount = $1 WHERE id = $2`,
          [deposit, dep.rows[0].id],
        )
      }
    }

    await client.query(
      `UPDATE public.sevak_pg_renters
          SET name = $2, phone = $3, room = $4, monthly_rent = $5,
              deposit_amount = $6, join_date = $7, notes = $8, updated_at = now()
        WHERE id = $1`,
      [id, name, phone, room, monthlyRent, deposit, joinDate, notes],
    )

    await client.query('COMMIT')
  } catch (err) {
    await client.query('ROLLBACK').catch(() => {})
    throw err
  } finally {
    client.release()
  }

  return getRenter(id)
}

export async function deleteRenter(id) {
  const result = await sql(`DELETE FROM public.sevak_pg_renters WHERE id = $1 RETURNING id`, [id])
  if (!result.length) throw new AppError('Renter not found', 404)
}

// Rent only: deposit is collected exactly once, on joining.
export async function collectRent(id, input = {}) {
  const renter = await loadRenterRow(id)
  if (renter.status !== 'active') throw new AppError('This renter has already left', 400)

  const period = input.periodMonth ? monthStart(input.periodMonth, 'Rent month') : currentMonthStart()
  const joinMonth = renter.join_date ? monthStart(renter.join_date) : null
  if (joinMonth && period < joinMonth) {
    throw new AppError('Rent cannot be collected for a month before the renter joined', 400)
  }

  const amount = input.amount != null && input.amount !== ''
    ? money(input.amount, 'Rent amount')
    : renter.monthly_rent
  if (amount <= 0) throw new AppError('Rent amount must be greater than zero', 400)

  const paidOn = isoDate(input.paidOn, 'Payment date') || todayLocal()

  try {
    await sql(
      `INSERT INTO public.sevak_pg_payments
         (renter_id, kind, direction, amount, period_month, paid_on, note)
       VALUES ($1, 'rent', 'in', $2, $3, $4, $5)`,
      [id, amount, period, paidOn, text(input.note)],
    )
  } catch (err) {
    if (err?.code === '23505') {
      throw new AppError('Rent for this month is already collected for this renter', 409)
    }
    throw err
  }

  return getRenter(id)
}

export async function checkoutRenter(id, input = {}) {
  const renter = await loadRenterRow(id)
  if (renter.status !== 'active') throw new AppError('This renter has already left', 400)

  const leftOn = isoDate(input.leftOn, 'Leaving date') || todayLocal()
  const held = renter.deposit_held
  const refund = input.refundAmount != null && input.refundAmount !== ''
    ? money(input.refundAmount, 'Deposit refund')
    : held

  if (refund > held + 0.005) {
    throw new AppError(`Deposit refund cannot be more than the deposit held (₹${held.toLocaleString('en-IN')})`, 400)
  }

  const client = await db._pool.connect()
  try {
    await client.query('BEGIN')

    if (refund > 0) {
      await client.query(
        `INSERT INTO public.sevak_pg_payments
           (renter_id, kind, direction, amount, paid_on, note)
         VALUES ($1, 'deposit_refund', 'out', $2, $3, $4)`,
        [id, round2(refund), leftOn, text(input.note) || 'Deposit refunded on leaving'],
      )
    }

    await client.query(
      `UPDATE public.sevak_pg_renters
          SET status = 'left', left_on = $2, updated_at = now()
        WHERE id = $1`,
      [id, leftOn],
    )

    await client.query('COMMIT')
  } catch (err) {
    await client.query('ROLLBACK').catch(() => {})
    if (err?.code === '23505') {
      throw new AppError('The deposit for this renter has already been refunded', 409)
    }
    throw err
  } finally {
    client.release()
  }

  return getRenter(id)
}
