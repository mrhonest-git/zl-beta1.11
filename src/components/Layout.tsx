import { ReactNode, useState, useEffect } from 'react';
import { useAuth } from '../contexts/AuthContext';
import { useTheme } from '../contexts/ThemeContext';
import { supabase } from '../lib/supabase';
import { Sword, Scroll, Trophy, LogOut, Home, Castle, Users, Mail, User, Shield, Zap, Coins, Sun, Moon } from 'lucide-react';
import TurnTimer from './TurnTimer';

interface LayoutProps {
  children: ReactNode;
  currentPage: string;
  onNavigate: (page: string) => void;
}

export default function Layout({ children, currentPage, onNavigate }: LayoutProps) {
  const { player, signOut } = useAuth();
  const { theme, toggleTheme } = useTheme();
  const [activeUsers, setActiveUsers] = useState<number | null>(null);
  const [clanUpkeepDue, setClanUpkeepDue] = useState(false);

  const calculateXpNeeded = (level: number): number => {
    return Math.floor(100 * Math.pow(level, 1.5));
  };

  useEffect(() => {
    const fetchActiveUsers = async () => {
      try {
        const { data, error } = await supabase.rpc('get_active_users_count');
        if (error) throw error;
        setActiveUsers(data);
      } catch (error) {
        console.error('Failed to fetch active users:', error);
      }
    };

    fetchActiveUsers();
    const interval = setInterval(fetchActiveUsers, 60000);

    return () => clearInterval(interval);
  }, []);

  useEffect(() => {
    const checkClanUpkeep = async () => {
      if (!player?.clan_id) {
        setClanUpkeepDue(false);
        return;
      }

      try {
        const { data, error } = await supabase
          .from('clans')
          .select('gold, member_count, last_upkeep_check')
          .eq('id', player.clan_id)
          .single();

        if (error || !data) {
          setClanUpkeepDue(false);
          return;
        }

        const upkeepCost = 10;
        const nextUpkeepTime = new Date(data.last_upkeep_check);
        nextUpkeepTime.setHours(nextUpkeepTime.getHours() + 24);
        const now = new Date();
        const hoursUntilUpkeep = (nextUpkeepTime.getTime() - now.getTime()) / (1000 * 60 * 60);

        const isLowOnGold = data.gold < upkeepCost;
        const isDueSoon = hoursUntilUpkeep <= 6;

        setClanUpkeepDue(isLowOnGold || isDueSoon);
      } catch (error) {
        console.error('Failed to check clan upkeep:', error);
        setClanUpkeepDue(false);
      }
    };

    checkClanUpkeep();
    const interval = setInterval(checkClanUpkeep, 300000);

    return () => clearInterval(interval);
  }, [player?.clan_id]);

  const menuItems = [
    { id: 'dashboard', label: 'Dashboard', icon: Home },
    { id: 'quest', label: 'Quest', icon: Scroll },
    { id: 'pvp', label: 'PvP', icon: Sword },
    { id: 'clan', label: 'Clan', icon: Users },
    { id: 'sanctuary', label: 'Sanctuary', icon: Castle },
    { id: 'leaderboard', label: 'Leaderboard', icon: Trophy },
  ];

  return (
    <div className={`min-h-screen transition-colors duration-300 ${theme === 'dark' ? 'bg-zinc-900' : 'bg-gray-50'}`}>
      {/* Fixed Header Container */}
      <div className={`fixed top-0 left-0 right-0 z-50 transition-colors duration-300 ${theme === 'dark' ? 'bg-zinc-900' : 'bg-gray-50'}`}>
        <nav className={`border-b-2 shadow-2xl transition-colors duration-300 ${
          theme === 'dark'
            ? 'bg-black border-yellow-600/50 shadow-yellow-500/10'
            : 'bg-white border-yellow-500/30 shadow-yellow-400/10'
        }`}>
          <div className="max-w-7xl mx-auto px-2 sm:px-4">
            <div className="flex items-center justify-between h-14 sm:h-16">
              <div className="flex items-center space-x-2 sm:space-x-8">
                <button
                  onClick={() => onNavigate('dashboard')}
                  className={`flex items-center gap-1 sm:gap-2 text-sm sm:text-2xl font-bold font-cinzel transition-colors tracking-wider ${
                    theme === 'dark'
                      ? 'text-yellow-500 drop-shadow-[0_0_10px_rgba(234,179,8,0.5)] hover:text-yellow-400'
                      : 'text-gray-900 drop-shadow-[0_0_8px_rgba(234,179,8,0.3)] hover:text-gray-700'
                  }`}
                >
                  <Zap className={`w-5 h-5 sm:w-7 sm:h-7 ${theme === 'dark' ? 'fill-yellow-500' : 'fill-yellow-600'}`} />
                  ZEUS' LEGACY
                </button>
                <div className="hidden md:flex space-x-1">
                  {menuItems.map((item) => {
                    const Icon = item.icon;
                    const showNotification = item.id === 'clan' && clanUpkeepDue;
                    return (
                      <button
                        key={item.id}
                        onClick={() => onNavigate(item.id)}
                        className={`px-4 py-2 flex items-center space-x-2 transition-all border-2 relative ${
                          currentPage === item.id
                            ? theme === 'dark'
                              ? 'bg-yellow-500/90 text-black border-yellow-600 font-bold shadow-lg shadow-yellow-500/20'
                              : 'bg-yellow-500/90 text-black border-yellow-600 font-bold shadow-lg shadow-yellow-500/20'
                            : theme === 'dark'
                              ? 'text-yellow-500/80 border-transparent hover:border-yellow-500/50 hover:text-yellow-400'
                              : 'text-gray-700 border-transparent hover:border-yellow-500/50 hover:text-gray-900'
                        }`}
                      >
                        <Icon size={18} />
                        <span>{item.label}</span>
                        {showNotification && (
                          <span className="absolute -top-1 -right-1 w-3 h-3 bg-red-500 border-2 border-black rounded-full animate-pulse" title="Clan upkeep due soon!"></span>
                        )}
                      </button>
                    );
                  })}
                </div>
              </div>
              <div className="flex items-center space-x-1 sm:space-x-4">
                {player && (
                  <>
                    <TurnTimer player={player} />
                    <div className={`flex items-center space-x-1 sm:space-x-2 px-1.5 sm:px-3 py-1 sm:py-2 border-2 rounded shadow-lg transition-colors duration-300 ${
                      theme === 'dark'
                        ? 'bg-zinc-950 border-yellow-600/50 shadow-yellow-500/10'
                        : 'bg-yellow-50 border-yellow-500/40 shadow-yellow-400/10'
                    }`}>
                      <Coins size={14} className={`sm:w-4 sm:h-4 ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'}`} />
                      <div className="flex items-center space-x-0.5 sm:space-x-1">
                        <span className={`font-bold text-xs sm:text-sm ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'}`}>{player.gold.toLocaleString()}</span>
                        <span className={`text-[10px] sm:text-xs hidden xs:inline ${theme === 'dark' ? 'text-gray-600' : 'text-gray-500'}`}>GOLD</span>
                      </div>
                    </div>
                  </>
                )}
                <button
                  onClick={toggleTheme}
                  className={`p-2 rounded-lg border-2 transition-all duration-300 ${
                    theme === 'dark'
                      ? 'bg-zinc-950 border-yellow-600/50 text-yellow-500 hover:bg-zinc-900 hover:border-yellow-500/70'
                      : 'bg-yellow-50 border-yellow-500/40 text-gray-900 hover:bg-yellow-100 hover:border-yellow-500/60'
                  }`}
                  title={theme === 'dark' ? 'Switch to Light Mode' : 'Switch to Dark Mode'}
                >
                  {theme === 'dark' ? <Sun size={16} className="sm:w-[18px] sm:h-[18px]" /> : <Moon size={16} className="sm:w-[18px] sm:h-[18px]" />}
                </button>
                <div className={`flex items-center space-x-1 sm:space-x-2 border-l-2 pl-1 sm:pl-4 transition-colors duration-300 ${
                  theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/30'
                }`}>
                  <button
                    onClick={() => onNavigate('profile')}
                    className={`flex items-center space-x-1 px-2 sm:px-3 py-1.5 sm:py-2 border-2 transition-all ${
                      currentPage === 'profile'
                        ? 'bg-yellow-500/90 text-black border-yellow-600 font-bold'
                        : theme === 'dark'
                          ? 'text-yellow-500/80 border-transparent hover:border-yellow-500/50 hover:text-yellow-400'
                          : 'text-gray-700 border-transparent hover:border-yellow-500/50 hover:text-gray-900'
                    }`}
                    title="Profile"
                  >
                    <User size={14} className="sm:w-4 sm:h-4" />
                    <span className="text-[10px] sm:text-xs font-medium hidden sm:inline">{player?.username}</span>
                  </button>
                  <button
                    onClick={() => onNavigate('chat')}
                    className={`flex items-center space-x-1 px-2 sm:px-3 py-1.5 sm:py-2 border-2 transition-all ${
                      currentPage === 'chat'
                        ? 'bg-yellow-500/90 text-black border-yellow-600 font-bold'
                        : theme === 'dark'
                          ? 'text-yellow-500/80 border-transparent hover:border-yellow-500/50 hover:text-yellow-400'
                          : 'text-gray-700 border-transparent hover:border-yellow-500/50 hover:text-gray-900'
                    }`}
                    title="Messages"
                  >
                    <Mail size={14} className="sm:w-4 sm:h-4" />
                    <span className="text-[10px] sm:text-xs hidden sm:inline">Messages</span>
                  </button>
                  {player?.is_admin && (
                    <button
                      onClick={() => onNavigate('admin')}
                      className={`flex items-center space-x-1 px-2 sm:px-3 py-1.5 sm:py-2 border-2 transition-all ${
                        currentPage === 'admin'
                          ? 'bg-red-500/90 text-white border-red-600 font-bold'
                          : 'text-red-500/80 border-transparent hover:border-red-500/50 hover:text-red-400'
                      }`}
                      title="Admin Panel"
                    >
                      <Shield size={14} className="sm:w-4 sm:h-4" />
                      <span className="text-[10px] sm:text-xs hidden sm:inline">Admin</span>
                    </button>
                  )}
                  <button
                    onClick={signOut}
                    className={`transition-colors p-1 sm:p-2 ${
                      theme === 'dark'
                        ? 'text-gray-600 hover:text-yellow-500'
                        : 'text-gray-500 hover:text-yellow-600'
                    }`}
                    title="Sign Out"
                  >
                    <LogOut size={16} className="sm:w-[18px] sm:h-[18px]" />
                  </button>
                </div>
              </div>
            </div>
          </div>
        </nav>

        <div className={`md:hidden border-b-2 overflow-x-auto transition-colors duration-300 ${
          theme === 'dark'
            ? 'bg-black border-yellow-600/50'
            : 'bg-white border-yellow-500/30'
        }`}>
          <div className="flex space-x-1 px-4 py-2">
            {menuItems.map((item) => {
              const Icon = item.icon;
              const showNotification = item.id === 'clan' && clanUpkeepDue;
              return (
                <button
                  key={item.id}
                  onClick={() => onNavigate(item.id)}
                  className={`px-3 py-2 flex items-center space-x-2 whitespace-nowrap transition-all border-2 relative ${
                    currentPage === item.id
                      ? 'bg-yellow-500/90 text-black border-yellow-600 font-bold shadow-lg shadow-yellow-500/20'
                      : theme === 'dark'
                        ? 'text-yellow-500/80 border-transparent hover:border-yellow-500/50 hover:text-yellow-400'
                        : 'text-gray-700 border-transparent hover:border-yellow-500/50 hover:text-gray-900'
                  }`}
                >
                  <Icon size={16} />
                  <span className="text-sm">{item.label}</span>
                  {showNotification && (
                    <span className="absolute -top-1 -right-1 w-3 h-3 bg-red-500 border-2 border-black rounded-full animate-pulse" title="Clan upkeep due soon!"></span>
                  )}
                </button>
              );
            })}
          </div>
        </div>

        {/* Global Experience Bar */}
        {player && (
          <div className={`border-b-2 transition-colors duration-300 ${
            theme === 'dark'
              ? 'bg-black border-yellow-600/50'
              : 'bg-white border-yellow-500/30'
          }`}>
            <div className="max-w-7xl mx-auto px-4 py-2">
              <div className="flex items-center justify-between mb-1">
                <span className={`text-xs font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'}`}>LEVEL {player.level}</span>
                <span className={`text-xs ${theme === 'dark' ? 'text-gray-600' : 'text-gray-500'}`}>
                  {player.xp} / {calculateXpNeeded(player.level)} XP
                </span>
              </div>
              <div className={`w-full h-2 border overflow-hidden transition-colors duration-300 ${
                theme === 'dark'
                  ? 'bg-zinc-800 border-yellow-600/30'
                  : 'bg-gray-200 border-yellow-500/30'
              }`}>
                <div
                  className="bg-gradient-to-r from-yellow-600 to-yellow-500 h-full transition-all duration-500 shadow-lg shadow-yellow-500/50"
                  style={{ width: `${Math.min((player.xp / calculateXpNeeded(player.level)) * 100, 100)}%` }}
                />
              </div>
            </div>
          </div>
        )}
      </div>

      {/* Spacer to prevent content from being hidden under fixed header */}
      <div className="h-[108px] md:h-[90px]"></div>

      <main className="max-w-7xl mx-auto px-4 py-8">{children}</main>

      <footer className={`border-t-2 mt-12 transition-colors duration-300 ${
        theme === 'dark'
          ? 'bg-black border-yellow-600/50'
          : 'bg-white border-yellow-500/30'
      }`}>
        <div className="max-w-7xl mx-auto px-4 py-4">
          <div className="flex items-center justify-center space-x-6 text-xs">
            <button
              onClick={() => onNavigate('wiki')}
              className={`transition-colors ${
                theme === 'dark'
                  ? 'text-gray-600 hover:text-yellow-500'
                  : 'text-gray-500 hover:text-yellow-600'
              }`}
            >
              Game Wiki
            </button>
            <span className={theme === 'dark' ? 'text-gray-800' : 'text-gray-300'}>|</span>
            <button
              onClick={() => onNavigate('rules')}
              className={`transition-colors ${
                theme === 'dark'
                  ? 'text-gray-600 hover:text-yellow-500'
                  : 'text-gray-500 hover:text-yellow-600'
              }`}
            >
              Rules & Expectations
            </button>
            <span className={theme === 'dark' ? 'text-gray-800' : 'text-gray-300'}>|</span>
            {activeUsers !== null && (
              <>
                <span className={theme === 'dark' ? 'text-gray-600' : 'text-gray-500'}>
                  Active Users (30 days): <span className={`font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'}`}>{activeUsers}</span>
                </span>
                <span className={theme === 'dark' ? 'text-gray-800' : 'text-gray-300'}>|</span>
              </>
            )}
            <span className={theme === 'dark' ? 'text-gray-700' : 'text-gray-400'}>Zeus' Legacy &copy; 2025</span>
          </div>
        </div>
      </footer>
    </div>
  );
}
