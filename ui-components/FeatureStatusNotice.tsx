import React, { useEffect, useState } from 'react';

export interface FeatureNoticeItem {
  id: string;
  title: string;
  status: 'new' | 'under_construction' | 'stable';
  message: string;
  route?: string;
}

interface FeatureManifest {
  updatedAt: string;
  features: FeatureNoticeItem[];
}

interface FeatureStatusNoticeProps {
  manifestUrl?: string;
  currentRoute?: string;
}

const DISMISS_KEY = 'flowstate_dismissed_notices_v1';

export const FeatureStatusNotice: React.FC<FeatureStatusNoticeProps> = ({
  manifestUrl = '/agent-feature-status.json',
  currentRoute
}) => {
  const [items, setItems] = useState<FeatureNoticeItem[]>([]);
  const [dismissed, setDismissed] = useState<string[]>(() => {
    try {
      const saved = window.localStorage.getItem(DISMISS_KEY);
      return saved ? JSON.parse(saved) : [];
    } catch {
      return [];
    }
  });

  useEffect(() => {
    let active = true;
    fetch(manifestUrl, { cache: 'no-cache' })
      .then((res) => (res.ok ? res.json() : null))
      .then((data: FeatureManifest | null) => {
        if (!active || !data || !Array.isArray(data.features)) return;
        const route = currentRoute || window.location.pathname;
        const visible = data.features.filter((f) => {
          if (f.status === 'stable') return false;
          if (f.route && f.route !== '*' && f.route !== route) return false;
          return true;
        });
        setItems(visible);
      })
      .catch(() => {
        // Fail silently so status notices never block the host application
      });
    return () => {
      active = false;
    };
  }, [manifestUrl, currentRoute]);

  const handleDismiss = (id: string) => {
    const next = Array.from(new Set([...dismissed, id]));
    setDismissed(next);
    try {
      window.localStorage.setItem(DISMISS_KEY, JSON.stringify(next));
    } catch {
      // Ignore storage quota errors
    }
  };

  const visibleItems = items.filter((item) => !dismissed.includes(item.id));
  if (visibleItems.length === 0) return null;

  return (
    <aside
      aria-label="Product feature updates"
      style={{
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
      }}
    >
      {visibleItems.map((item) => {
        const isConstruction = item.status === 'under_construction';
        return (
          <div
            key={item.id}
            style={{
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'space-between',
              gap: '12px',
              maxWidth: '1200px',
              width: '100%',
              margin: '0 auto'
            }}
          >
            <div style={{ display: 'flex', alignItems: 'center', gap: '10px', flexWrap: 'wrap' }}>
              <span
                style={{
                  display: 'inline-block',
                  padding: '2px 7px',
                  borderRadius: '4px',
                  fontSize: '11px',
                  fontWeight: 600,
                  letterSpacing: '0.04em',
                  textTransform: 'uppercase',
                  backgroundColor: isConstruction ? '#2E2610' : '#14291E',
                  color: isConstruction ? '#F5C451' : '#4ADE80',
                  border: `1px solid ${isConstruction ? '#5C4B1C' : '#1F5135'}`
                }}
              >
                {isConstruction ? 'Under Construction' : 'New'}
              </span>
              <strong style={{ fontWeight: 600, color: '#FFFFFF' }}>{item.title}</strong>
              <span style={{ color: '#A3A3A3' }}>{item.message}</span>
            </div>
            <button
              type="button"
              onClick={() => handleDismiss(item.id)}
              aria-label={`Dismiss notice for ${item.title}`}
              style={{
                background: 'transparent',
                border: '1px solid #333333',
                color: '#A3A3A3',
                borderRadius: '4px',
                padding: '2px 8px',
                fontSize: '11px',
                cursor: 'pointer'
              }}
            >
              Dismiss
            </button>
          </div>
        );
      })}
    </aside>
  );
};

export default FeatureStatusNotice;
