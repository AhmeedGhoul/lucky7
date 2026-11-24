import { useQueryClient } from '@tanstack/react-query';
import { createContext, useCallback, useContext, useEffect, useState, type ReactNode } from 'react';
import { api, hasSession, login as apiLogin, logout as apiLogout, setSignedOutHandler, type PublicUser } from '../api/client';

interface Auth {
  user: PublicUser | null;
  ready: boolean;
  isVp: boolean;
  /** VIEWER is read-only (V15): the server refuses every write, the site hides the buttons. */
  canEdit: boolean;
  signIn: (email: string, password: string, remember: boolean) => Promise<void>;
  signOut: () => Promise<void>;
  expired: boolean;
}

const Ctx = createContext<Auth | null>(null);

export function AuthProvider({ children }: { children: ReactNode }) {
  const qc = useQueryClient();
  const [user, setUser] = useState<PublicUser | null>(null);
  const [ready, setReady] = useState(false);
  const [expired, setExpired] = useState(false);

  useEffect(() => {
    setSignedOutHandler(() => {
      setUser((u) => {
        if (u) setExpired(true);
        return null;
      });
      qc.clear();
    });
    if (!hasSession()) {
      setReady(true);
      return;
    }
    api<PublicUser>('/auth/me')
      .then(setUser)
      .catch(() => setUser(null))
      .finally(() => setReady(true));
  }, [qc]);

  const signIn = useCallback(async (email: string, password: string, remember: boolean) => {
    const u = await apiLogin(email, password, remember);
    setExpired(false);
    setUser(u);
  }, []);

  const signOut = useCallback(async () => {
    await apiLogout();
    qc.clear();
    setUser(null);
  }, [qc]);

  return (
    <Ctx.Provider
      value={{
        user,
        ready,
        isVp: user?.role === 'VP_FINANCE',
        canEdit: !!user && user.role !== 'VIEWER',
        signIn,
        signOut,
        expired,
      }}
    >
      {children}
    </Ctx.Provider>
  );
}

export function useAuth(): Auth {
  const a = useContext(Ctx);
  if (!a) throw new Error('useAuth outside AuthProvider');
  return a;
}

export const ROLE_LABEL: Record<PublicUser['role'], string> = {
  VP_FINANCE: 'VP Finance',
  FINANCE_MANAGER: 'Finance Manager',
  VIEWER: 'Viewer',
};
