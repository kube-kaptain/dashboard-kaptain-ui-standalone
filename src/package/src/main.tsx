// SPDX-License-Identifier: MIT
// Copyright (c) 2025-2026 Kaptain contributors (Fred Cooke)
//
// The standalone page: the dashboard, filling the window, with what it shows
// kept in the address so that a view can be linked to.
//
// The api is expected at /api on the page's own origin. Whatever routes
// requests to this site routes that path to the api.

import { useCallback, useEffect, useRef, useState } from 'react';
import { createRoot } from 'react-dom/client';
import { Dashboard } from 'dashboard-kaptain-ui-components';
import type { View } from 'dashboard-kaptain-ui-components';
import { addressForView, viewFromAddress } from './address';

const TITLE = 'Kaptain Dashboard';

// Where the server hands out what a site puts in front of the title. It is
// a file of the pod's ConfigMap, holding those words and nothing else.
const TITLE_PREFIX_PATH = '/config/title-prefix';

function here(): string {
  return window.location.pathname + window.location.search;
}

// The title is shown as it stands at once, and gains its prefix when that
// arrives. Nothing in front, or nothing to be had, leaves it as it stands.
function useTitle(): string {
  const [title, setTitle] = useState(TITLE);

  useEffect(() => {
    let current = true;
    fetch(TITLE_PREFIX_PATH, { cache: 'no-store' })
      .then((response) => {
        // A path that is no file is answered with the page itself, which is
        // what comes back where there is no ConfigMap. That is no prefix.
        const type = response.headers.get('content-type') || '';
        if (!response.ok || type.indexOf('text/html') >= 0) return '';
        return response.text();
      })
      .then((text) => {
        const prefix = text.trim();
        if (!current || prefix === '' || prefix.indexOf('<') >= 0) return;
        setTitle(prefix + ' ' + TITLE);
        document.title = prefix + ' ' + TITLE;
      })
      .catch(() => {
        // Without it the title is only plainer.
      });
    return () => {
      current = false;
    };
  }, []);

  return title;
}

function Site() {
  // Going back or forward starts the dashboard afresh from the address it
  // lands on.
  const [visit, setVisit] = useState(0);
  const tab = useRef<string | null>(null);
  const title = useTitle();

  useEffect(() => {
    const moved = () => {
      tab.current = null;
      setVisit((count) => count + 1);
    };
    window.addEventListener('popstate', moved);
    return () => window.removeEventListener('popstate', moved);
  }, []);

  // A change of tab is a step that back returns from. Anything else, such as
  // a filter or the moment shown, only rewrites the address in place.
  const follow = useCallback((view: View) => {
    const address = addressForView(view);
    if (address !== here()) {
      const step = tab.current !== null && tab.current !== '' && view.tab !== tab.current;
      if (step) window.history.pushState(null, '', address);
      else window.history.replaceState(null, '', address);
    }
    tab.current = view.tab;
  }, []);

  return (
    <Dashboard
      key={visit}
      title={title}
      initialView={viewFromAddress(window.location.pathname, window.location.search)}
      onViewChange={follow}
    />
  );
}

const root = document.getElementById('root');
if (root) createRoot(root).render(<Site />);
