// SPDX-License-Identifier: MIT
// Copyright (c) 2025-2026 Kaptain contributors (Fred Cooke)
//
// The page's address and what it says. The tab is the path, so a pipeline or
// an environment has an address of its own. The rest is the query.
//
//   /pipelines/<id>
//   /environments/<name>
//   ?at=<time>&strategy=<id>&view=<mode>&sort=<key>&filter=<text>

import { viewFromQuery, viewToQuery } from 'dashboard-kaptain-ui-components';
import type { View } from 'dashboard-kaptain-ui-components';

export function tabFromPath(path: string): string {
  const parts = path.split('/').filter((part) => part !== '');
  if (parts.length !== 2) return '';
  let name: string;
  try {
    name = decodeURIComponent(parts[1]);
  } catch {
    return '';
  }
  if (parts[0] === 'pipelines') return 'pipeline:' + name;
  if (parts[0] === 'environments') return 'environment:' + name;
  return '';
}

export function pathForTab(tab: string): string {
  if (tab.indexOf('pipeline:') === 0) return '/pipelines/' + encodeURIComponent(tab.slice(9));
  if (tab.indexOf('environment:') === 0) return '/environments/' + encodeURIComponent(tab.slice(12));
  return '/';
}

// What an address asks for. Only what it says: the rest is as last used.
export function viewFromAddress(path: string, query: string): Partial<View> {
  const view = viewFromQuery(query);
  const tab = tabFromPath(path);
  if (tab) view.tab = tab;
  return view;
}

export function addressForView(view: View): string {
  const query = viewToQuery(view);
  return pathForTab(view.tab) + (query ? '?' + query : '');
}
