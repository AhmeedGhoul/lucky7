import { lazy, Suspense } from 'react';
import { Navigate, Route, Routes } from 'react-router-dom';
import Layout from './components/Layout';
import { DiceLoader } from './components/ui';
import { useAuth } from './lib/auth';
import LoginPage from './pages/LoginPage';

const Dashboard = lazy(() => import('./pages/DashboardPage'));
const Transactions = lazy(() => import('./pages/TransactionsPage'));
const TransactionDetail = lazy(() => import('./pages/TransactionDetailPage'));
const Treasury = lazy(() => import('./pages/TreasuryPage'));
const Approvals = lazy(() => import('./pages/ApprovalsPage'));
const People = lazy(() => import('./pages/PeoplePage'));
const Person = lazy(() => import('./pages/PersonPage'));
const Operations = lazy(() => import('./pages/OperationsPage'));
const Participant = lazy(() => import('./pages/ParticipantPage'));
const Accepted = lazy(() => import('./pages/AcceptedPage'));
const NationalCommittee = lazy(() => import('./pages/NationalCommitteePage'));
const NcMonth = lazy(() => import('./pages/NcMonthPage'));
const Todos = lazy(() => import('./pages/TodosPage'));
const Budget = lazy(() => import('./pages/BudgetPage'));
const Pnl = lazy(() => import('./pages/PnlPage'));
const Statistics = lazy(() => import('./pages/StatisticsPage'));
const Export = lazy(() => import('./pages/ExportPage'));
const Users = lazy(() => import('./pages/UsersPage'));
const Profile = lazy(() => import('./pages/ProfilePage'));

export default function App() {
  const { user, ready, isVp } = useAuth();
  if (!ready) return <DiceLoader label="Setting up the board…" />;
  if (!user) return <LoginPage />;
  return (
    <Suspense fallback={<DiceLoader />}>
      <Routes>
        <Route element={<Layout />}>
          <Route index element={<Dashboard />} />
          <Route path="transactions" element={<Transactions />} />
          <Route path="transactions/:id" element={<TransactionDetail />} />
          <Route path="treasury" element={<Treasury />} />
          <Route path="approvals" element={<Approvals />} />
          <Route path="people" element={<People />} />
          <Route path="people/:id" element={<Person />} />
          <Route path="operations" element={<Operations />} />
          <Route path="operations/accepted" element={<Accepted />} />
          <Route path="operations/participants/:id" element={<Participant />} />
          <Route path="national-committee" element={<NationalCommittee />} />
          <Route path="national-committee/:month" element={<NcMonth />} />
          <Route path="planner" element={<Todos />} />
          <Route path="planner/budget" element={<Budget />} />
          <Route path="reports/pnl" element={<Pnl />} />
          <Route path="reports/statistics" element={<Statistics />} />
          <Route path="export" element={<Export />} />
          {isVp && <Route path="users" element={<Users />} />}
          <Route path="profile" element={<Profile />} />
          <Route path="*" element={<Navigate to="/" replace />} />
        </Route>
      </Routes>
    </Suspense>
  );
}
