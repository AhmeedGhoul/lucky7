import { Suspense } from 'react';
import { Navigate, Route, Routes } from 'react-router-dom';
import { PAGES, pageComponent } from './app/routes';
import Layout from './components/Layout';
import { DiceLoader, PageSkeleton } from './components/ui';
import { useAuth } from './lib/auth';
import LoginPage from './pages/LoginPage';

export default function App() {
  const { user, ready, isVp } = useAuth();
  if (!ready) return <DiceLoader label="Setting up the board…" />;
  if (!user) return <LoginPage />;
  return (
    <Routes>
      <Route element={<Layout />}>
        {PAGES.filter((p) => !p.vpOnly || isVp).map((p) => {
          const Page = pageComponent(p);
          return (
            <Route
              key={p.path}
              path={p.path === '/' ? undefined : p.path.slice(1)}
              index={p.path === '/'}
              element={
                // The shell stays; only the page area shows a skeleton while its code loads.
                <Suspense fallback={<PageSkeleton />}>
                  <Page />
                </Suspense>
              }
            />
          );
        })}
        <Route path="*" element={<Navigate to="/" replace />} />
      </Route>
    </Routes>
  );
}
