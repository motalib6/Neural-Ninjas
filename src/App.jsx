import { useState } from 'react';
import { useApp } from './context/AppContext';
import SplashScreen from './components/SplashScreen';
import Dashboard from './components/Dashboard';
import FieldMap from './components/FieldMap';
import AnalysisReport from './components/AnalysisReport';
import BottomNav from './components/BottomNav';
import FloatingActionButton from './components/FloatingActionButton';
import Settings from './components/Settings';
import KillerDemoDashboard from './components/KillerDemoDashboard';
import FarmChatBot from './components/FarmChatBot';
import { WifiOff, RefreshCw } from 'lucide-react';

function App() {
  const [showSplash, setShowSplash] = useState(true);
  const { currentView, isConnected, connectionError, retryConnection } = useApp();

  if (showSplash) {
    return <SplashScreen onComplete={() => setShowSplash(false)} />;
  }

  const renderContent = () => {
    switch (currentView) {
      case 'dashboard': return <Dashboard />;
      case 'demo': return <KillerDemoDashboard />;
      case 'chat': return <FarmChatBot />;
      case 'map': return <FieldMap />;
      case 'report': return <AnalysisReport />;
      case 'settings': return <Settings />;
      default: return <Dashboard />;
    }
  };

  return (
    <div className="min-h-screen bg-neutral-50 pb-20 md:pb-0 md:pl-20 relative">
      <main className="min-h-screen w-full mx-auto max-w-md md:max-w-4xl shadow-2xl bg-white overflow-hidden relative">

        {/* ── Backend Offline Banner ──────────────────────────────────── */}
        {!isConnected && (
          <div className="relative z-50 bg-orange-500 text-white px-4 py-2 flex items-center gap-2 text-xs font-semibold">
            <WifiOff className="w-4 h-4 shrink-0" />
            <span className="flex-1 truncate">
              {connectionError || 'Backend offline — start: cd backend && uvicorn main:app --reload'}
            </span>
            <button
              onClick={retryConnection}
              className="flex items-center gap-1 bg-white/20 hover:bg-white/30 rounded-full px-2 py-1 transition-colors shrink-0"
            >
              <RefreshCw className="w-3 h-3" /> Retry
            </button>
          </div>
        )}

        <div className="h-full overflow-y-auto scrollbar-hide">
          {renderContent()}
        </div>

        {(currentView === 'dashboard' || currentView === 'map') && (
          <FloatingActionButton />
        )}

        <BottomNav />
      </main>

      <div className="hidden md:block absolute top-0 left-0 w-full h-full -z-10 bg-emerald-900/10 backdrop-blur-sm"></div>
    </div>
  );
}

export default App;
