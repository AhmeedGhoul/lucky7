// The one door to the Lucky7 API: the same NestJS backend and database as the mobile app.
// Access token in memory; refresh token in localStorage ("keep me signed in") or sessionStorage.
// Money always travels as decimal strings: this file never turns it into a JS number.

export const API_BASE = (
  import.meta.env.VITE_API_BASE_URL ?? 'http://localhost:3100'
).replace(/\/$/, '');

export interface PublicUser {
  id: string;
  email: string;
  fullName: string;
  role: 'VP_FINANCE' | 'FINANCE_MANAGER' | 'VIEWER';
  isActive: boolean;
  personId: string | null;
}

interface TokenPair {
  accessToken: string;
  refreshToken: string;
  expiresIn: number;
}

export class ApiError extends Error {
  readonly status: number;
  readonly details: string[];
  readonly code?: string;
  readonly body: unknown;
  constructor(status: number, message: string, details: string[] = [], code?: string, body?: unknown) {
    super(message);
    this.status = status;
    this.details = details;
    this.code = code;
    this.body = body;
  }
  /** One readable sentence for the screen. */
  get readable(): string {
    if (this.status === 0) return "Can't reach the server. Check your connection and try again.";
    if (this.details.length) return this.details.join(' · ');
    return this.message;
  }
}

const KEY = 'lucky7.refresh';
const ACCESS_KEY = 'lucky7.access';
/** The short-lived access token, kept for this browser tab so a reload needs no refresh call. */
let accessToken: string | null = readAccess();
let refreshing: Promise<'ok' | 'denied' | 'busy'> | null = null;

function readAccess(): string | null {
  try {
    const raw = sessionStorage.getItem(ACCESS_KEY);
    if (!raw) return null;
    const { token, until } = JSON.parse(raw) as { token: string; until: number };
    return Date.now() < until ? token : null;
  } catch {
    return null;
  }
}

function saveAccess(token: string | null, expiresIn = 0) {
  accessToken = token;
  try {
    if (token) sessionStorage.setItem(ACCESS_KEY, JSON.stringify({ token, until: Date.now() + Math.max(0, expiresIn - 30) * 1000 }));
    else sessionStorage.removeItem(ACCESS_KEY);
  } catch {
    /* memory only */
  }
}
let onSignedOut: (() => void) | null = null;

export function setSignedOutHandler(fn: () => void) {
  onSignedOut = fn;
}

function readRefresh(): string | null {
  try {
    return localStorage.getItem(KEY) ?? sessionStorage.getItem(KEY);
  } catch {
    return null;
  }
}

function saveRefresh(token: string | null, remember = readRemember()) {
  try {
    localStorage.removeItem(KEY);
    sessionStorage.removeItem(KEY);
    if (token) (remember ? localStorage : sessionStorage).setItem(KEY, token);
  } catch {
    /* storage blocked: the session lasts until the tab closes */
  }
}

function readRemember(): boolean {
  try {
    return localStorage.getItem(KEY) !== null || sessionStorage.getItem(KEY) === null;
  } catch {
    return false;
  }
}

export function hasSession(): boolean {
  return accessToken !== null || readRefresh() !== null;
}

/** 'denied': the session is over (sign in again); 'busy': try later (rate limit, network). */
async function refresh(): Promise<'ok' | 'denied' | 'busy'> {
  const token = readRefresh();
  if (!token) return 'denied';
  refreshing ??= (async () => {
    try {
      const res = await fetch(`${API_BASE}/auth/refresh`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ refreshToken: token }),
      });
      if (!res.ok) {
        if (res.status === 401 || res.status === 400) {
          saveRefresh(null);
          return 'denied';
        }
        return 'busy';
      }
      const pair = (await res.json()) as TokenPair;
      saveAccess(pair.accessToken, pair.expiresIn);
      saveRefresh(pair.refreshToken);
      return 'ok';
    } catch {
      return 'busy';
    } finally {
      setTimeout(() => (refreshing = null), 0);
    }
  })();
  return refreshing;
}

export interface RequestOptions {
  method?: 'GET' | 'POST' | 'PATCH' | 'PUT' | 'DELETE';
  body?: unknown;
  query?: Record<string, string | number | boolean | null | undefined>;
  /** The record's updatedAt: the server refuses the edit if someone changed it meanwhile. */
  ifMatch?: string;
  raw?: boolean;
}

function url(path: string, query?: RequestOptions['query']): string {
  const u = new URL(`${API_BASE}${path}`);
  for (const [k, v] of Object.entries(query ?? {})) {
    if (v !== undefined && v !== null && v !== '') u.searchParams.set(k, String(v));
  }
  return u.toString();
}

export async function api<T = unknown>(path: string, opts: RequestOptions = {}): Promise<T> {
  const method = opts.method ?? 'GET';
  if (!accessToken && readRefresh()) await refresh();
  // One key per click: a retried write is applied once (server V29).
  const idem = method === 'GET' ? null : crypto.randomUUID();
  const send = () =>
    fetch(url(path, opts.query), {
      method,
      headers: {
        ...(opts.body !== undefined ? { 'Content-Type': 'application/json' } : {}),
        ...(accessToken ? { Authorization: `Bearer ${accessToken}` } : {}),
        ...(idem ? { 'Idempotency-Key': idem } : {}),
        ...(opts.ifMatch ? { 'If-Match': opts.ifMatch } : {}),
      },
      body: opts.body !== undefined ? JSON.stringify(opts.body) : undefined,
    });
  let res: Response;
  let renewed: 'ok' | 'denied' | 'busy' | null = null;
  try {
    res = await send();
    if (res.status === 401) {
      saveAccess(null);
      renewed = await refresh();
      if (renewed === 'ok') res = await send();
    }
  } catch {
    throw new ApiError(0, 'Network error');
  }
  if (res.status === 401) {
    if (renewed === 'busy') throw new ApiError(0, 'Network error');
    saveAccess(null);
    saveRefresh(null);
    onSignedOut?.();
  }
  if (!res.ok) {
    let body: Record<string, unknown> = {};
    try {
      body = await res.json();
    } catch {
      /* not JSON */
    }
    throw new ApiError(
      res.status,
      String(body.message ?? `Request failed (${res.status})`),
      Array.isArray(body.details) ? body.details.map(String) : [],
      typeof body.code === 'string' ? body.code : undefined,
      body,
    );
  }
  if (opts.raw) return res as unknown as T;
  if (res.status === 204) return undefined as T;
  const text = await res.text();
  return (text ? JSON.parse(text) : undefined) as T;
}

export async function login(email: string, password: string, remember: boolean): Promise<PublicUser> {
  let res: Response;
  try {
    res = await fetch(`${API_BASE}/auth/login`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: email.trim(), password }),
    });
  } catch {
    throw new ApiError(0, 'Network error');
  }
  if (!res.ok) {
    const body = await res.json().catch(() => ({}));
    if (res.status === 429) throw new ApiError(429, 'Too many attempts. Wait a minute and try again.');
    if (res.status === 401) throw new ApiError(401, 'Wrong email or password.');
    throw new ApiError(res.status, String(body.message ?? 'Sign-in failed'));
  }
  const j = (await res.json()) as TokenPair & { user: PublicUser };
  saveAccess(j.accessToken, j.expiresIn);
  saveRefresh(j.refreshToken, remember);
  return j.user;
}

export async function logout() {
  const token = readRefresh();
  try {
    if (token && accessToken) await api('/auth/logout', { method: 'POST', body: { refreshToken: token } });
  } catch {
    /* signing out locally is enough */
  }
  saveAccess(null);
  saveRefresh(null);
}

/** Uploads one file as multipart form data (receipts and proofs). */
export async function upload<T>(path: string, file: File): Promise<T> {
  if (!accessToken && readRefresh()) await refresh();
  const send = () => {
    const form = new FormData();
    form.append('file', file);
    return fetch(`${API_BASE}${path}`, {
      method: 'POST',
      headers: { ...(accessToken ? { Authorization: `Bearer ${accessToken}` } : {}), 'Idempotency-Key': crypto.randomUUID() },
      body: form,
    });
  };
  let res = await send().catch(() => {
    throw new ApiError(0, 'Network error');
  });
  if (res.status === 401 && (await refresh()) === 'ok') res = await send();
  if (!res.ok) {
    const body = await res.json().catch(() => ({}));
    throw new ApiError(res.status, String(body.message ?? 'Upload failed'), Array.isArray(body.details) ? body.details : []);
  }
  return (await res.json()) as T;
}

/** Downloads a file the API streams (e.g. the Excel export). */
export async function download(path: string, query: RequestOptions['query'], fallbackName: string) {
  const res = await api<Response>(path, { query, raw: true });
  const blob = await res.blob();
  const cd = res.headers.get('content-disposition') ?? '';
  const name = /filename="?([^";]+)"?/.exec(cd)?.[1] ?? fallbackName;
  const a = document.createElement('a');
  a.href = URL.createObjectURL(blob);
  a.download = name;
  a.click();
  setTimeout(() => URL.revokeObjectURL(a.href), 2000);
}
