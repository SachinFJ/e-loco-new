import React, { useEffect, useState } from 'react';
import { createRoot } from 'react-dom/client';
import { ArrowLeft, ArrowRight, BookOpen, ChevronRight, Languages, LogOut, Search, TrainFront } from 'lucide-react';
import './style.css';

const families = {
  'three-phase': ['Three Phase', 'तीन फेज़'],
  conventional: ['Conventional', 'कन्वेंशनल'],
  'emu-memu': ['EMU / MEMU', 'EMU / MEMU'],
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

async function request(path, { signal, method = 'GET', body } = {}) {
  const response = await fetch('/api' + path, {
    method, signal, credentials: 'same-origin',
    headers: body ? { 'Content-Type': 'application/json' } : {},
    body: body ? JSON.stringify(body) : undefined,
  });
  if (response.status === 204) return null;
  const result = await response.json();
  if (!response.ok) {
    throw Object.assign(new Error(result.error || 'request_failed'), { status: response.status });
  }
  return result;
}

function message(err, t) {
  switch (err.message) {
    case 'invalid_credentials': return t('Email or password is incorrect.', 'ईमेल या पासवर्ड गलत है।');
    case 'entry_changed': return t('This entry changed. Reopen it to see the latest version.', 'यह प्रविष्टि बदल गई है। नया संस्करण देखने के लिए इसे फिर खोलें।');
    case 'empty_entry': return t('Add article text or a diagram.', 'लेख का टेक्स्ट या आरेख जोड़ें।');
    case 'invalid_entry': return t('Check the title and content length.', 'शीर्षक और सामग्री की लंबाई जाँचें।');
    case 'too_many_requests': return t('Too many attempts. Try again later.', 'बहुत ज़्यादा प्रयास हुए। कुछ देर बाद फिर कोशिश करें।');
    default: return t('The request could not be completed. Try again.', 'अनुरोध पूरा नहीं हो सका। फिर कोशिश करें।');
  }
}

function App() {
  const [locale, setLocale] = useState(localStorage.getItem('tsd.admin.locale') === 'hi' ? 'hi' : 'en');
  const [user, setUser] = useState(undefined);
  const [error, setError] = useState(null);
  const t = (en, hi) => (locale === 'hi' ? hi : en);
  const run = async (path, options) => {
    try {
      return await request(path, options);
    } catch (err) {
      if (err.status === 401) setUser(null);
      throw err;
    }
  };

  useEffect(() => {
    const abort = new AbortController();
    request('/auth/admin/me', { signal: abort.signal })
      .then(({ user }) => setUser(user))
      .catch((err) => {
        if (err.name !== 'AbortError') {
          setUser(null);
          if (err.status !== 401) setError(err);
        }
      });
    return () => abort.abort();
  }, []);

  function changeLanguage() {
    const language = locale === 'en' ? 'hi' : 'en';
    document.documentElement.lang = language;
    localStorage.setItem('tsd.admin.locale', language);
    setLocale(language);
  }

  useEffect(() => { document.documentElement.lang = locale; }, [locale]);

  async function signOut() {
    try {
      await run('/auth/admin/logout', { method: 'POST' });
      setUser(null);
    } catch (err) {
      setError(err);
    }
  }

  return <>
    <header className="masthead">
      <div className="masthead-inner">
        <div className="brand"><span className="brand-icon"><TrainFront size={21} /></span>Lectric Loco THT</div>
        <div className="masthead-actions">
          <button type="button" className="plain" onClick={changeLanguage}
            aria-label={t('Change language', 'भाषा बदलें')}><Languages size={18} />{t('हिंदी', 'English')}</button>
          {user && <button type="button" className="plain" onClick={signOut}><LogOut size={17} />{t('Sign out', 'लॉग आउट')}</button>}
        </div>
      </div>
    </header>
    {error && <div className="global-error" role="alert">{message(error, t)}</div>}
    {user === undefined ? <main className="shell"><p role="status">{t('Loading…', 'लोड हो रहा है…')}</p></main>
      : user ? <Workspace t={t} run={run} user={user} />
      : <Login t={t} onLogin={(value) => { setError(null); setUser(value); }} />}
  </>;
}

function Login({ t, onLogin }) {
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState(null);

  async function submit(event) {
    event.preventDefault();
    if (busy) return;
    setBusy(true);
    setError(null);
    try {
      const { user } = await request('/auth/login', {
        method: 'POST', body: { email, password, audience: 'admin' },
      });
      onLogin(user);
    } catch (err) {
      setError(err);
    } finally {
      setBusy(false);
    }
  }

  return <main className="login">
    <form className="panel login-card" onSubmit={submit}>
      <span className="login-symbol"><BookOpen size={24} /></span>
      <h1>{t('THT admin sign-in', 'THT व्यवस्थापक लॉगिन')}</h1>
      <label>{t('Email address', 'ईमेल पता')}
        <input required type="email" autoComplete="username" value={email} maxLength={254}
          disabled={busy} onChange={(event) => setEmail(event.target.value)} />
      </label>
      <label>{t('Password', 'पासवर्ड')}
        <input required type="password" autoComplete="current-password" value={password} maxLength={256}
          disabled={busy} onChange={(event) => setPassword(event.target.value)} />
      </label>
      {error && <p className="error" role="alert">{message(error, t)}</p>}
      <button className="primary" disabled={busy}>{busy ? t('Please wait…', 'कृपया रुकें…')
        : t('Sign in', 'लॉगिन करें')}</button>
    </form>
  </main>;
}

function Workspace({ t, run, user }) {
  const [filters, setFilters] = useState({ q: '', family: '', locale: '', status: '' });
  const [page, setPage] = useState(1);
  const [result, setResult] = useState(null);
  const [selected, setSelected] = useState(null);
  const [revision, setRevision] = useState(0);
  const [error, setError] = useState(null);
  const [busy, setBusy] = useState(true);

  useEffect(() => {
    const abort = new AbortController();
    const timeout = setTimeout(() => {
      const params = new URLSearchParams({ page: String(page) });
      Object.entries(filters).filter(([, value]) => value).forEach(([key, value]) => params.set(key, value));
      setBusy(true);
      run('/admin/entries?' + params, { signal: abort.signal })
        .then((next) => { setResult(next); setError(null); })
        .catch((err) => { if (err.name !== 'AbortError') setError(err); })
        .finally(() => { if (!abort.signal.aborted) setBusy(false); });
    }, 180);
    return () => { clearTimeout(timeout); abort.abort(); };
  }, [filters, page, revision]); // run only changes identity when the parent renders.

  function filter(key, value) {
    setPage(1);
    setFilters((current) => ({ ...current, [key]: value }));
  }

  if (selected) return <Editor key={selected} id={selected} t={t} run={run}
    onClose={() => setSelected(null)} onNavigate={setSelected}
    onSaved={() => setRevision((value) => value + 1)} />;

  return <main className="shell">
    <div className="page-heading">
      <div><h1>{t('TSD library', 'TSD निर्देशिका')}</h1>
        <p>{t('Review and publish locomotive troubleshooting content.', 'लोकोमोटिव दोष निवारण सामग्री की समीक्षा करें और प्रकाशित करें।')}</p></div>
      <span className="account">{user.email}</span>
    </div>
    <section className="panel">
      <div className="filters">
        <label className="search-field"><Search size={18} /><input maxLength={100} type="search"
          aria-label={t('Search topics', 'विषय खोजें')} placeholder={t('Search by fault code or title', 'फ़ॉल्ट कोड या शीर्षक खोजें')}
          value={filters.q} onChange={(event) => filter('q', event.target.value)} /></label>
        <select aria-label={t('Locomotive type', 'लोको का प्रकार')} value={filters.family} onChange={(event) => filter('family', event.target.value)}>
          <option value="">{t('All locomotive types', 'सभी लोको प्रकार')}</option>
          {Object.entries(families).map(([key, labels]) => <option key={key} value={key}>{t(...labels)}</option>)}
        </select>
        <select aria-label={t('Language', 'भाषा')} value={filters.locale} onChange={(event) => filter('locale', event.target.value)}>
          <option value="">{t('All languages', 'सभी भाषाएँ')}</option><option value="en">English</option><option value="hi">हिंदी</option>
        </select>
        <select aria-label={t('Status', 'स्थिति')} value={filters.status} onChange={(event) => filter('status', event.target.value)}>
          <option value="">{t('All statuses', 'सभी स्थितियाँ')}</option>
          <option value="published">{t('Published', 'प्रकाशित')}</option><option value="draft">{t('Draft', 'ड्राफ़्ट')}</option>
        </select>
      </div>
      {error && <p className="error inset" role="alert">{message(error, t)}</p>}
      {busy && !result ? <p className="inset" role="status">{t('Loading topics…', 'विषय लोड हो रहे हैं…')}</p>
        : result?.rows.length ? <div className="table-wrap">
          <table>
            <thead><tr><th>{t('Topic', 'विषय')}</th><th>{t('Locomotive type', 'लोको का प्रकार')}</th>
              <th>{t('Language', 'भाषा')}</th><th>{t('Status', 'स्थिति')}</th></tr></thead>
            <tbody>{result.rows.map((entry) => <tr key={entry.id}>
              <td><button type="button" className="entry-link" onClick={() => setSelected(entry.id)}>
                {entry.title}<ChevronRight size={16} /></button>
                {entry.code && <span className="fault-code">{entry.code}</span>}</td>
              <td>{t(...families[entry.family])}<span className="subline">{t(...sections[entry.section])}</span></td>
              <td>{entry.locale === 'hi' ? 'हिंदी' : 'English'}</td>
              <td><span className={entry.published ? 'state published' : 'state'}>
                {entry.published ? t('Published', 'प्रकाशित') : t('Draft', 'ड्राफ़्ट')}</span></td>
            </tr>)}</tbody>
          </table>
        </div> : !error && <p className="inset">{t('No matching topics.', 'कोई मिलता-जुलता विषय नहीं मिला।')}</p>}
      {result && <footer className="pagination">
        <span>{t(`${result.total} entries`, `${result.total} प्रविष्टियाँ`)}</span>
        <div className="inline-actions">
          <button type="button" className="secondary" disabled={busy || page === 1}
            onClick={() => setPage(page - 1)}><ArrowLeft size={16} />{t('Previous', 'पिछला')}</button>
          <button type="button" className="secondary" disabled={busy || page * result.pageSize >= result.total}
            onClick={() => setPage(page + 1)}>{t('Next', 'अगला')}<ArrowRight size={16} /></button>
        </div>
      </footer>}
    </section>
  </main>;
}

function Editor({ id, t, run, onClose, onNavigate, onSaved }) {
  const [entry, setEntry] = useState(null);
  const [saved, setSaved] = useState(null);
  const [translations, setTranslations] = useState([]);
  const [error, setError] = useState(null);
  const [status, setStatus] = useState(false);
  const [busy, setBusy] = useState(false);
  const resource = '/admin/entries/' + encodeURIComponent(id);
  useEffect(() => {
    const abort = new AbortController();
    run(resource, { signal: abort.signal })
      .then((result) => { setEntry(result.entry); setSaved(result.entry); setTranslations(result.translations); })
      .catch((err) => { if (err.name !== 'AbortError') setError(err); });
    return () => abort.abort();
  }, [resource]);

  const change = (key, value) => {
    setEntry((current) => ({ ...current, [key]: value }));
    setStatus(false);
  };
  const changed = entry !== saved;
  const leave = (action) => {
    if (!changed || window.confirm(t('Discard unsaved changes?', 'बिना सेव किए बदलाव हटाएँ?'))) action();
  };

  async function save(event) {
    event.preventDefault();
    setBusy(true);
    setError(null);
    setStatus(false);
    try {
      const { title, code, family, section, html, published, editedAt } = entry;
      const result = await run(resource, { method: 'PATCH', body: { title, code, family, section, html, published, editedAt } });
      setEntry(result.entry);
      setSaved(result.entry);
      setStatus(true);
      onSaved();
    } catch (err) {
      setError(err);
    } finally {
      setBusy(false);
    }
  }

  return <main className="shell">
    <button type="button" className="plain back" onClick={() => leave(onClose)}><ArrowLeft size={17} />{t('TSD library', 'TSD निर्देशिका')}</button>
    <h1>{t('Edit topic', 'विषय संपादित करें')}</h1>
    {error && <p className="error" role="alert">{message(error, t)}</p>}
    {entry ? <div className="editor-grid">
      <form className="panel edit-form" onSubmit={save}>
        <div className="entry-meta">
          <strong>{entry.locale === 'hi' ? 'हिंदी' : 'English'}</strong>
          {translations.map((translation) => <button key={translation.id} type="button" className="plain"
            onClick={() => leave(() => onNavigate(translation.id))}>{t('Open', 'खोलें')} {translation.locale === 'hi' ? 'हिंदी' : 'English'}<ChevronRight size={16} /></button>)}
        </div>
        <label>{t('Title', 'शीर्षक')}<input required maxLength={350} value={entry.title}
          onChange={(event) => change('title', event.target.value)} /></label>
        <label>{t('Fault code', 'फ़ॉल्ट कोड')}<input maxLength={40} value={entry.code}
          onChange={(event) => change('code', event.target.value)} /></label>
        <div className="two-fields">
          <label>{t('Locomotive type', 'लोको का प्रकार')}<select value={entry.family}
            onChange={(event) => change('family', event.target.value)}>
            {Object.entries(families).map(([key, labels]) => <option key={key} value={key}>{t(...labels)}</option>)}
          </select></label>
          <label>{t('Section', 'सेक्शन')}<select value={entry.section} onChange={(event) => change('section', event.target.value)}>
            {Object.entries(sections).map(([key, labels]) => <option key={key} value={key}>{t(...labels)}</option>)}
          </select></label>
        </div>
        <label>{t('Article content (HTML)', 'लेख की सामग्री (HTML)')}
          <textarea required maxLength={170000} rows={13} value={entry.html}
            onChange={(event) => change('html', event.target.value)} /></label>
        <label className="check"><input type="checkbox" checked={entry.published}
          onChange={(event) => change('published', event.target.checked)} />{t('Published in the app', 'ऐप में प्रकाशित')}</label>
        <div className="inline-actions">
          <button type="submit" className="primary" disabled={busy || !changed}>{busy ? t('Saving…', 'सेव हो रहा है…') : t('Save changes', 'बदलाव सेव करें')}</button>
          {status && <span className="success" role="status">{t('Changes saved.', 'बदलाव सेव हो गए।')}</span>}
        </div>
      </form>
      <aside className="panel preview">
        <h2>{t('Saved preview', 'सेव किया गया प्रीव्यू')}</h2>
        <h3>{saved.title}</h3>
        <div className="article" lang={saved.locale} onClick={(event) => {
          const href = event.target.closest('a')?.getAttribute('href');
          if (href?.startsWith('article/')) {
            event.preventDefault();
            leave(() => onNavigate(decodeURIComponent(href.slice(8))));
          }
        }} dangerouslySetInnerHTML={{
          __html: saved.html.replace(/(["'])media\/([0-9a-f]{64})\1/g, '$1/api/admin/media/$2$1'),
        }} />
        <p className="source">{saved.source}<br />{saved.sourceFile}</p>
      </aside>
    </div> : !error && <p role="status">{t('Loading topic…', 'विषय लोड हो रहा है…')}</p>}
  </main>;
}

createRoot(document.getElementById('root')).render(<App />);
