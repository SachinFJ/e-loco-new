import React, { useCallback, useEffect, useRef, useState } from 'react';
import { createRoot } from 'react-dom/client';
import {
  ArrowLeft,
  ArrowRight,
  BookCopy,
  BookOpen,
  Check,
  ChevronDown,
  ChevronLeft,
  ChevronRight,
  CircleCheck,
  Eye,
  EyeOff,
  FilePenLine,
  FileText,
  FolderOpen,
  GraduationCap,
  Languages,
  LibraryBig,
  LogOut,
  Search,
  TrainFront,
  X,
  Menu,
  RotateCcw,
  Zap,
  TramFront,
  TrafficCone,
} from 'lucide-react';
import locomotive from '../../mobile/assets/sunrise.png';
import mark from '../../mobile/assets/mark.png';
import { BookSlices } from './book-slices.jsx';
import './style.css';

const appName = 'Electric Loco TSD';
const families = {
  traffic: { label: ['Traffic', 'ट्रैफिक'], icon: TrafficCone },
  'three-phase': { label: ['Three Phase', 'तीन फेज़'], icon: Zap },
  conventional: { label: ['Conventional', 'कन्वेंशनल'], icon: TrainFront },
  'emu-memu': { label: ['EMU / MEMU', 'EMU / MEMU'], icon: TramFront },
};
const sections = {
  quick: ['Quick troubleshooting', 'शीघ्र दोष निवारण'],
  faults: ['Detailed troubleshooting', 'विस्तृत दोष निवारण'],
  equipment: ['Equipment locations', 'उपकरणों का स्थान'],
  circuits: ['Locomotive circuits', 'लोकोमोटिव सर्किट'],
  brakes: ['Brake systems', 'ब्रेक सिस्टम'],
  instructions: ['Instructions and procedures', 'निर्देश और प्रक्रियाएँ'],
  reference: ['Reference', 'संदर्भ'],
};
const emptyFilters = { q: '', family: '', locale: '', kind: 'topic', status: '' };

async function request(path, { signal, method = 'GET', body } = {}) {
  const response = await fetch('/api' + path, {
    method,
    signal,
    credentials: 'same-origin',
    headers: body ? { 'Content-Type': 'application/json' } : {},
    body: body ? JSON.stringify(body) : undefined,
  });
  if (response.status === 204) return null;
  const result = await response.json().catch(() => null);
  if (!response.ok || !result) {
    throw Object.assign(new Error(result?.error || 'request_failed'), { status: response.status });
  }
  return result;
}

function message(err, t) {
  switch (err.message) {
    case 'invalid_credentials':
      return t('Email or password is incorrect.', 'ईमेल या पासवर्ड गलत है।');
    case 'entry_changed':
      return t(
        'This entry changed. Reopen it to see the latest version.',
        'यह प्रविष्टि बदल गई है। नया संस्करण देखने के लिए इसे फिर खोलें।',
      );
    case 'entry_missing':
      return t('This topic could not be found.', 'यह विषय नहीं मिला।');
    case 'empty_entry':
      return t('Add article text or a diagram.', 'लेख का टेक्स्ट या आरेख जोड़ें।');
    case 'invalid_entry':
      return t('Check the title and content length.', 'शीर्षक और सामग्री की लंबाई जाँचें।');
    case 'too_many_requests':
      return t('Too many attempts. Try again later.', 'बहुत ज़्यादा प्रयास हुए। कुछ देर बाद फिर कोशिश करें।');
    default:
      return t('The request could not be completed. Try again.', 'अनुरोध पूरा नहीं हो सका। फिर कोशिश करें।');
  }
}

function Brand({ t }) {
  return (
    <div className="brand">
      <img src={mark} width="40" height="40" alt="" />
      <span>
        <strong>{appName}</strong>
        <small>{t('Admin console', 'एडमिन पैनल')}</small>
      </span>
    </div>
  );
}

function LanguageButton({ t, onClick }) {
  return (
    <button
      type="button"
      className="button secondary language-button"
      onClick={onClick}
      aria-label={t('Change language', 'भाषा बदलें')}
    >
      <Languages size={17} aria-hidden="true" />
      <span>{t('हिंदी', 'English')}</span>
    </button>
  );
}

function App() {
  const [locale, setLocale] = useState(localStorage.getItem('tsd.admin.locale') === 'hi' ? 'hi' : 'en');
  const [user, setUser] = useState(undefined);
  const [error, setError] = useState(null);
  const t = (en, hi) => (locale === 'hi' ? hi : en);

  const run = useCallback(async (path, options) => {
    try {
      return await request(path, options);
    } catch (err) {
      if (err.status === 401) setUser(null);
      throw err;
    }
  }, []);

  useEffect(() => {
    const abort = new AbortController();
    request('/auth/admin/me', { signal: abort.signal })
      .then(({ user }) => setUser(user))
      .catch((err) => {
        if (err.name === 'AbortError') return;
        setUser(null);
        if (err.status !== 401) setError(err);
      });
    return () => abort.abort();
  }, []);

  useEffect(() => {
    document.documentElement.lang = locale;
    localStorage.setItem('tsd.admin.locale', locale);
  }, [locale]);

  const changeLanguage = () => setLocale((current) => (current === 'en' ? 'hi' : 'en'));

  async function signOut() {
    try {
      await run('/auth/admin/logout', { method: 'POST' });
      setUser(null);
      setError(null);
    } catch (err) {
      if (err.status !== 401) setError(err);
    }
  }

  if (user)
    return (
      <Workspace t={t} run={run} user={user} error={error} changeLanguage={changeLanguage} signOut={signOut} />
    );

  return (
    <main className="auth-layout">
      <div className="auth-visual">
        <Brand t={t} />
        <div className="auth-title">{t('Locomotive reference library', 'लोकोमोटिव संदर्भ लाइब्रेरी')}</div>
        <img src={locomotive} alt="" fetchPriority="high" />
      </div>
      <div className="auth-side">
        <header className="auth-header">
          <Brand t={t} />
          <LanguageButton t={t} onClick={changeLanguage} />
        </header>
        {user === undefined ? (
          <div className="auth-body loading" role="status">
            {t('Checking your session…', 'आपका सेशन जाँचा जा रहा है…')}
          </div>
        ) : (
          <Login
            t={t}
            sessionError={error}
            onLogin={(value) => {
              setError(null);
              setUser(value);
            }}
          />
        )}
      </div>
    </main>
  );
}

function Login({ t, sessionError, onLogin }) {
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [visible, setVisible] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState(null);

  async function submit(event) {
    event.preventDefault();
    if (busy) return;
    setBusy(true);
    setError(null);
    try {
      const { user } = await request('/auth/login', {
        method: 'POST',
        body: { email, password, audience: 'admin' },
      });
      onLogin(user);
    } catch (err) {
      setError(err);
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="auth-body">
      <form className="login-card" onSubmit={submit}>
        <h1>{t('Admin sign-in', 'व्यवस्थापक लॉगिन')}</h1>
        <p>
          {t(
            'Sign in to manage the library and quiz bank.',
            'लाइब्रेरी और क्विज़ संग्रह सँभालने के लिए लॉगिन करें।',
          )}
        </p>
        <div className="login-fields">
          <label className="field">
            {t('Email address', 'ईमेल पता')}
            <input
              autoFocus
              required
              placeholder="name@example.com"
              type="email"
              autoComplete="username"
              value={email}
              maxLength={254}
              disabled={busy}
              onChange={(event) => setEmail(event.target.value)}
            />
          </label>
          <div className="field">
            <label htmlFor="login-password">{t('Password', 'पासवर्ड')}</label>
            <div className="password-field">
              <input
                id="login-password"
                placeholder="••••••••"
                required
                type={visible ? 'text' : 'password'}
                autoComplete="current-password"
                value={password}
                maxLength={256}
                disabled={busy}
                onChange={(event) => setPassword(event.target.value)}
              />
              <button
                type="button"
                className="icon-button"
                aria-label={visible ? t('Hide password', 'पासवर्ड छिपाएँ') : t('Show password', 'पासवर्ड दिखाएँ')}
                onClick={() => setVisible(!visible)}
              >
                {visible ? <EyeOff size={18} /> : <Eye size={18} />}
              </button>
            </div>
          </div>
        </div>
        {(error || sessionError) && (
          <p className="notice error" role="alert">
            {message(error || sessionError, t)}
          </p>
        )}
        <button className="button primary sign-in" aria-busy={busy} disabled={busy}>
          {busy ? t('Signing in…', 'लॉगिन हो रहा है…') : t('Sign in', 'लॉगिन करें')}
          <ArrowRight size={17} />
        </button>
      </form>
    </div>
  );
}

function StatePill({ published, t }) {
  return (
    <span className={published ? 'state-pill published' : 'state-pill draft'}>
      <span aria-hidden="true" />
      {published ? t('Published', 'प्रकाशित') : t('Draft', 'ड्राफ़्ट')}
    </span>
  );
}

function Workspace({ t, run, user, error: sessionError, changeLanguage, signOut }) {
  const drawer = useRef(null);
  const discard = useRef(null);
  const pending = useRef(null);
  const [filters, setFilters] = useState(emptyFilters);
  const [page, setPage] = useState(1);
  const [result, setResult] = useState(null);
  const [selected, setSelected] = useState(null);
  const [showBooks, setShowBooks] = useState(false);
  const [dirty, setDirty] = useState(false);
  const [revision, setRevision] = useState(0);
  const [error, setError] = useState(null);
  const [busy, setBusy] = useState(true);

  useEffect(() => {
    if (showBooks) return;
    const abort = new AbortController();
    setBusy(true);
    setError(null);
    const timeout = setTimeout(
      () => {
        const params = new URLSearchParams({ page: String(page) });
        Object.entries(filters)
          .filter(([, value]) => value)
          .forEach(([key, value]) => params.set(key, value));
        run('/admin/entries?' + params, { signal: abort.signal })
          .then((next) => {
            if (abort.signal.aborted) return;
            const last = Math.max(1, Math.ceil(next.total / next.pageSize));
            if (page > last) setPage(last);
            else setResult(next);
          })
          .catch((err) => {
            if (!abort.signal.aborted) setError(err);
          })
          .finally(() => {
            if (!abort.signal.aborted) setBusy(false);
          });
      },
      filters.q ? 180 : 0,
    );
    return () => {
      clearTimeout(timeout);
      abort.abort();
    };
  }, [filters, page, revision, run, showBooks]);

  useEffect(() => {
    if (!dirty) return;
    const warn = (event) => {
      event.preventDefault();
      event.returnValue = '';
    };
    window.addEventListener('beforeunload', warn);
    return () => window.removeEventListener('beforeunload', warn);
  }, [dirty]);

  function leave(action) {
    if (dirty) {
      pending.current = action;
      discard.current.showModal();
      return;
    }
    drawer.current?.close();
    action();
  }

  function filter(key, value) {
    setPage(1);
    setFilters((current) => ({ ...current, [key]: value }));
  }

  function browse(family, kind = 'topic') {
    leave(() => {
      setShowBooks(false);
      setDirty(false);
      setSelected(null);
      setPage(1);
      setFilters({ ...emptyFilters, family, kind });
      window.scrollTo({ top: 0 });
    });
  }

  function openBooks(target = true) {
    leave(() => {
      setDirty(false);
      setSelected(null);
      setShowBooks(target);
      window.scrollTo({ top: 0 });
    });
  }

  function openTopic(id) {
    if (id === selected) return;
    leave(() => {
      setDirty(false);
      setSelected(id);
      window.scrollTo({ top: 0 });
    });
  }

  const location = showBooks
    ? showBooks === 'traffic' ? t('Traffic', 'ट्रैफिक') : t('Book Slice', 'पुस्तक संग्रह')
    : selected
      ? t('Edit topic', 'विषय संपादित करें')
      : filters.kind === 'quiz'
        ? t('Quiz bank', 'क्विज़ संग्रह')
        : t('Library', 'लाइब्रेरी');

  const navigation = (
    <>
      <div className="rail-head">
        <Brand t={t} />
        <button
          type="button"
          className="icon-button mobile-only"
          aria-label={t('Close menu', 'मेनू बंद करें')}
          onClick={() => drawer.current.close()}
        >
          <X size={19} />
        </button>
      </div>
      <nav className="rail-nav" aria-label={t('Catalog navigation', 'कैटलॉग नेविगेशन')}>
        <span className="nav-label">{t('Workspace', 'कार्यस्थान')}</span>
        <NavButton
          active={!showBooks && filters.kind === 'topic' && !filters.family}
          icon={LibraryBig}
          onClick={() => browse('')}
        >
          {t('Content library', 'सामग्री लाइब्रेरी')}
        </NavButton>
        <NavButton
          active={!showBooks && filters.kind === 'quiz'}
          icon={GraduationCap}
          onClick={() => browse('', 'quiz')}
        >
          {t('Quiz bank', 'क्विज़ संग्रह')}
        </NavButton>
        <NavButton active={showBooks === true} icon={BookCopy} onClick={() => openBooks()}>
          {t('Book Slice', 'पुस्तक संग्रह')}
        </NavButton>
        <NavButton active={showBooks === 'traffic'} icon={TrafficCone} onClick={() => openBooks('traffic')}>
          {t('Traffic', 'ट्रैफिक')}
        </NavButton>
        <span className="nav-label">{t('Locomotive types', 'लोको के प्रकार')}</span>
        {Object.entries(families).filter(([key]) => key !== 'traffic').map(([key, family]) => (
          <NavButton
            key={key}
            active={!showBooks && filters.kind === 'topic' && filters.family === key}
            icon={family.icon}
            onClick={() => browse(key)}
          >
            {t(...family.label)}
          </NavButton>
        ))}
      </nav>
      <img className="rail-art" src={locomotive} alt="" />
    </>
  );
  return (
    <div className="workspace">
      <dialog
        ref={discard}
        className="discard"
        aria-labelledby="discard-title"
        onClose={() => {
          if (discard.current.returnValue === 'discard') {
            drawer.current?.close();
            pending.current?.();
          }
          pending.current = null;
          discard.current.returnValue = '';
        }}
      >
        <h2 id="discard-title">{t('Discard unsaved changes?', 'बिना सेव किए बदलाव हटाएँ?')}</h2>
        <form method="dialog" className="actions">
          <button className="button secondary" value="stay">
            {t('Keep editing', 'संपादन जारी रखें')}
          </button>
          <button className="button discard-button" value="discard">
            {t('Discard', 'हटाएँ')}
          </button>
        </form>
      </dialog>
      <aside className="rail desktop-rail">{navigation}</aside>
      <dialog
        ref={drawer}
        className="drawer"
        onClick={(event) => {
          if (event.target === drawer.current) drawer.current.close();
        }}
      >
        <div className="rail">{navigation}</div>
      </dialog>
      <div className="workspace-body">
        <header className="topbar">
          <button
            className="icon-button mobile-only"
            type="button"
            aria-label={t('Open menu', 'मेनू खोलें')}
            onClick={() => drawer.current.showModal()}
          >
            <Menu size={22} />
          </button>
          <span className="mobile-brand">{appName}</span>
          <div className="topbar-path">
            <span>{t('Catalog', 'कैटलॉग')}</span>
            <ChevronRight size={15} />
            <strong>{location}</strong>
          </div>
          <div className="topbar-actions">
            <LanguageButton t={t} onClick={changeLanguage} />
            <div className="account">
              <span className="avatar" aria-hidden="true">
                {user.email.slice(0, 2).toUpperCase()}
              </span>
              <span className="account-email" title={user.email}>
                {user.email}
              </span>
            </div>
            <button
              type="button"
              className="icon-button sign-out"
              aria-label={t('Sign out', 'लॉग आउट')}
              title={t('Sign out', 'लॉग आउट')}
              onClick={() => leave(signOut)}
            >
              <LogOut size={19} />
            </button>
          </div>
        </header>
        <main key={showBooks ? 'books' : (selected ?? filters.kind)} className="content">
          {sessionError && (
            <p className="notice error" role="alert">
              {message(sessionError, t)}
            </p>
          )}
          {showBooks ? (
            <BookSlices key={String(showBooks)} t={t} run={run} traffic={showBooks === 'traffic'} />
          ) : selected ? (
            <Editor
              key={selected}
              id={selected}
              t={t}
              run={run}
              onClose={() => openTopic(null)}
              quiz={filters.kind === 'quiz'}
              onNavigate={openTopic}
              dirty={dirty}
              onDirty={setDirty}
              onSaved={() => setRevision((value) => value + 1)}
            />
          ) : (
            <Library
              t={t}
              filters={filters}
              filter={filter}
              page={page}
              setPage={setPage}
              result={result}
              busy={busy}
              error={error}
              onOpen={openTopic}
              reset={() => browse('', filters.kind)}
              retry={() => setRevision((value) => value + 1)}
            />
          )}
        </main>
      </div>
    </div>
  );
}

function NavButton({ active, icon: Icon, onClick, children }) {
  return (
    <button
      type="button"
      className={'nav-link' + (active ? ' active' : '')}
      aria-current={active ? 'page' : undefined}
      onClick={onClick}
    >
      <Icon size={18} aria-hidden="true" />
      <span>{children}</span>
    </button>
  );
}

function Library({ t, filters, filter, page, setPage, result, busy, error, onOpen, reset, retry }) {
  const search = useRef(null);
  useEffect(() => {
    function shortcut(event) {
      if ((event.ctrlKey || event.metaKey) && event.key.toLowerCase() === 'k') {
        event.preventDefault();
        search.current?.focus();
      }
    }
    document.addEventListener('keydown', shortcut);
    return () => document.removeEventListener('keydown', shortcut);
  }, []);
  const filtered = Boolean(filters.q || filters.locale || filters.status || filters.family);
  const quiz = filters.kind === 'quiz';
  const scope = quiz
    ? t('Quiz bank', 'क्विज़ संग्रह')
    : filters.family
      ? t(...families[filters.family].label)
      : t('Content library', 'सामग्री लाइब्रेरी');
  const number = new Intl.NumberFormat(t('en-IN', 'hi-IN'));
  const stats = [
    [
      '',
      quiz ? t('All questions', 'सभी सवाल') : t('All topics', 'सभी विषय'),
      result?.summary?.total,
      quiz ? GraduationCap : LibraryBig,
    ],
    ['published', t('Published', 'प्रकाशित'), result?.summary?.published, CircleCheck],
    ['draft', t('Drafts', 'ड्राफ़्ट'), result?.summary?.draft, FilePenLine],
  ];

  return (
    <>
      <header className="page-title">
        <div>
          <h1>{scope}</h1>
          <p>
            {quiz
              ? t('Review questions and manage publication.', 'सवालों की समीक्षा और प्रकाशन करें।')
              : t(
                  'Find, edit and publish troubleshooting topics.',
                  'दोष निवारण के विषय खोजें, संपादित करें और प्रकाशित करें।',
                )}
          </p>
        </div>
        {filtered && (
          <button type="button" className="button secondary" onClick={reset}>
            <RotateCcw size={15} />
            {t('Reset filters', 'फ़िल्टर हटाएँ')}
          </button>
        )}
      </header>
      <div className="stat-grid">
        {stats.map(([status, label, count, Icon]) => (
          <button
            key={status}
            type="button"
            className="stat-card"
            aria-pressed={filters.status === status}
            onClick={() => filter('status', status)}
          >
            <span className={'stat-icon ' + (status || 'total')}>
              <Icon size={20} aria-hidden="true" />
            </span>
            <span className="stat-copy">
              <small>{label}</small>
              <strong>{count == null ? '—' : number.format(count)}</strong>
            </span>
            {filters.status === status && <Check size={16} className="stat-check" aria-hidden="true" />}
          </button>
        ))}
      </div>
      <section className="surface listing" aria-labelledby="topics-heading">
        <div className="listing-head">
          <h2 id="topics-heading">{quiz ? t('Questions', 'सवाल') : t('Topics', 'विषय')}</h2>
          {result && !error && (
            <span className="result-count">
              {number.format(result.total)} {t('results', 'नतीजे')}
            </span>
          )}
        </div>
        <div className="filters">
          <div className="search-field">
            <Search size={19} aria-hidden="true" />
            <input
              ref={search}
              maxLength={100}
              type="search"
              aria-label={t('Search topics', 'विषय खोजें')}
              placeholder={t('Search by fault code or title', 'फ़ॉल्ट कोड या शीर्षक खोजें')}
              value={filters.q}
              onChange={(event) => filter('q', event.target.value)}
            />
            {!filters.q && <kbd>Ctrl K</kbd>}
            {filters.q && (
              <button
                type="button"
                className="icon-button"
                aria-label={t('Clear search', 'खोज साफ़ करें')}
                onClick={() => filter('q', '')}
              >
                <X size={16} />
              </button>
            )}
          </div>
          <Select
            label={t('Locomotive type', 'लोको का प्रकार')}
            value={filters.family}
            onChange={(value) => filter('family', value)}
          >
            <option value="">{t('All types', 'सभी प्रकार')}</option>
            {Object.entries(families).map(([key, family]) => (
              <option key={key} value={key}>
                {t(...family.label)}
              </option>
            ))}
          </Select>
          <Select
            label={t('Language', 'भाषा')}
            value={filters.locale}
            onChange={(value) => filter('locale', value)}
          >
            <option value="">{t('All languages', 'सभी भाषाएँ')}</option>
            <option value="en">English</option>
            <option value="hi">हिंदी</option>
          </Select>
        </div>
        {error && (
          <p className="notice error listing-error" role="alert">
            {message(error, t)}{' '}
            <button type="button" className="button secondary" onClick={retry}>
              {t('Retry', 'फिर कोशिश करें')}
            </button>
          </p>
        )}
        <div className="results" inert={busy} aria-busy={busy}>
          {busy && !result ? (
            <p className="empty-state loading" role="status">
              {t('Loading topics…', 'विषय लोड हो रहे हैं…')}
            </p>
          ) : result?.rows.length && !error ? (
            <TopicTable t={t} rows={result.rows} onOpen={onOpen} />
          ) : (
            !error && (
              <div className="empty-state">
                <FolderOpen size={28} aria-hidden="true" />
                <strong>{t('No matching topics', 'कोई मिलता-जुलता विषय नहीं मिला')}</strong>
              </div>
            )
          )}
        </div>
        {result && !error && (
          <div className="pagination">
            <span>
              {result.total
                ? number.format((result.page - 1) * result.pageSize + 1) +
                  '–' +
                  number.format(Math.min(result.page * result.pageSize, result.total)) +
                  t(' of ', ' / ') +
                  number.format(result.total)
                : t('0 topics', '0 विषय')}
            </span>
            <div className="actions">
              <button
                type="button"
                className="button secondary"
                disabled={busy || page === 1}
                onClick={() => {
                  setPage(page - 1);
                  window.scrollTo({ top: 0 });
                }}
              >
                <ChevronLeft size={17} />
                {t('Previous', 'पिछला')}
              </button>
              <button
                type="button"
                className="button secondary"
                disabled={busy || page * result.pageSize >= result.total}
                onClick={() => {
                  setPage(page + 1);
                  window.scrollTo({ top: 0 });
                }}
              >
                {t('Next', 'अगला')}
                <ChevronRight size={17} />
              </button>
            </div>
          </div>
        )}
      </section>
    </>
  );
}

function Select({ label, value, onChange, children }) {
  return (
    <div className="select-field">
      <select aria-label={label} value={value} onChange={(event) => onChange(event.target.value)}>
        {children}
      </select>
      <ChevronDown size={15} aria-hidden="true" />
    </div>
  );
}

function TopicTable({ t, rows, onOpen }) {
  return (
    <table className="topic-table">
      <thead>
        <tr>
          <th scope="col">{t('Topic', 'विषय')}</th>
          <th scope="col" className="family-column">
            {t('Locomotive', 'लोको')}
          </th>
          <th scope="col" className="language-column">
            {t('Language', 'भाषा')}
          </th>
          <th scope="col">{t('Status', 'स्थिति')}</th>
        </tr>
      </thead>
      <tbody>
        {rows.map((entry) => (
          <tr key={entry.id}>
            <td>
              <button type="button" lang={entry.locale} className="entry-link" onClick={() => onOpen(entry.id)}>
                <span className="file-icon">
                  <FileText size={17} aria-hidden="true" />
                </span>
                <span className="entry-title">
                  {entry.title}
                  {entry.code && <span className="fault-code">{entry.code}</span>}
                </span>
                <ChevronRight size={17} className="entry-arrow" aria-hidden="true" />
              </button>
              <small className="mobile-meta">
                {t(...families[entry.family].label)} · {entry.locale === 'hi' ? 'हिंदी' : 'English'}
              </small>
            </td>
            <td className="family-column">
              {t(...families[entry.family].label)}
              <small className="subline">{t(...sections[entry.section])}</small>
            </td>
            <td className="language-column">
              <span className="locale-chip">{entry.locale === 'hi' ? 'हिंदी' : 'English'}</span>
            </td>
            <td>
              <StatePill t={t} published={entry.published} />
            </td>
          </tr>
        ))}
      </tbody>
    </table>
  );
}

function Editor({ id, t, run, quiz, onClose, onNavigate, dirty, onDirty, onSaved }) {
  const [entry, setEntry] = useState(null);
  const [saved, setSaved] = useState(null);
  const [translations, setTranslations] = useState([]);
  const [error, setError] = useState(null);
  const [status, setStatus] = useState(false);
  const [busy, setBusy] = useState(false);
  const [view, setView] = useState('edit');
  const heading = useRef(null);
  const active = useRef(false);
  const resource = '/admin/entries/' + encodeURIComponent(id);

  useEffect(() => {
    const abort = new AbortController();
    active.current = true;
    heading.current?.focus();
    run(resource, { signal: abort.signal })
      .then((result) => {
        if (abort.signal.aborted) return;
        setEntry(result.entry);
        setSaved(result.entry);
        setTranslations(result.translations);
      })
      .catch((err) => {
        if (!abort.signal.aborted) setError(err);
      });
    return () => {
      active.current = false;
      abort.abort();
    };
  }, [resource, run]);

  function change(key, value) {
    setEntry((current) => ({ ...current, [key]: value }));
    onDirty(true);
    setStatus(false);
  }

  async function save(event) {
    event.preventDefault();
    if (busy || !dirty) return;
    setBusy(true);
    setError(null);
    setStatus(false);
    try {
      const { title, code, family, section, html, published, editedAt } = entry;
      const result = await run(resource, {
        method: 'PATCH',
        body: { title, code, family, section, html, published, editedAt },
      });
      if (active.current) {
        setEntry(result.entry);
        setSaved(result.entry);
        onDirty(false);
        setStatus(true);
      }
      onSaved();
    } catch (err) {
      setError(err);
    } finally {
      setBusy(false);
    }
  }

  return (
    <>
      <button type="button" className="button back-button" disabled={busy} onClick={onClose}>
        <ArrowLeft size={18} />
        {quiz ? t('Quiz bank', 'क्विज़ संग्रह') : t('Content library', 'सामग्री लाइब्रेरी')}
      </button>
      <div className="editor-heading">
        <h1 ref={heading} tabIndex={-1}>
          {t('Edit topic', 'विषय संपादित करें')}
        </h1>
        {entry && <StatePill t={t} published={saved.published} />}
      </div>
      {error && (
        <p className="notice error" role="alert">
          {message(error, t)}
        </p>
      )}
      {entry ? (
        <>
          <div className="editor-switch" aria-label={t('Editor view', 'एडिटर दृश्य')}>
            <button
              type="button"
              className="button secondary"
              aria-pressed={view === 'edit'}
              onClick={() => setView('edit')}
            >
              <FilePenLine size={16} />
              {t('Edit', 'संपादित करें')}
            </button>
            <button
              type="button"
              className="button secondary"
              aria-pressed={view === 'preview'}
              onClick={() => setView('preview')}
            >
              <Eye size={16} />
              {t('Saved preview', 'सेव किया गया प्रीव्यू')}
            </button>
          </div>
          <div className={'editor-grid view-' + view}>
            <form className="surface edit-form" onSubmit={save}>
              <header className="editor-card-head">
                <h2>{t('Topic details', 'विषय का विवरण')}</h2>
                <span className="locale-chip">{entry.locale === 'hi' ? 'हिंदी' : 'English'}</span>
              </header>
              <fieldset disabled={busy}>
                <label className="field">
                  {t('Title', 'शीर्षक')}
                  <textarea
                    rows={2}
                    className="topic-title-input"
                    required
                    maxLength={350}
                    value={entry.title}
                    onChange={(event) => change('title', event.target.value)}
                  />
                </label>
                <label className="field">
                  {t('Fault code', 'फ़ॉल्ट कोड')}
                  <input
                    maxLength={40}
                    value={entry.code}
                    onChange={(event) => change('code', event.target.value)}
                  />
                </label>
                <div className="editor-fields">
                  <div className="field">
                    {t('Locomotive type', 'लोको का प्रकार')}
                    <Select
                      label={t('Locomotive type', 'लोको का प्रकार')}
                      value={entry.family}
                      onChange={(value) => change('family', value)}
                    >
                      {Object.entries(families).map(([key, family]) => (
                        <option key={key} value={key}>
                          {t(...family.label)}
                        </option>
                      ))}
                    </Select>
                  </div>
                  <div className="field">
                    {t('Section', 'सेक्शन')}
                    <Select
                      label={t('Section', 'सेक्शन')}
                      value={entry.section}
                      onChange={(value) => change('section', value)}
                    >
                      {Object.entries(sections).map(([key, labels]) => (
                        <option key={key} value={key}>
                          {t(...labels)}
                        </option>
                      ))}
                    </Select>
                  </div>
                </div>
                <label className="field">
                  {t('Article content (HTML)', 'लेख की सामग्री (HTML)')}
                  <textarea
                    required
                    maxLength={170000}
                    rows={13}
                    value={entry.html}
                    onChange={(event) => change('html', event.target.value)}
                  />
                </label>
                <label className="publish-control">
                  <input
                    type="checkbox"
                    checked={entry.published}
                    onChange={(event) => change('published', event.target.checked)}
                  />
                  {t('Published in the app', 'ऐप में प्रकाशित')}
                </label>
              </fieldset>
              <div className="editor-footer">
                <span role="status">
                  {status ? (
                    <>
                      <Check size={17} />
                      {t('Changes saved.', 'बदलाव सेव हो गए।')}
                    </>
                  ) : dirty ? (
                    t('Unsaved changes', 'बदलाव अभी सेव नहीं हुए')
                  ) : null}
                </span>
                <button type="submit" className="button primary" aria-busy={busy} disabled={busy || !dirty}>
                  {busy ? t('Saving…', 'सेव हो रहा है…') : t('Save changes', 'बदलाव सेव करें')}
                </button>
              </div>
            </form>
            <aside className="surface preview">
              <header className="editor-card-head">
                <h2>
                  <Eye size={19} />
                  {t('Saved preview', 'सेव किया गया प्रीव्यू')}
                </h2>
              </header>
              {translations.length > 0 && (
                <div className="translations">
                  {translations.map((translation) => (
                    <button
                      key={translation.id}
                      type="button"
                      className="button secondary"
                      disabled={busy}
                      onClick={() => onNavigate(translation.id)}
                    >
                      {t('Open', 'खोलें')} {translation.locale === 'hi' ? 'हिंदी' : 'English'}
                      <ChevronRight size={16} />
                    </button>
                  ))}
                </div>
              )}
              <div className="preview-body" lang={saved.locale}>
                {saved.code && <span className="fault-code">{saved.code}</span>}
                <h3>{saved.title}</h3>
                <div
                  className="article"
                  onClick={(event) => {
                    const href = event.target.closest('a')?.getAttribute('href');
                    if (!href?.startsWith('article/')) return;
                    event.preventDefault();
                    if (busy) return;
                    try {
                      onNavigate(decodeURIComponent(href.slice(8)));
                    } catch (err) {
                      if (!(err instanceof URIError)) throw err;
                    }
                  }}
                  dangerouslySetInnerHTML={{
                    __html: saved.html.replace(/(["'])media\/([0-9a-f]{64})\1/g, '$1/api/admin/media/$2$1'),
                  }}
                />
                <div className="article-source">
                  <BookOpen size={16} />
                  <span>
                    {saved.source}
                    <small>{saved.sourceFile}</small>
                  </span>
                </div>
              </div>
            </aside>
          </div>
        </>
      ) : (
        !error && (
          <p className="loading" role="status">
            {t('Loading topic…', 'विषय लोड हो रहा है…')}
          </p>
        )
      )}
    </>
  );
}

createRoot(document.getElementById('root')).render(<App />);
