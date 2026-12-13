import { useRef, useState } from 'react'
import {
  AlertTriangle,
  CheckCircle2,
  Download,
  FileSpreadsheet,
  Info,
  Loader2,
  UploadCloud,
  X,
} from 'lucide-react'
import { parsePgSpreadsheet } from './pgImportParser.js'
import { importPgRenters } from './api.js'
import { useToast } from './toast.jsx'
import { formatDate, formatINR } from './formUtils.js'

const ACCEPT = '.xlsx,.xls,.csv'

const TEMPLATE_HEADERS = [
  'Renter Name', 'Phone', 'Room', 'Monthly Rent', 'Security Deposit',
  'Joining Date', 'Payments Collected', 'Notes',
]

function csvCell(value) {
  const s = String(value ?? '')
  return /[",\r\n]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s
}

function downloadTemplate() {
  const rows = [
    TEMPLATE_HEADERS,
    ['Ravi Kumar', '9876543210', 'Room 1 / Bed A', '5000', '10000', '01-12-2026', 'Yes', 'Deposit + first rent collected'],
    ['Sunita Sharma', '9123456780', 'Room 2', '4500', '9000', '01-12-2026', 'No', 'Joined earlier — join only, no ledger entry'],
  ]
  const csv = '\uFEFF' + rows.map((r) => r.map(csvCell).join(',')).join('\r\n')
  const blob = new Blob([csv], { type: 'text/csv;charset=utf-8;' })
  const url = URL.createObjectURL(blob)
  const a = document.createElement('a')
  a.href = url
  a.download = 'pg-renter-import-template.csv'
  document.body.appendChild(a)
  a.click()
  a.remove()
  URL.revokeObjectURL(url)
}

export default function PgImportModal({ onClose, onImported }) {
  const toast = useToast()
  const inputRef = useRef(null)
  const [dragging, setDragging] = useState(false)
  const [fileName, setFileName] = useState('')
  const [rows, setRows] = useState(null)
  const [parseErr, setParseErr] = useState('')
  const [parsing, setParsing] = useState(false)
  const [importing, setImporting] = useState(false)

  const valid = rows ? rows.filter((r) => r.issues.length === 0) : []
  const invalid = rows ? rows.filter((r) => r.issues.length > 0) : []

  const handleFile = async (file) => {
    if (!file) return
    setParseErr('')
    setParsing(true)
    setFileName(file.name)
    try {
      const parsed = await parsePgSpreadsheet(file)
      setRows(parsed)
      if (parsed.length === 0) toast('No renter rows found in the file.', 'error')
    } catch (e) {
      setRows(null)
      setParseErr(e.message || 'Could not read this file.')
    } finally {
      setParsing(false)
    }
  }

  const reset = () => {
    setRows(null)
    setFileName('')
    setParseErr('')
    if (inputRef.current) inputRef.current.value = ''
  }

  const doImport = async () => {
    if (valid.length === 0) return
    setImporting(true)
    try {
      const res = await importPgRenters(valid.map((r) => r.payload))
      const msg = `Imported ${res.imported} renter${res.imported === 1 ? '' : 's'}.`
      const note = res.skipped > 0 ? ` ${res.skipped} skipped (name + phone already active).` : ''
      toast(msg + note, 'success')
      if (res.imported > 0 && onImported) onImported()
      onClose()
    } catch (e) {
      toast(e.message, 'error')
    } finally {
      setImporting(false)
    }
  }

  const showNoFile = !rows && !parsing && !parseErr

  return (
    <div className="modal-overlay" onMouseDown={(e) => { if (e.target === e.currentTarget) onClose() }}>
      <div className="modal-card" style={{ maxWidth: 980 }}>
        <div className="modal-head">
          <h3>Import PG renters from Excel</h3>
          <button type="button" className="drawer-close" onClick={onClose} aria-label="Close"><X size={16} /></button>
        </div>

        <div className="modal-body">
          <div className="pg-import-head">
            <p className="edit-hint" style={{ margin: 0 }}>
              Upload an <b>.xlsx</b>, <b>.xls</b> or <b>.csv</b> file. The first row must be the
              column headings — order does not matter. “Payments Collected = Yes” records the
              deposit and first month rent as incoming for that renter.
            </p>
            <button type="button" className="btn-act" onClick={downloadTemplate} title="Download a sample sheet with the expected headings">
              <Download size={13} /> Template
            </button>
          </div>

          <input
            ref={inputRef}
            type="file"
            accept={ACCEPT}
            className="import-file-input"
            onChange={(e) => handleFile(e.target.files?.[0])}
          />

          {showNoFile && (
            <div
              className={`drop-zone ${dragging ? 'dragging' : ''}`}
              style={{ minHeight: 170, marginTop: 14 }}
              onClick={() => inputRef.current?.click()}
              onDragOver={(e) => { e.preventDefault(); setDragging(true) }}
              onDragLeave={() => setDragging(false)}
              onDrop={(e) => {
                e.preventDefault()
                setDragging(false)
                handleFile(e.dataTransfer.files?.[0])
              }}
            >
              <UploadCloud size={34} className="drop-zone-icon" />
              <strong>Drop your renter sheet here</strong>
              <span className="drop-zone-hint">or click to browse · .xlsx, .xls or .csv</span>
              <span className="drop-zone-note">
                Renter Name · Phone · Room · Monthly Rent · Security Deposit · Joining Date · Payments Collected · Notes
              </span>
            </div>
          )}

          {parsing && (
            <div className="drop-zone" style={{ minHeight: 120, marginTop: 14 }}>
              <Loader2 size={24} className="spin" />
              <p className="admin-sub">Reading {fileName}...</p>
            </div>
          )}

          {parseErr && (
            <div className="import-parse-error" style={{ marginTop: 14 }}>
              <AlertTriangle size={18} />
              <div>
                <strong>Could not read this file.</strong>
                <p>{parseErr}</p>
              </div>
              <button type="button" className="btn-act" onClick={reset}>Try another file</button>
            </div>
          )}

          {rows && (
            <>
              <div className="import-summary" style={{ marginTop: 14 }}>
                <span className="import-summary-item ok">
                  <CheckCircle2 size={15} /> {valid.length} ready to import
                </span>
                <span className={`import-summary-item ${invalid.length ? 'warn' : ''}`}>
                  <Info size={15} /> {invalid.length} need attention
                </span>
                <span className="import-summary-note">
                  Rows with issues are skipped. Renters already active with the same name and
                  phone are skipped by the server, so uploading the same sheet twice is safe.
                </span>
              </div>

              <div className="app-table-wrap import-table-wrap" style={{ marginTop: 12 }}>
                <table className="app-table import-table">
                  <thead>
                    <tr>
                      <th>Renter</th>
                      <th>Phone</th>
                      <th>Room</th>
                      <th>Rent</th>
                      <th>Deposit</th>
                      <th>Joined</th>
                      <th>Joining payments</th>
                      <th>Notes</th>
                      <th>Status</th>
                    </tr>
                  </thead>
                  <tbody>
                    {rows.map((r) => (
                      <tr key={r.key} className={r.issues.length ? 'import-row-err' : 'import-row-ok'}>
                        <td>
                          <strong>{r.payload.name || '—'}</strong>
                          {r.issues.length > 0 && (
                            <div className="import-issues">
                              {r.issues.map((iss, i) => <span key={i}>{iss}</span>)}
                            </div>
                          )}
                        </td>
                        <td className="mono">{r.payload.phone || '—'}</td>
                        <td>{r.payload.room || '—'}</td>
                        <td>{formatINR(r.payload.monthlyRent)}</td>
                        <td>{formatINR(r.payload.deposit)}</td>
                        <td>{r.payload.joinDate ? formatDate(r.payload.joinDate) : 'Today'}</td>
                        <td>
                          {r.payload.collectNow
                            ? <span className="pg-paid"><CheckCircle2 size={13} /> Deposit + rent</span>
                            : <span className="pg-muted">None</span>}
                        </td>
                        <td className="muted-td">{r.payload.notes || '—'}</td>
                        <td>
                          {r.issues.length
                            ? <span className="admin-badge st-rejected">Check row</span>
                            : <span className="admin-badge st-approved">Ready</span>}
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </>
          )}
        </div>

        <div className="modal-foot">
          <button
            type="button"
            className="btn-act"
            onClick={rows ? () => { reset(); inputRef.current?.click() } : onClose}
            disabled={importing}
          >
            {rows ? 'Choose another file' : 'Cancel'}
          </button>
          <button
            type="button"
            className="btn-export import-btn"
            onClick={doImport}
            disabled={importing || valid.length === 0}
          >
            {importing ? <Loader2 size={15} className="spin" /> : <FileSpreadsheet size={15} />}
            {importing ? 'Importing...' : `Import ${valid.length} renter${valid.length === 1 ? '' : 's'}`}
          </button>
        </div>
      </div>
    </div>
  )
}
