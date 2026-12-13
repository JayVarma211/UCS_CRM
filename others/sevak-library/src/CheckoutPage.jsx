import { useState } from 'react'
import { Copy, Check } from 'lucide-react'
import { FORM_META } from './formConfig.js'
import { UPI_APPS, buildUpiUrl } from './upi.js'
import { recordPayment } from './api.js'
import { formatINR, formatDate } from './formUtils.js'

export default function CheckoutPage({ application, onDone }) {
  const [selectedApp, setSelectedApp] = useState(null)
  const [txnId, setTxnId] = useState('')
  const [submitting, setSubmitting] = useState(false)
  const [error, setError] = useState('')
  const [copied, setCopied] = useState(false)

  const fee = application.membership_fee

  const copyUpi = async () => {
    try {
      await navigator.clipboard.writeText(FORM_META.upiId)
      setCopied(true)
      setTimeout(() => setCopied(false), 1800)
    } catch {
      setError('Could not copy the UPI ID. Please type it manually.')
    }
  }

  const pay = (app) => {
    setSelectedApp(app)
    setError('')
    const url = buildUpiUrl(app, {
      vpa: FORM_META.upiId,
      payee: FORM_META.payeeName,
      amount: fee,
      note: application.payment_ref,
    })
    window.open(url, '_blank')
  }

  const submitTxn = async () => {
    const id = txnId.trim()
    if (!id) {
      setError('Please enter the transaction / UTR ID you received after payment.')
      return
    }
    setError('')
    setSubmitting(true)
    try {
      const updated = await recordPayment(application.ref, id)
      onDone(updated)
    } catch (e) {
      setError(e.message)
    } finally {
      setSubmitting(false)
    }
  }

  return (
    <div className="page">
      <header className="form-header">
        <div className="form-header-logo">
          <img src={`${import.meta.env.BASE_URL}sevak-logo.png`} alt="Sevak Library logo" />
        </div>
        <h1>Complete your payment</h1>
        <h2>Your application is saved — pay the fee to finish.</h2>
      </header>

      <div className="card checkout-card">
        <div className="checkout-hero">
          <span className="eyebrow">Amount to pay</span>
          <strong className="amount">{formatINR(fee)}</strong>
          <span className="ref">Ref {application.ref}</span>
        </div>

        <div className="checkout-summary">
          <div className="summary-row">
            <span>Membership plan</span>
            <strong>{application.membership_type}</strong>
          </div>
          <div className="summary-row">
            <span>Period</span>
            <strong>
              {formatDate(application.start_date)} → {formatDate(application.end_date)}
            </strong>
          </div>
        </div>

        <h3 className="checkout-subtitle">Step 1 — Scan and pay</h3>

        <div className="qr-box">
          <div className="qr-canvas">
            <img
              className="qr-img"
              src={`${import.meta.env.BASE_URL}payment-qr.png`}
              alt="Sevak Library UPI payment QR code"
            />
          </div>
          <p className="upi-label">Scan with any UPI app</p>
          <div className="upi-id-row">
            <p className="upi-id">
              UPI ID: <strong>{FORM_META.upiId}</strong>
            </p>
            <button type="button" className="copy-btn" onClick={copyUpi}>
              {copied ? <Check size={13} /> : <Copy size={13} />} {copied ? 'Copied' : 'Copy'}
            </button>
          </div>
          {FORM_META.upiIdAlt && <p className="upi-id-alt">or {FORM_META.upiIdAlt}</p>}
        </div>

        <ol className="pay-steps">
          <li>Open any UPI app — Google Pay, PhonePe, Paytm or BHIM.</li>
          <li>Tap “Scan any QR code” and point the camera at the QR above.</li>
          <li>Enter the amount <strong>{formatINR(fee)}</strong> and complete the payment.</li>
          <li>Open the payment details and copy the <strong>UTR / transaction ID</strong>.</li>
        </ol>

        <p className="help-text pay-steps-note">
          Keep this page open after paying. Your application details stay here, so you can come
          back and enter the UTR below.
        </p>

        <hr className="checkout-divider" />

        <h3 className="checkout-subtitle">Prefer an app on this phone?</h3>
        <p className="help-text">
          Your UPI app may show a security warning when opened this way. Scanning the QR above is
          the most reliable option.
        </p>
        <div className="app-grid">
          {UPI_APPS.map((app) => (
            <button key={app.id} className="app-btn" onClick={() => pay(app)}>
              {app.name}
            </button>
          ))}
        </div>
        {selectedApp && (
          <p className="help-text">
            {selectedApp.name} should open with the amount filled in. If it did not open, tap the
            button again or scan the QR above.
          </p>
        )}

        <hr className="checkout-divider" />

        <h3 className="checkout-subtitle">Step 2 — Enter the UTR</h3>
        <p className="help-text">
          Paste the transaction ID from your UPI app. The library will verify it before approving
          your membership.
        </p>
        <div className={`field ${error ? 'has-error' : ''}`}>
          <label className="field-label" htmlFor="txnId">
            Transaction / UTR ID
          </label>
          <input
            id="txnId"
            className="utr-input"
            type="text"
            value={txnId}
            onChange={(e) => setTxnId(e.target.value)}
            placeholder="e.g. 4155 7219 3840 1045"
            autoComplete="off"
            spellCheck={false}
          />
        </div>

        {error && <p className="error-text">{error}</p>}

        <div className="nav-buttons">
          <button className="btn-primary" onClick={submitTxn} disabled={submitting}>
            {submitting ? 'Submitting…' : 'Submit transaction ID'}
          </button>
        </div>
      </div>

      <footer className="form-footer">
        <p>Sevak Library · Being Sevak Charitable Trust</p>
      </footer>
    </div>
  )
}
