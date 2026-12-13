import * as XLSX from 'xlsx'
import { cleanMobile, cleanNumber, norm, parseDateValue } from './importParser.js'

// Excel/CSV import for PG renters. The first row is the header row; columns are
// matched by name so the sheet can be in any order. The useful columns are:
//
//   Renter Name | Phone | Room | Monthly Rent | Security Deposit |
//   Joining Date | Payments Collected | Notes
//
// "Payments Collected" answers the joining question — YES records the deposit +
// first month rent as incoming, NO imports the renter with no ledger entries.

const HEADER_ALIASES = {
  name: ['renter name', 'name', 'full name', 'guest name', 'tenant name', 'tenant', 'renter'],
  phone: ['phone', 'mobile', 'mobile no', 'mobile no.', 'mobile number', 'contact', 'contact no', 'phone number'],
  room: ['room', 'room no', 'room no.', 'room number', 'bed', 'room/bed', 'room / bed', 'bed no'],
  monthlyRent: ['monthly rent', 'rent', 'rent per month', 'rent/month', 'monthly amount', 'monthly rental'],
  deposit: ['security deposit', 'deposit', 'deposit amount', 'security amount', 'advance deposit'],
  joinDate: ['joining date', 'join date', 'joined on', 'start date', 'date of joining', 'from date'],
  collectNow: [
    'payments collected', 'payment collected', 'deposit & rent collected',
    'deposit and rent collected', 'collect now', 'paid', 'joining payments',
  ],
  notes: ['notes', 'note', 'remarks', 'remark', 'comments', 'comment'],
}

const YES = ['yes', 'y', 'true', '1', 'paid', 'collected', 'done', 'received']
const NO = ['no', 'n', 'false', '0', 'unpaid', 'not paid', 'pending', 'none']

function buildColMap(headers) {
  const map = {}
  Object.keys(HEADER_ALIASES).forEach((field) => {
    for (const h of headers) {
      const key = norm(h)
      if (!key) continue
      if (HEADER_ALIASES[field].includes(key)) {
        map[field] = h
        break
      }
    }
  })
  return map
}

function toBool(value, fallback = true) {
  if (value == null || String(value).trim() === '') return fallback
  const s = norm(value)
  if (YES.includes(s)) return true
  if (NO.includes(s)) return false
  return fallback
}

function processRow(obj, colMap, index) {
  const get = (field) => {
    const h = colMap[field]
    return h != null ? obj[h] : ''
  }

  const issues = []

  const name = String(get('name') || '').trim()
  if (!name) issues.push('Renter name is required.')

  const phone = cleanMobile(get('phone'))
  if (phone && phone.length !== 10) issues.push('Phone must be a 10-digit number.')

  const rentRaw = get('monthlyRent')
  const rent = cleanNumber(rentRaw)
  if (String(rentRaw ?? '').trim() !== '' && rent == null) {
    issues.push(`Invalid monthly rent "${rentRaw}".`)
  } else if (rent != null && rent < 0) {
    issues.push('Monthly rent cannot be negative.')
  }

  const depositRaw = get('deposit')
  const deposit = cleanNumber(depositRaw)
  if (String(depositRaw ?? '').trim() !== '' && deposit == null) {
    issues.push(`Invalid deposit "${depositRaw}".`)
  } else if (deposit != null && deposit < 0) {
    issues.push('Security deposit cannot be negative.')
  }

  const join = parseDateValue(get('joinDate'))
  if (join.err) issues.push(join.err)

  return {
    key: `${index}-${phone || name}`,
    payload: {
      name: name || null,
      phone: phone || null,
      room: String(get('room') || '').trim() || null,
      monthlyRent: rent == null ? 0 : rent,
      deposit: deposit == null ? 0 : deposit,
      joinDate: join.iso || null,
      collectNow: toBool(get('collectNow'), true),
      notes: String(get('notes') || '').trim() || null,
    },
    issues,
  }
}

export async function parsePgSpreadsheet(file) {
  const buf = await file.arrayBuffer()
  const wb = XLSX.read(buf, { type: 'array', cellDates: true })
  const ws = wb.Sheets[wb.SheetNames[0]]
  const rawRows = XLSX.utils.sheet_to_json(ws, { defval: '', raw: true })
  if (!rawRows || rawRows.length === 0) throw new Error('No data rows found in the file.')

  const colMap = buildColMap(Object.keys(rawRows[0] || {}))
  if (!colMap.name) {
    throw new Error(
      'Could not find the "Renter Name" column. Make sure the first row of your file ' +
      'contains column headings (Renter Name, Phone, Room, Monthly Rent, Security Deposit, ' +
      'Joining Date, Payments Collected, Notes).'
    )
  }

  return rawRows
    .filter((o) => Object.values(o || {}).some((v) => String(v ?? '').trim() !== ''))
    .map((o, i) => processRow(o, colMap, i))
}
