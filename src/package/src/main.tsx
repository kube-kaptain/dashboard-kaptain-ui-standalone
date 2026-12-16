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

function here(): string {
  return window.location.pathname + window.location.search;
}

function Site() {
  // Going back or forward starts the dashboard afresh from the address it
  // lands on.
  const [visit, setVisit] = useState(0);
  const tab = useRef<string | null>(null);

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
      initialView={viewFromAddress(window.location.pathname, window.location.search)}
      onViewChange={follow}
    />
  );
}

const root = document.getElementById('root');
if (root) createRoot(root).render(<Site />);
