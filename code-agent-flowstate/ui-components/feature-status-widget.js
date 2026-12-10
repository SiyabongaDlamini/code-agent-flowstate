/**
 * Zero-dependency FlowState Feature Status Banner.
 * Drop into any HTML page:
 *   <script src="/feature-status-widget.js" defer></script>
 */
(function initFlowStateNotice() {
  const MANIFEST_URL = '/agent-feature-status.json';
  const DISMISS_KEY = 'flowstate_dismissed_notices_v1';

  function getDismissed() {
    try {
      return JSON.parse(localStorage.getItem(DISMISS_KEY) || '[]');
    } catch {
      return [];
    }
  }

  function saveDismissed(ids) {
    try {
      localStorage.setItem(DISMISS_KEY, JSON.stringify(ids));
    } catch {
      // Ignore storage errors
    }
  }

  async function mount() {
    let manifest;
    try {
      const res = await fetch(MANIFEST_URL, { cache: 'no-cache' });
      if (!res.ok) return;
      manifest = await res.json();
    } catch {
      return;
    }

    if (!manifest || !Array.isArray(manifest.features)) return;

    const route = window.location.pathname;
    const dismissed = getDismissed();
    const active = manifest.features.filter((f) => {
      if (f.status === 'stable') return false;
      if (dismissed.includes(f.id)) return false;
      if (f.route && f.route !== '*' && f.route !== route) return false;
      return true;
    });

    if (active.length === 0) return;

    const container = document.createElement('aside');
    container.setAttribute('aria-label', 'Product feature updates');
    Object.assign(container.style, {
      display: 'flex',
      flexDirection: 'column',
      gap: '8px',
      padding: '10px 16px',
      backgroundColor: '#0A0A0A',
      color: '#F5F5F5',
      borderBottom: '1px solid #262626',
      fontFamily: 'system-ui, -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif',
      fontSize: '13px',
      lineHeight: '1.4'
    });

    active.forEach((item) => {
      const isConstruction = item.status === 'under_construction';
      const row = document.createElement('div');
      Object.assign(row.style, {
        display: 'flex',
        alignItems: 'center',
        justifyContent: 'space-between',
        gap: '12px',
        maxWidth: '1200px',
        width: '100%',
        margin: '0 auto'
      });

      const left = document.createElement('div');
      Object.assign(left.style, { display: 'flex', alignItems: 'center', gap: '10px', flexWrap: 'wrap' });

      const badge = document.createElement('span');
      badge.textContent = isConstruction ? 'UNDER CONSTRUCTION' : 'NEW';
      Object.assign(badge.style, {
        padding: '2px 7px',
        borderRadius: '4px',
        fontSize: '11px',
        fontWeight: '600',
        letterSpacing: '0.04em',
        backgroundColor: isConstruction ? '#2E2610' : '#14291E',
        color: isConstruction ? '#F5C451' : '#4ADE80',
        border: `1px solid ${isConstruction ? '#5C4B1C' : '#1F5135'}`
      });

      const title = document.createElement('strong');
      title.textContent = item.title;
      title.style.color = '#FFFFFF';

      const msg = document.createElement('span');
      msg.textContent = item.message;
      msg.style.color = '#A3A3A3';

      left.append(badge, title, msg);

      const btn = document.createElement('button');
      btn.type = 'button';
      btn.textContent = 'Dismiss';
      Object.assign(btn.style, {
        background: 'transparent',
        border: '1px solid #333333',
        color: '#A3A3A3',
        borderRadius: '4px',
        padding: '2px 8px',
        fontSize: '11px',
        cursor: 'pointer'
      });
      btn.addEventListener('click', () => {
        const next = Array.from(new Set([...getDismissed(), item.id]));
        saveDismissed(next);
        row.remove();
        if (container.children.length === 0) container.remove();
      });

      row.append(left, btn);
      container.appendChild(row);
    });

    document.body.prepend(container);
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', mount);
  } else {
    mount();
  }
})();
