import { useCallback, useEffect, useState } from 'react'
import { ClipboardList, Tag, UploadCloud, AlertTriangle, Loader2, BookOpen, House, MessageCircle, IndianRupee, Settings } from 'lucide-react'
import './admin.css'
import './member-status.css'
import { ToastProvider } from './toast.jsx'
import { listApplications } from './api.js'
import Dashboard from './Dashboard.jsx'
import Applications from './Applications.jsx'
import Coupons from './Coupons.jsx'
import ImportMembers from './ImportMembers.jsx'
import ApplicationDetail from './ApplicationDetail.jsx'
import DrillListModal from './DrillListModal.jsx'
import WhatsAppAlerts from './WhatsAppAlerts.jsx'
import Plans from './Plans.jsx'
import PgRenters from './PgRenters.jsx'

const TABS = [
  { key: 'applications', label: 'Applications', icon: <ClipboardList size={15} /> },
  { key: 'pg', label: 'PG', icon: <House size={15} /> },
  { key: 'coupons', label: 'Coupons', icon: <Tag size={15} /> }
]

const SETTINGS_TAB = { key: 'settings', label: 'Settings', icon: <Settings size={15} /> }

const SETTINGS_TABS = [
  { key: 'plans', label: 'Plans & Rates', icon: <IndianRupee size={14} /> },
  { key: 'whatsapp', label: 'WhatsApp', icon: <MessageCircle size={14} /> },
  { key: 'import', label: 'Import members', icon: <UploadCloud size={14} /> }
]

function SevakLibraryView({ canManageSettings = false }) {
  const [tab, setTab] = useState('applications')
  const [settingsTab, setSettingsTab] = useState('plans')
  const [rows, setRows] = useState(null)
  const [error, setError] = useState('')
  const [selected, setSelected] = useState(null)
  const [drill, setDrill] = useState({ id: 0, filters: {} })
  const [drillFilters, setDrillFilters] = useState(null)
  const [editOnOpen, setEditOnOpen] = useState(false)

  const load = useCallback(async () => {
    setError('')
    try {
      const res = await listApplications({ limit: 200 })
      setRows(res.data || [])
    } catch (e) {
      setRows([])
      setError(e.message)
    }
  }, [])

  useEffect(() => {
    load()
  }, [load])

  const openDetail = (row, opts = {}) => {
    setEditOnOpen(!!opts.edit)
    setSelected(row)
  }

  // Dashboard drill-through: show the filtered list in a modal overlay.
  const openDrill = useCallback((filters = {}) => {
    setDrillFilters(filters || {})
  }, [])

  // Modal footer action: close the modal and land on the full Applications tab.
  const goToApplications = useCallback((filters = {}) => {
    setDrillFilters(null)
    // A drill-through already targets a slice, so open it in full instead of
    // letting the page's default Active membership filter hide part of it.
    setDrill((d) => ({ id: d.id + 1, filters: { ...filters, state: filters.state || 'all' } }))
    setTab('applications')
  }, [])

  // Clicking the Applications tab directly always starts from clean filters.
  const handleTab = (key) => {
    if (key === 'applications' && tab !== 'applications') {
      setDrill((d) => ({ id: d.id + 1, filters: {} }))
    }
    setTab(key)
  }

  const refresh = useCallback(async () => {
    setError('')
    try {
      const res = await listApplications({ limit: 200 })
      setRows(res.data || [])
      setSelected((current) => {
        if (!current) return current
        const found = (res.data || []).find((r) => r.id === current.id)
        return found || current
      })
    } catch (e) {
      setError(e.message)
    }
  }, [])

  return (
    <div className="panel-sevak">
      <div className="sevak-panel-head">
        <div className="sevak-panel-brand">
          <strong><BookOpen size={15} style={{ verticalAlign: '-2px' }} /> Sevak Library</strong>
          <small>Membership applications · Being Sevak Charitable Trust</small>
        </div>
        <div className="sevak-panel-tabs">
          {(canManageSettings ? [...TABS, SETTINGS_TAB] : TABS).map((t) => (
            <button key={t.key} className={`sevak-panel-tab ${tab === t.key ? 'active' : ''}`} onClick={() => handleTab(t.key)}>
              {t.icon} {t.label}
            </button>
          ))}
        </div>
      </div>

      <div className="sevak-panel-body">
        {error && tab !== 'pg' && (
          <div className="sevak-panel-err">
            <AlertTriangle size={16} />
            <span>Could not load Sevak Library data: {error}.</span>
            <button className="btn-act" onClick={load} style={{ marginLeft: 'auto' }}>
              <Loader2 size={13} /> Retry
            </button>
          </div>
        )}

        {!rows && !error && tab !== 'applications' && tab !== 'settings' && tab !== 'pg' && <div className="admin-loading"><Loader2 size={24} className="spin" /><p>Loading applications...</p></div>}

        {rows && tab === 'dashboard' && <Dashboard rows={rows} onOpen={openDetail} onDrill={openDrill} />}
        {tab === 'applications' && (
          <Applications
            key={drill.id}
            rows={rows || []}
            loading={!rows && !error}
            onOpen={openDetail}
            initialFilters={drill.filters}
            refresh={refresh}
          />
        )}
        {rows && tab === 'coupons' && <Coupons rows={rows} />}
        {tab === 'pg' && <PgRenters />}
        {tab === 'settings' && (
          <div className="sevak-settings">
            <div className="sevak-settings-tabs" role="tablist" aria-label="Settings sections">
              {SETTINGS_TABS.map((s) => (
                <button
                  key={s.key}
                  type="button"
                  role="tab"
                  aria-selected={settingsTab === s.key}
                  className={`sevak-settings-tab ${settingsTab === s.key ? 'active' : ''}`}
                  onClick={() => setSettingsTab(s.key)}
                >
                  {s.icon} {s.label}
                </button>
              ))}
            </div>
            {settingsTab === 'plans' && <Plans />}
            {settingsTab === 'whatsapp' && <WhatsAppAlerts />}
            {settingsTab === 'import' && <ImportMembers onImported={load} />}
          </div>
        )}
      </div>

      {rows && drillFilters && (
        <DrillListModal
          rows={rows}
          filters={drillFilters}
          onClose={() => setDrillFilters(null)}
          onOpen={openDetail}
          onOpenList={() => goToApplications(drillFilters)}
        />
      )}

      {selected && (
        <ApplicationDetail
          row={selected}
          startEditOnOpen={editOnOpen}
          onClose={() => {
            setEditOnOpen(false)
            setSelected(null)
          }}
          refresh={refresh}
        />
      )}
    </div>
  )
}

export default function SevakPanel({ canManageSettings = false }) {
  return (
    <ToastProvider>
      <SevakLibraryView canManageSettings={canManageSettings} />
    </ToastProvider>
  )
}