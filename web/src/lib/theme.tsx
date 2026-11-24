import { createContext, useContext, useEffect, useState, type ReactNode } from 'react';

const Ctx = createContext({ dark: false, toggle: () => {} });
const KEY = 'lucky7.theme';

function initial(): boolean {
  try {
    const saved = localStorage.getItem(KEY);
    if (saved) return saved === 'dark';
  } catch {
    /* no storage */
  }
  return window.matchMedia?.('(prefers-color-scheme: dark)').matches ?? false;
}

export function ThemeProvider({ children }: { children: ReactNode }) {
  const [dark, setDark] = useState(initial);
  useEffect(() => {
    document.documentElement.classList.toggle('dark', dark);
  }, [dark]);
  const toggle = () =>
    setDark((d) => {
      try {
        localStorage.setItem(KEY, d ? 'light' : 'dark');
      } catch {
        /* no storage */
      }
      return !d;
    });
  return <Ctx.Provider value={{ dark, toggle }}>{children}</Ctx.Provider>;
}

export const useTheme = () => useContext(Ctx);
