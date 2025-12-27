import { useState, useEffect } from 'react';
import { useAuth } from './contexts/AuthContext';
import { supabase } from './lib/supabase';
import Auth from './pages/Auth';
import ResetPassword from './pages/ResetPassword';
import Dashboard from './pages/Dashboard';
import Quest from './pages/Quest';
import PvP from './pages/PvP';
import Clan from './pages/Clan';
import Chat from './pages/Chat';
import Sanctuary from './pages/Sanctuary';
import Profile from './pages/Profile';
import Leaderboard from './pages/Leaderboard';
import Rules from './pages/Rules';
import Wiki from './pages/Wiki';
import Admin from './pages/Admin';
import Layout from './components/Layout';

function App() {
  const { user, player, loading } = useAuth();
  const [currentPage, setCurrentPage] = useState('dashboard');
  const [pageParams, setPageParams] = useState<any>(null);
  const [showRulesModal, setShowRulesModal] = useState(false);
  const [rulesData, setRulesData] = useState<{ content: string; updated_at: string } | null>(null);
  const [acceptingRules, setAcceptingRules] = useState(false);

  useEffect(() => {
    const handleNavigate = (event: any) => {
      if (typeof event.detail === 'string') {
        setCurrentPage(event.detail);
        setPageParams(null);
      } else {
        setCurrentPage(event.detail.page);
        setPageParams(event.detail.params || null);
      }
    };
    window.addEventListener('navigate', handleNavigate);
    return () => window.removeEventListener('navigate', handleNavigate);
  }, []);

  useEffect(() => {
    if (player && user) {
      checkRulesAcceptance();
    }
  }, [player?.id, user]);

  useEffect(() => {
    window.scrollTo(0, 0);
  }, [currentPage]);

  const checkRulesAcceptance = async () => {
    try {
      const { data, error } = await supabase.rpc('get_game_rules');
      if (error) throw error;

      if (data && data.success && !data.has_accepted) {
        setRulesData({
          content: data.content,
          updated_at: data.updated_at,
        });
        setShowRulesModal(true);
      }
    } catch (error) {
      console.error('Error checking rules acceptance:', error);
    }
  };

  const handleAcceptRules = async () => {
    if (!player) return;

    setAcceptingRules(true);
    try {
      const { data, error } = await supabase.rpc('accept_game_rules', {
        p_player_id: player.id,
      });

      if (error) throw error;

      const result = data as { success: boolean; error?: string };
      if (result.success) {
        setShowRulesModal(false);
        setRulesData(null);
      } else {
        alert(result.error || 'Failed to accept rules');
      }
    } catch (error: unknown) {
      const message = error instanceof Error ? error.message : 'Unknown error';
      alert(`Error: ${message}`);
    } finally {
      setAcceptingRules(false);
    }
  };

  if (loading) {
    return (
      <div className="min-h-screen bg-gradient-to-br from-slate-900 via-slate-800 to-slate-900 flex items-center justify-center">
        <div className="text-amber-400 text-xl">Loading...</div>
      </div>
    );
  }

  if (!user || !player) {
    const hashParams = new URLSearchParams(window.location.hash.substring(1));
    const type = hashParams.get('type');

    if (type === 'recovery') {
      return <ResetPassword />;
    }

    return <Auth />;
  }

  const renderPage = () => {
    switch (currentPage) {
      case 'dashboard':
        return <Dashboard />;
      case 'quest':
        return <Quest />;
      case 'pvp':
        return <PvP />;
      case 'clan':
        return <Clan />;
      case 'chat':
        return <Chat />;
      case 'sanctuary':
        return <Sanctuary />;
      case 'profile':
        return <Profile playerId={pageParams?.playerId} />;
      case 'leaderboard':
        return <Leaderboard />;
      case 'rules':
        return <Rules />;
      case 'wiki':
        return <Wiki />;
      case 'admin':
        return player?.is_admin ? <Admin /> : <Dashboard />;
      default:
        return <Dashboard />;
    }
  };

  return (
    <>
      <Layout currentPage={currentPage} onNavigate={setCurrentPage}>
        {renderPage()}
      </Layout>

      {showRulesModal && rulesData && (
        <div className="fixed inset-0 bg-black/90 flex items-center justify-center z-50 p-4">
          <div className="bg-zinc-950 border-4 border-yellow-600 max-w-3xl w-full max-h-[90vh] flex flex-col">
            <div className="bg-gradient-to-r from-yellow-600 to-yellow-500 border-b-4 border-yellow-600 px-6 py-4">
              <h2 className="text-black font-bold text-2xl">RULES & EXPECTATIONS</h2>
              <p className="text-black text-sm mt-1">You must accept these rules to continue playing</p>
            </div>

            <div className="p-6 overflow-y-auto flex-1 bg-zinc-900/50">
              <pre className="text-yellow-500 text-sm leading-relaxed whitespace-pre-wrap font-mono">
{rulesData.content}
              </pre>

              <div className="mt-6 p-4 bg-yellow-900/20 border-2 border-yellow-600/50">
                <p className="text-yellow-500 text-xs">
                  Last updated: {new Date(rulesData.updated_at).toLocaleDateString('en-US', {
                    year: 'numeric',
                    month: 'long',
                    day: 'numeric',
                  })}
                </p>
              </div>
            </div>

            <div className="border-t-4 border-yellow-600/50 p-6 bg-zinc-900/50">
              <button
                onClick={handleAcceptRules}
                disabled={acceptingRules}
                className="w-full px-6 py-4 bg-yellow-600 hover:bg-yellow-500 text-black font-bold text-lg border-4 border-yellow-500 hover:border-yellow-400 transition-all disabled:opacity-50 disabled:cursor-not-allowed shadow-lg shadow-yellow-500/20"
              >
                {acceptingRules ? 'ACCEPTING...' : 'I ACCEPT THESE RULES'}
              </button>
              <p className="text-center text-xs text-gray-600 mt-3">
                You must accept to continue playing
              </p>
            </div>
          </div>
        </div>
      )}
    </>
  );
}

export default App;
