import { useState, useEffect } from 'react';
import { useAuth } from '../contexts/AuthContext';
import { useTheme } from '../contexts/ThemeContext';
import { supabase } from '../lib/supabase';
import { Users, Clock, Award, Shield, Bell, X } from 'lucide-react';
import UsernameDisplay from '../components/UsernameDisplay';
import GlobalChat from '../components/GlobalChat';

interface WorldEvent {
  id: string;
  created_at: string;
  event_type: string;
  public_text: string;
  related_player_username: string | null;
  related_clan_name: string | null;
}

interface OnlinePlayer {
  player_id: string;
  username: string;
  faction: string;
  clan_name: string | null;
  donor_tier: 'NONE' | 'GREEN' | 'ORANGE' | 'RED' | 'PURPLE';
  last_activity: string;
}

interface NewsPost {
  id: string;
  title: string;
  content: string;
  created_at: string;
  created_by_username: string | null;
  is_pinned: boolean;
}

interface ProtectionStatus {
  is_protected: boolean;
  protection_expires_at: string | null;
  reason: string;
}

interface Notification {
  id: string;
  type: string;
  title: string;
  message: string;
  action_type: string | null;
  action_data: Record<string, any>;
  is_read: boolean;
  created_at: string;
  expires_at: string | null;
}

export default function Dashboard() {
  const { player, refreshPlayer } = useAuth();
  const { theme } = useTheme();
  const [loading, setLoading] = useState(false);
  const [resultText, setResultText] = useState('');
  const [worldEvents, setWorldEvents] = useState<WorldEvent[]>([]);
  const [onlinePlayers, setOnlinePlayers] = useState<OnlinePlayer[]>([]);
  const [newsPosts, setNewsPosts] = useState<NewsPost[]>([]);
  const [showTrainModal, setShowTrainModal] = useState(false);
  const [showGatherModal, setShowGatherModal] = useState(false);
  const [showTransferModal, setShowTransferModal] = useState(false);
  const [expandedNews, setExpandedNews] = useState<Set<string>>(new Set());
  const [protectionStatus, setProtectionStatus] = useState<ProtectionStatus | null>(null);
  const [timeRemaining, setTimeRemaining] = useState<string>('');
  const [notifications, setNotifications] = useState<Notification[]>([]);
  const [transferUsername, setTransferUsername] = useState('');
  const [transferAmount, setTransferAmount] = useState('');
  const [usernameSearchResults, setUsernameSearchResults] = useState<string[]>([]);

  useEffect(() => {
    if (player) {
      loadWorldEvents();
      loadOnlinePlayers();
      loadNewsPosts();
      loadProtectionStatus();
      loadNotifications();
      updatePresence();

      const interval = setInterval(() => {
        loadOnlinePlayers();
        updatePresence();
        loadWorldEvents();
        loadNewsPosts();
        loadProtectionStatus();
        loadNotifications();
      }, 30000);

      const eventsChannel = supabase
        .channel('world_events_changes')
        .on(
          'postgres_changes',
          {
            event: 'INSERT',
            schema: 'public',
            table: 'world_events',
          },
          () => {
            loadWorldEvents();
          }
        )
        .subscribe();

      const newsChannel = supabase
        .channel('news_posts_changes')
        .on(
          'postgres_changes',
          {
            event: '*',
            schema: 'public',
            table: 'news_posts',
          },
          () => {
            loadNewsPosts();
          }
        )
        .subscribe();

      return () => {
        clearInterval(interval);
        supabase.removeChannel(eventsChannel);
        supabase.removeChannel(newsChannel);
      };
    }
  }, [player?.id]);

  const loadWorldEvents = async () => {
    try {
      const { data, error } = await supabase.rpc('get_world_events');
      if (error) throw error;
      setWorldEvents(data || []);
    } catch (error) {
      console.error('Error loading world events:', error);
    }
  };

  const updatePresence = async () => {
    if (!player) return;

    try {
      await supabase.rpc('update_player_presence', {
        p_player_id: player.id,
      });
    } catch (error) {
      console.error('Failed to update presence:', error);
    }
  };

  const loadOnlinePlayers = async () => {
    try {
      const { data, error } = await supabase.rpc('get_online_players');
      if (error) throw error;
      setOnlinePlayers(data || []);
    } catch (error) {
      console.error('Failed to load online players:', error);
    }
  };

  const loadNewsPosts = async () => {
    try {
      const { data, error } = await supabase.rpc('get_latest_news', { p_limit: 5 });
      if (error) throw error;
      setNewsPosts(data || []);
    } catch (error) {
      console.error('Failed to load news posts:', error);
    }
  };

  const loadProtectionStatus = async () => {
    if (!player) return;
    try {
      const { data, error } = await supabase.rpc('get_protection_status', {
        player_user_id: player.id
      });
      if (error) throw error;
      if (data && data.length > 0) {
        setProtectionStatus(data[0]);
      }
    } catch (error) {
      console.error('Failed to load protection status:', error);
    }
  };

  const loadNotifications = async () => {
    if (!player) return;
    try {
      const { data, error } = await supabase.rpc('get_player_notifications', {
        p_player_id: player.id
      });
      if (error) throw error;
      setNotifications(data || []);
    } catch (error) {
      console.error('Failed to load notifications:', error);
    }
  };

  const dismissNotification = async (notificationId: string) => {
    if (!player) return;
    try {
      const { error } = await supabase.rpc('dismiss_notification', {
        p_player_id: player.id,
        p_notification_id: notificationId
      });
      if (error) throw error;
      await loadNotifications();
    } catch (error) {
      console.error('Failed to dismiss notification:', error);
    }
  };

  const handleWarResponse = async (notificationId: string, warId: string, accept: boolean) => {
    if (!player) return;
    setLoading(true);
    try {
      const { data, error } = await supabase.rpc('clan_respond_to_war', {
        p_player_id: player.id,
        p_war_id: warId,
        p_accept: accept
      });
      if (error) throw error;
      if (data?.success) {
        await dismissNotification(notificationId);
        await refreshPlayer();
      }
    } catch (error: any) {
      setResultText(`> ERROR: ${error.message}`);
    } finally {
      setLoading(false);
    }
  };

  const handleClanInviteResponse = async (notificationId: string, clanId: string, accept: boolean) => {
    if (!player) return;
    setLoading(true);
    try {
      const rpcFunction = accept ? 'clan_accept_invite' : 'clan_decline_invite';
      const { data, error } = await supabase.rpc(rpcFunction, {
        p_player_id: player.id,
        p_clan_id: clanId
      });
      if (error) throw error;
      if (data?.success) {
        await dismissNotification(notificationId);
        await refreshPlayer();
      }
    } catch (error: any) {
      setResultText(`> ERROR: ${error.message}`);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    if (protectionStatus?.is_protected && protectionStatus.protection_expires_at) {
      const updateTimer = () => {
        const now = new Date().getTime();
        const expiry = new Date(protectionStatus.protection_expires_at!).getTime();
        const diff = expiry - now;

        if (diff <= 0) {
          setTimeRemaining('Expired');
          loadProtectionStatus();
          return;
        }

        const hours = Math.floor(diff / (1000 * 60 * 60));
        const minutes = Math.floor((diff % (1000 * 60 * 60)) / (1000 * 60));
        const seconds = Math.floor((diff % (1000 * 60)) / 1000);

        setTimeRemaining(`${hours}h ${minutes}m ${seconds}s`);
      };

      updateTimer();
      const interval = setInterval(updateTimer, 1000);

      return () => clearInterval(interval);
    }
  }, [protectionStatus]);

  const performAction = async (rpcFunction: string, params: Record<string, any> = {}) => {
    if (!player) return;

    setLoading(true);
    setResultText('');

    try {
      const { data, error } = await supabase.rpc(rpcFunction, {
        p_player_id: player.id,
        ...params,
      });

      if (error) throw error;

      if (data && typeof data === 'object') {
        if (data.resultText || data.resulttext || data.message) {
          setResultText(data.resultText || data.resulttext || data.message);
        } else {
          setResultText('> Action completed!');
        }
        await refreshPlayer();
      } else {
        setResultText('> Action completed!');
        await refreshPlayer();
      }
    } catch (error: any) {
      setResultText(`> ERROR: ${error.message}`);
    } finally {
      setLoading(false);
    }
  };

  const handleGather = (resource: string) => {
    performAction('action_gather', { p_resource_type: resource });
    setShowGatherModal(false);
  };

  const handleTrain = (stat: string) => {
    performAction('action_train', { p_stat_type: stat });
    setShowTrainModal(false);
  };

  const searchUsernames = async (query: string) => {
    if (query.length < 2) {
      setUsernameSearchResults([]);
      return;
    }
    try {
      const { data, error } = await supabase.rpc('search_usernames', {
        search_query: query
      });
      if (error) throw error;
      setUsernameSearchResults(data?.map((row: any) => row.username) || []);
    } catch (error) {
      console.error('Failed to search usernames:', error);
      setUsernameSearchResults([]);
    }
  };

  const handleTransferGold = async () => {
    if (!player || !transferUsername || !transferAmount) return;

    const amount = parseInt(transferAmount);
    if (isNaN(amount) || amount < 100) {
      setResultText('> ERROR: Minimum transfer amount is 100 gold');
      return;
    }

    setLoading(true);
    setResultText('');

    try {
      const { data, error } = await supabase.rpc('action_transfer_gold', {
        target_username: transferUsername,
        amount: amount
      });

      if (error) throw error;

      if (data?.success) {
        setResultText(`> ${data.message}`);
        await refreshPlayer();
        setShowTransferModal(false);
        setTransferUsername('');
        setTransferAmount('');
        setUsernameSearchResults([]);
      } else {
        setResultText(`> ERROR: ${data?.message || 'Transfer failed'}`);
      }
    } catch (error: any) {
      setResultText(`> ERROR: ${error.message}`);
    } finally {
      setLoading(false);
    }
  };

  const formatTimestamp = (timestamp: string) => {
    const date = new Date(timestamp);
    const now = new Date();
    const diffMs = now.getTime() - date.getTime();
    const diffMins = Math.floor(diffMs / 60000);
    const diffHours = Math.floor(diffMins / 60);
    const diffDays = Math.floor(diffHours / 24);

    if (diffMins < 1) return 'Just now';
    if (diffMins < 60) return `${diffMins}m ago`;
    if (diffHours < 24) return `${diffHours}h ago`;
    if (diffDays < 7) return `${diffDays}d ago`;

    return date.toLocaleDateString('en-US', {
      month: 'short',
      day: 'numeric',
      year: date.getFullYear() !== now.getFullYear() ? 'numeric' : undefined
    });
  };

  const getEventIcon = (eventType: string) => {
    switch (eventType) {
      case 'player_incapacitated':
        return '⚔️';
      case 'player_killed':
        return '💀';
      case 'clan_created':
        return '🏛️';
      case 'clan_disbanded':
        return '💔';
      case 'clan_rally':
        return '📯';
      case 'age_start':
        return '🌅';
      case 'age_end':
        return '🌄';
      default:
        return '📜';
    }
  };

  if (!player) return null;

  return (
    <div className="min-h-screen transition-colors duration-300">
      <div className="max-w-[1600px] mx-auto">
        <div className="grid grid-cols-1 lg:grid-cols-12 gap-4">
          {/* Left Column - Stats & Actions */}
          <div className="lg:col-span-3 space-y-4">
            {/* Notifications Panel */}
            <div className={`hidden lg:block ${theme === 'dark' ? 'bg-zinc-950' : 'bg-white'} border-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} shadow-lg ${theme === 'dark' ? 'shadow-black/50' : 'shadow-gray-200'} transition-colors duration-300`}>
              <div className="bg-gradient-to-r from-yellow-600 to-yellow-500 border-b-2 border-yellow-600 px-3 py-2 flex items-center justify-between">
                <div className="flex items-center gap-2">
                  <Bell className="text-black w-4 h-4" />
                  <h3 className="text-black font-bold text-sm font-sans">NOTIFICATIONS {notifications.length > 0 && `(${notifications.length})`}</h3>
                </div>
              </div>
              <div className={`p-3 ${theme === 'dark' ? 'bg-zinc-900/50' : 'bg-gray-50'} transition-colors duration-300`}>
                {notifications.length === 0 ? (
                  <p className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-500'} text-xs text-center py-2 transition-colors duration-300`}>
                    No notifications at this time
                  </p>
                ) : (
                  <div className="space-y-2 max-h-[400px] overflow-y-auto custom-scrollbar">
                    {notifications.map((notification) => (
                      <div
                        key={notification.id}
                        className={`${theme === 'dark' ? 'bg-zinc-900/50' : 'bg-white'} border-2 ${
                          notification.type === 'clan_war_declared'
                            ? 'border-red-500/70'
                            : theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'
                        } p-2 transition-colors duration-300`}
                      >
                        <div className="flex justify-between items-start gap-2">
                          <div className="flex-1 min-w-0">
                            <h4 className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold text-xs mb-1 transition-colors duration-300`}>
                              {notification.title}
                            </h4>
                            <p className={`${theme === 'dark' ? 'text-gray-400' : 'text-gray-600'} text-xs mb-2 break-words transition-colors duration-300`}>
                              {notification.message}
                            </p>
                            {notification.action_type === 'war_respond' && (
                              <div className="flex gap-1 mt-2">
                                <button
                                  onClick={() => handleWarResponse(notification.id, notification.action_data.war_id, true)}
                                  disabled={loading}
                                  className="px-2 py-1 bg-green-900 hover:bg-green-800 text-yellow-500 border border-green-700 text-xs font-bold disabled:opacity-50 transition-colors"
                                >
                                  Accept
                                </button>
                                <button
                                  onClick={() => handleWarResponse(notification.id, notification.action_data.war_id, false)}
                                  disabled={loading}
                                  className="px-2 py-1 bg-red-900 hover:bg-red-800 text-yellow-500 border border-red-700 text-xs font-bold disabled:opacity-50 transition-colors"
                                >
                                  Decline
                                </button>
                              </div>
                            )}
                            {notification.action_type === 'clan_invite_respond' && (
                              <div className="flex gap-1 mt-2">
                                <button
                                  onClick={() => handleClanInviteResponse(notification.id, notification.action_data.clan_id, true)}
                                  disabled={loading}
                                  className="px-2 py-1 bg-green-900 hover:bg-green-800 text-yellow-500 border border-green-700 text-xs font-bold disabled:opacity-50 transition-colors"
                                >
                                  Accept
                                </button>
                                <button
                                  onClick={() => handleClanInviteResponse(notification.id, notification.action_data.clan_id, false)}
                                  disabled={loading}
                                  className="px-2 py-1 bg-red-900 hover:bg-red-800 text-yellow-500 border border-red-700 text-xs font-bold disabled:opacity-50 transition-colors"
                                >
                                  Decline
                                </button>
                              </div>
                            )}
                          </div>
                          <button
                            onClick={() => dismissNotification(notification.id)}
                            disabled={loading}
                            className={`flex-shrink-0 ${theme === 'dark' ? 'text-gray-600 hover:text-gray-400' : 'text-gray-700 hover:text-gray-500'} disabled:opacity-50 transition-colors duration-300`}
                            title="Dismiss"
                          >
                            <X className="w-3 h-3" />
                          </button>
                        </div>
                      </div>
                    ))}
                  </div>
                )}
              </div>
            </div>

            {/* Stats Panel */}
            <div className={`${theme === 'dark' ? 'bg-zinc-950' : 'bg-white'} border-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} shadow-lg ${theme === 'dark' ? 'shadow-black/50' : 'shadow-gray-200'} transition-colors duration-300`}>
              <div className="bg-gradient-to-r from-yellow-600 to-yellow-500 border-b-2 border-yellow-600 px-3 py-2">
                <h3 className="text-black font-bold text-sm font-sans">CHARACTER</h3>
              </div>
              <div className={`p-4 space-y-2 text-sm ${theme === 'dark' ? 'bg-zinc-900/50' : 'bg-gray-50'} transition-colors duration-300`}>
                <div className="flex justify-between">
                  <span className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>Faction:</span>
                  <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold transition-colors duration-300`}>{player.faction}</span>
                </div>
                <div className="flex justify-between">
                  <span className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>Health:</span>
                  <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold transition-colors duration-300`}>{player.health} / {player.max_health}</span>
                </div>
                <div className="flex justify-between">
                  <span className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>Attack:</span>
                  <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold transition-colors duration-300`}>{player.attack}</span>
                </div>
                <div className="flex justify-between">
                  <span className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>Defense:</span>
                  <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold transition-colors duration-300`}>{player.defense}</span>
                </div>
                <div className="flex justify-between">
                  <span className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>XP:</span>
                  <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold transition-colors duration-300`}>{player.xp}</span>
                </div>
                <hr className={`${theme === 'dark' ? 'border-yellow-900/30' : 'border-yellow-500/30'} my-2 transition-colors duration-300`} />
                <div className="flex justify-between group relative">
                  <span className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>Food:</span>
                  <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold transition-colors duration-300`}>{player.food}</span>
                  <div className={`absolute left-0 bottom-full mb-1 hidden group-hover:block ${theme === 'dark' ? 'bg-black' : 'bg-white'} border ${theme === 'dark' ? 'border-yellow-600' : 'border-yellow-500'} px-2 py-1 text-xs ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} whitespace-nowrap z-10 transition-colors duration-300`}>
                    Required for actions and daily upkeep
                  </div>
                </div>
                <div className="flex justify-between group relative">
                  <span className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>Wood:</span>
                  <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold transition-colors duration-300`}>{player.wood}</span>
                  <div className={`absolute left-0 bottom-full mb-1 hidden group-hover:block ${theme === 'dark' ? 'bg-black' : 'bg-white'} border ${theme === 'dark' ? 'border-yellow-600' : 'border-yellow-500'} px-2 py-1 text-xs ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} whitespace-nowrap z-10 transition-colors duration-300`}>
                    Used to upgrade Halls for more health
                  </div>
                </div>
                <div className="flex justify-between group relative">
                  <span className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>Stone:</span>
                  <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold transition-colors duration-300`}>{player.stone}</span>
                  <div className={`absolute left-0 bottom-full mb-1 hidden group-hover:block ${theme === 'dark' ? 'bg-black' : 'bg-white'} border ${theme === 'dark' ? 'border-yellow-600' : 'border-yellow-500'} px-2 py-1 text-xs ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} whitespace-nowrap z-10 transition-colors duration-300`}>
                    Used to upgrade Walls for PvP defense
                  </div>
                </div>
              </div>
            </div>

            {/* New Player Protection Badge */}
            {protectionStatus?.is_protected && (
              <div className={`bg-gradient-to-br from-blue-900/40 to-blue-800/20 border-2 border-blue-500/50 shadow-lg shadow-blue-500/20 transition-colors duration-300`}>
                <div className="bg-gradient-to-r from-blue-600 to-blue-500 border-b-2 border-blue-600 px-3 py-2">
                  <div className="flex items-center gap-2">
                    <Shield className="w-4 h-4 text-white" />
                    <h3 className="text-white font-bold text-sm font-sans">NEW PLAYER PROTECTION</h3>
                  </div>
                </div>
                <div className={`p-4 space-y-3 ${theme === 'dark' ? 'bg-zinc-900/50' : 'bg-blue-50'} transition-colors duration-300`}>
                  <div className="text-blue-400 text-sm font-medium">
                    You are protected from full PvP damage.
                  </div>
                  <div className={`text-xs ${theme === 'dark' ? 'text-gray-400' : 'text-gray-600'} space-y-1 transition-colors duration-300`}>
                    <p>• Cannot attack other players</p>
                    <p>• If attacked, losses reduced by 80%</p>
                    <p>• Attacker gains reduced by 80%</p>
                  </div>
                  <div className="border-t border-blue-900/50 pt-3 mt-3">
                    <div className={`text-xs ${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} mb-1 transition-colors duration-300`}>Protection ends after:</div>
                    <div className={`text-xs ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`}>
                      • 72 hours from account creation
                    </div>
                  </div>
                  {timeRemaining && (
                    <div className="border-t border-blue-900/50 pt-3 mt-3">
                      <div className={`text-xs ${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} mb-1 transition-colors duration-300`}>Time remaining:</div>
                      <div className="text-lg font-bold text-blue-400 font-mono">
                        {timeRemaining}
                      </div>
                    </div>
                  )}
                </div>
              </div>
            )}

            {/* Actions Panel */}
            <div className={`${theme === 'dark' ? 'bg-zinc-950' : 'bg-white'} border-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} shadow-lg ${theme === 'dark' ? 'shadow-black/50' : 'shadow-gray-200'} transition-colors duration-300`}>
              <div className="bg-gradient-to-r from-yellow-600 to-yellow-500 border-b-2 border-yellow-600 px-3 py-2">
                <h3 className="text-black font-bold text-sm font-sans">ACTIONS</h3>
              </div>
              <div className={`p-3 space-y-2 ${theme === 'dark' ? 'bg-zinc-900/50' : 'bg-gray-50'} transition-colors duration-300`}>
                <button
                  onClick={() => performAction('action_work')}
                  disabled={loading}
                  className={`w-full ${theme === 'dark' ? 'bg-zinc-900 hover:bg-yellow-600/10' : 'bg-white hover:bg-yellow-50'} text-left px-3 py-2 border-2 ${theme === 'dark' ? 'border-yellow-600/50 hover:border-yellow-500' : 'border-yellow-500/50 hover:border-yellow-500'} text-sm ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-medium disabled:opacity-50 transition-all duration-300`}
                >
                  [Work] Earn Gold (1 turn)
                </button>
                <button
                  onClick={() => setShowGatherModal(true)}
                  disabled={loading}
                  className={`w-full ${theme === 'dark' ? 'bg-zinc-900 hover:bg-yellow-600/10' : 'bg-white hover:bg-yellow-50'} text-left px-3 py-2 border-2 ${theme === 'dark' ? 'border-yellow-600/50 hover:border-yellow-500' : 'border-yellow-500/50 hover:border-yellow-500'} text-sm ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-medium disabled:opacity-50 transition-all duration-300`}
                >
                  [Gather] Resources (1 turn)
                </button>
                <button
                  onClick={() => setShowTrainModal(true)}
                  disabled={loading}
                  className={`w-full ${theme === 'dark' ? 'bg-zinc-900 hover:bg-yellow-600/10' : 'bg-white hover:bg-yellow-50'} text-left px-3 py-2 border-2 ${theme === 'dark' ? 'border-yellow-600/50 hover:border-yellow-500' : 'border-yellow-500/50 hover:border-yellow-500'} text-sm ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-medium disabled:opacity-50 transition-all duration-300`}
                >
                  [Train] Stats (3 turns + 1 food + gold*)
                </button>
                <button
                  onClick={() => performAction('action_heal')}
                  disabled={loading}
                  className={`w-full ${theme === 'dark' ? 'bg-zinc-900 hover:bg-yellow-600/10' : 'bg-white hover:bg-yellow-50'} text-left px-3 py-2 border-2 ${theme === 'dark' ? 'border-yellow-600/50 hover:border-yellow-500' : 'border-yellow-500/50 hover:border-yellow-500'} text-sm ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-medium disabled:opacity-50 transition-all duration-300`}
                >
                  [Heal] Restore HP (2 turns + 6 food)
                </button>
                <button
                  onClick={() => setShowTransferModal(true)}
                  disabled={loading}
                  className={`w-full ${theme === 'dark' ? 'bg-zinc-900 hover:bg-yellow-600/10' : 'bg-white hover:bg-yellow-50'} text-left px-3 py-2 border-2 ${theme === 'dark' ? 'border-yellow-600/50 hover:border-yellow-500' : 'border-yellow-500/50 hover:border-yellow-500'} text-sm ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-medium disabled:opacity-50 transition-all duration-300`}
                >
                  [Transfer] Send Gold (3% fee)
                </button>
              </div>
            </div>

            {/* Quick Info */}
            <div className={`${theme === 'dark' ? 'bg-zinc-950' : 'bg-white'} border-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} shadow-lg ${theme === 'dark' ? 'shadow-black/50' : 'shadow-gray-200'} transition-colors duration-300`}>
              <div className="bg-gradient-to-r from-yellow-600 to-yellow-500 border-b-2 border-yellow-600 px-3 py-2">
                <h3 className="text-black font-bold text-sm font-sans">INFO</h3>
              </div>
              <div className={`p-3 text-xs ${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} space-y-1 ${theme === 'dark' ? 'bg-zinc-900/50' : 'bg-gray-50'} transition-colors duration-300`}>
                <p>• Turns: +1 every 12 min (cap: {player?.faction === 'Hermes' ? '90' : '80'})</p>
                <p>• Health: +{player?.faction === 'Hermes' ? '1.5' : '1'} per hour (passive)</p>
                <p>• Heal: 8-14 HP + {player?.level || 1} (your level)</p>
                <p>• Train: Costs scale with level & stats</p>
                <p>• Quest failures cost 1-3 health</p>
              </div>
            </div>
          </div>

          {/* Middle Column - Result Feed & Action Log */}
          <div className="lg:col-span-6 space-y-4">
            {/* Current Result */}
            {resultText && (
              <div className={`bg-gradient-to-br from-yellow-900/20 to-yellow-800/10 border-2 ${theme === 'dark' ? 'border-yellow-600/50' : 'border-yellow-500/50'} shadow-lg shadow-yellow-500/10 transition-colors duration-300`}>
                <div className="bg-gradient-to-r from-yellow-600 to-yellow-500 border-b-2 border-yellow-600 px-3 py-2">
                  <h3 className="text-black font-bold text-sm font-sans">RESULT</h3>
                </div>
                <div className={`p-4 ${theme === 'dark' ? 'bg-zinc-900/30' : 'bg-white/50'} transition-colors duration-300`}>
                  <pre className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} text-sm whitespace-pre-wrap leading-relaxed transition-colors duration-300`}>
{resultText.replace(/\\n/g, '\n')}
                  </pre>
                </div>
              </div>
            )}

            {/* World Events Feed */}
            <div className={`${theme === 'dark' ? 'bg-zinc-950' : 'bg-white'} border-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} shadow-lg ${theme === 'dark' ? 'shadow-black/50' : 'shadow-gray-200'} transition-colors duration-300`}>
              <div className="bg-gradient-to-r from-yellow-600 to-yellow-500 border-b-2 border-yellow-600 px-3 py-2">
                <h3 className="text-black font-bold text-sm font-sans">WORLD EVENTS</h3>
              </div>
              <div className={`p-3 space-y-2 max-h-[600px] overflow-y-auto ${theme === 'dark' ? 'bg-zinc-900/50' : 'bg-gray-50'} custom-scrollbar transition-colors duration-300`}>
                {worldEvents.length === 0 ? (
                  <div className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-500'} text-sm p-4 text-center transition-colors duration-300`}>
                    No world events recorded yet.
                  </div>
                ) : (
                  worldEvents.map((event) => (
                    <div
                      key={event.id}
                      className={`${theme === 'dark' ? 'bg-zinc-900/50' : 'bg-white'} border-2 ${theme === 'dark' ? 'border-yellow-600/30 hover:border-yellow-500/50' : 'border-yellow-500/40 hover:border-yellow-500/60'} p-3 transition-colors duration-300`}
                    >
                      <div className="flex items-start gap-2">
                        <div className="text-xl flex-shrink-0 mt-0.5">
                          {getEventIcon(event.event_type)}
                        </div>
                        <div className="flex-1 min-w-0">
                          <p className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} text-xs leading-relaxed break-words transition-colors duration-300`}>
                            {event.public_text}
                          </p>
                          <div className={`flex items-center gap-2 mt-1.5 text-xs ${theme === 'dark' ? 'text-gray-600' : 'text-gray-500'} transition-colors duration-300`}>
                            <Clock size={10} />
                            <span className="font-mono text-xs">
                              {formatTimestamp(event.created_at)}
                            </span>
                          </div>
                        </div>
                      </div>
                    </div>
                  ))
                )}
              </div>
            </div>

            {/* Latest News */}
            <div className={`${theme === 'dark' ? 'bg-zinc-950' : 'bg-white'} border-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} shadow-lg ${theme === 'dark' ? 'shadow-black/50' : 'shadow-gray-200'} transition-colors duration-300`}>
              <div className="bg-gradient-to-r from-yellow-600 to-yellow-500 border-b-2 border-yellow-600 px-3 py-2">
                <h3 className="text-black font-bold text-sm font-sans">LATEST NEWS</h3>
              </div>
              <div className={`p-3 space-y-2 ${theme === 'dark' ? 'bg-zinc-900/50' : 'bg-gray-50'} transition-colors duration-300`}>
                {newsPosts.length === 0 ? (
                  <div className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-500'} text-sm p-4 text-center transition-colors duration-300`}>
                    No news posts yet.
                  </div>
                ) : (
                  newsPosts.map((post) => {
                    const isExpanded = expandedNews.has(post.id);
                    return (
                      <div
                        key={post.id}
                        className={`${theme === 'dark' ? 'bg-zinc-900/50' : 'bg-white'} border-2 ${theme === 'dark' ? 'border-yellow-600/30 hover:border-yellow-500/50' : 'border-yellow-500/40 hover:border-yellow-500/60'} p-3 transition-colors duration-300 cursor-pointer`}
                        onClick={() => {
                          const newExpanded = new Set(expandedNews);
                          if (isExpanded) {
                            newExpanded.delete(post.id);
                          } else {
                            newExpanded.add(post.id);
                          }
                          setExpandedNews(newExpanded);
                        }}
                      >
                        <div className="flex items-start justify-between gap-2 mb-2">
                          <h4 className={`${theme === 'dark' ? 'text-yellow-400' : 'text-gray-900'} font-bold text-sm transition-colors duration-300`}>
                            {post.is_pinned && '📌 '}{post.title}
                          </h4>
                          <div className={`flex items-center gap-1 text-xs ${theme === 'dark' ? 'text-gray-600' : 'text-gray-500'} flex-shrink-0 transition-colors duration-300`}>
                            <Clock size={10} />
                            <span className="font-mono">
                              {formatTimestamp(post.created_at)}
                            </span>
                          </div>
                        </div>
                        <p className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} text-xs leading-relaxed break-words whitespace-pre-wrap ${!isExpanded ? 'line-clamp-3' : ''} transition-colors duration-300`}>
                          {post.content}
                        </p>
                        {!isExpanded && post.content.split('\n').length > 3 && (
                          <button className={`${theme === 'dark' ? 'text-yellow-600 hover:text-yellow-400' : 'text-gray-900 hover:text-gray-700'} text-xs mt-1 transition-colors duration-300`}>
                            Read more...
                          </button>
                        )}
                        {post.created_by_username && (
                          <div className={`mt-2 pt-2 border-t ${theme === 'dark' ? 'border-yellow-900/30' : 'border-yellow-500/30'} transition-colors duration-300`}>
                            <span className={`text-xs ${theme === 'dark' ? 'text-gray-600' : 'text-gray-500'} transition-colors duration-300`}>
                              Posted by{' '}
                              <span className={`${theme === 'dark' ? 'text-yellow-600' : 'text-gray-900'} transition-colors duration-300`}>{post.created_by_username}</span>
                            </span>
                          </div>
                        )}
                      </div>
                    );
                  })
                )}
              </div>
            </div>
          </div>

          {/* Right Column - Global Chat, Who's Online & Donor Info */}
          <div className="lg:col-span-3 space-y-4">
            {/* Global Chat */}
            <GlobalChat />

            {/* Who's Online */}
            <div className={`${theme === 'dark' ? 'bg-zinc-950' : 'bg-white'} border-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} shadow-lg ${theme === 'dark' ? 'shadow-black/50' : 'shadow-gray-200'} transition-colors duration-300`}>
              <div className="bg-gradient-to-r from-yellow-600 to-yellow-500 border-b-2 border-yellow-600 px-3 py-2 flex items-center justify-between">
                <div className="flex items-center gap-2">
                  <Users className="text-black" size={16} />
                  <h3 className="text-black font-bold text-sm font-sans">WHO'S ONLINE</h3>
                </div>
              </div>
              <div className={`p-3 space-y-1 max-h-[400px] overflow-y-auto ${theme === 'dark' ? 'bg-zinc-900/50' : 'bg-gray-50'} transition-colors duration-300`}>
                {onlinePlayers.length === 0 ? (
                  <div className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-500'} text-center py-8 text-xs transition-colors duration-300`}>
                    Loading...
                  </div>
                ) : (
                  <>
                    {onlinePlayers.map((p) => (
                      <div
                        key={p.player_id}
                        className="px-2 py-1.5 text-xs flex items-center justify-between gap-2"
                      >
                        <UsernameDisplay
                          username={p.username + (p.player_id === player?.id ? ' (You)' : '')}
                          donorTier={p.donor_tier}
                          emblemSize="small"
                          playerId={p.player_id}
                        />
                        {p.clan_name && (
                          <span className={`${theme === 'dark' ? 'text-yellow-600' : 'text-gray-900'} text-[10px] px-1.5 py-0.5 ${theme === 'dark' ? 'bg-yellow-900/20 border-yellow-900/30' : 'bg-yellow-100 border-yellow-300'} border rounded shrink-0 transition-colors duration-300`}>
                            [{p.clan_name}]
                          </span>
                        )}
                      </div>
                    ))}
                    <div className={`pt-2 mt-2 border-t ${theme === 'dark' ? 'border-yellow-900/30' : 'border-yellow-500/30'} transition-colors duration-300`}>
                      <div className={`text-center text-xs ${theme === 'dark' ? 'text-gray-600' : 'text-gray-500'} transition-colors duration-300`}>
                        {onlinePlayers.length} online
                      </div>
                    </div>
                  </>
                )}
              </div>
            </div>

            {/* Donor Information */}
            <div className={`${theme === 'dark' ? 'bg-zinc-950' : 'bg-white'} border-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} shadow-lg ${theme === 'dark' ? 'shadow-black/50' : 'shadow-gray-200'} transition-colors duration-300`}>
              <div className="bg-gradient-to-r from-yellow-600 to-yellow-500 border-b-2 border-yellow-600 px-3 py-2 flex items-center justify-between">
                <div className="flex items-center gap-2">
                  <Award className="text-black" size={16} />
                  <h3 className="text-black font-bold text-sm font-sans">SUPPORT THE GAME</h3>
                </div>
              </div>
              <div className={`p-3 ${theme === 'dark' ? 'bg-zinc-900/50' : 'bg-gray-50'} space-y-3 transition-colors duration-300`}>
                <p className={`text-xs ${theme === 'dark' ? 'text-gray-400' : 'text-gray-600'} leading-relaxed transition-colors duration-300`}>
                  Help keep the servers running and get a special donor emblem displayed next to your name!
                </p>

                <div className="space-y-2">
                  <p className={`text-xs font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`}>Donor Tiers:</p>
                  <div className="space-y-1.5">
                    <div className="flex items-center gap-2 text-xs">
                      <div className="w-3 h-3 rounded-full bg-green-500 flex-shrink-0"></div>
                      <span className={`${theme === 'dark' ? 'text-gray-400' : 'text-gray-600'} transition-colors duration-300`}>Green - $5+</span>
                    </div>
                    <div className="flex items-center gap-2 text-xs">
                      <div className="w-3 h-3 rounded-full bg-orange-500 flex-shrink-0"></div>
                      <span className={`${theme === 'dark' ? 'text-gray-400' : 'text-gray-600'} transition-colors duration-300`}>Orange - $25+</span>
                    </div>
                    <div className="flex items-center gap-2 text-xs">
                      <div className="w-3 h-3 rounded-full bg-red-500 flex-shrink-0"></div>
                      <span className={`${theme === 'dark' ? 'text-gray-400' : 'text-gray-600'} transition-colors duration-300`}>Red - $50+</span>
                    </div>
                    <div className="flex items-center gap-2 text-xs">
                      <div className="w-3 h-3 rounded-full bg-purple-500 flex-shrink-0"></div>
                      <span className={`${theme === 'dark' ? 'text-gray-400' : 'text-gray-600'} transition-colors duration-300`}>Purple - $100+</span>
                    </div>
                  </div>
                </div>

                <div className={`${theme === 'dark' ? 'bg-zinc-800 border-yellow-600/30' : 'bg-white border-yellow-500/30'} border p-2 rounded transition-colors duration-300`}>
                  <p className={`text-xs font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mb-1 transition-colors duration-300`}>Bitcoin Address:</p>
                  <code className={`block ${theme === 'dark' ? 'bg-zinc-900 text-yellow-400' : 'bg-gray-100 text-yellow-600'} p-2 rounded text-[10px] font-mono break-all leading-tight transition-colors duration-300`}>
                    bc1qjr8uqx3jfu2lpj0x69jp8rsvuw04zvdau6epf5
                  </code>
                </div>

                <p className={`text-[10px] ${theme === 'dark' ? 'text-gray-500' : 'text-gray-600'} leading-relaxed transition-colors duration-300`}>
                  After donating, contact an admin with your transaction ID to receive your donor emblem.
                </p>
              </div>
            </div>
          </div>
        </div>
      </div>

      {/* Train Modal */}
      {showTrainModal && (
        <div className="fixed inset-0 bg-black/80 flex items-center justify-center z-50 p-4 transition-colors duration-300" onClick={() => setShowTrainModal(false)}>
          <div className={`${theme === 'dark' ? 'bg-zinc-950' : 'bg-white'} border-4 ${theme === 'dark' ? 'border-yellow-600' : 'border-yellow-500'} max-w-md w-full transition-colors duration-300`} onClick={(e) => e.stopPropagation()}>
            <div className="bg-yellow-500 border-b-4 border-yellow-600 px-4 py-3">
              <h3 className="text-black font-bold text-lg">Train Stats</h3>
            </div>
            <div className="p-6 space-y-4">
              <div className={`${theme === 'dark' ? 'bg-zinc-900 border-yellow-600/30' : 'bg-gray-50 border-yellow-500/30'} border-2 p-3 mb-4 transition-colors duration-300`}>
                <p className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} text-xs mb-2 transition-colors duration-300`}>
                  <strong>Cost per training:</strong> 3 turns + 1 food + gold
                </p>
                <p className={`${theme === 'dark' ? 'text-gray-400' : 'text-gray-600'} text-xs leading-relaxed transition-colors duration-300`}>
                  Gold cost scales with your level AND current stat value:
                </p>
                <p className={`${theme === 'dark' ? 'text-yellow-400' : 'text-gray-900'} text-xs font-mono mt-1 transition-colors duration-300`}>
                  25 + (5 × level) + (2 × stat)
                </p>
                <p className={`text-[10px] mt-2 italic ${theme === 'dark' ? 'text-gray-500' : 'text-gray-600'} transition-colors duration-300`}>
                  Higher stats = higher cost. No cap!
                </p>
              </div>
              <p className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} text-sm transition-colors duration-300`}>
                Choose which stat to train:
              </p>
              <button
                onClick={() => handleTrain('attack')}
                disabled={loading}
                className="w-full px-4 py-3 bg-red-900 hover:bg-red-800 text-yellow-500 border-2 border-red-700 hover:border-red-600 font-bold transition-all duration-300 disabled:opacity-50"
              >
                <div className="flex items-center justify-between">
                  <span>Train Attack (+1 Attack)</span>
                  <span className="text-yellow-400 text-sm">{25 + (5 * player.level) + (2 * player.attack)} gold</span>
                </div>
              </button>
              <button
                onClick={() => handleTrain('defense')}
                disabled={loading}
                className="w-full px-4 py-3 bg-blue-900 hover:bg-blue-800 text-yellow-500 border-2 border-blue-700 hover:border-blue-600 font-bold transition-all duration-300 disabled:opacity-50"
              >
                <div className="flex items-center justify-between">
                  <span>Train Defense (+1 Defense)</span>
                  <span className="text-yellow-400 text-sm">{25 + (5 * player.level) + (2 * player.defense)} gold</span>
                </div>
              </button>
              <button
                onClick={() => setShowTrainModal(false)}
                className={`w-full px-4 py-2 ${theme === 'dark' ? 'bg-zinc-800 hover:bg-zinc-700 text-gray-400 border-zinc-700 hover:border-zinc-600' : 'bg-gray-200 hover:bg-gray-300 text-gray-700 border-gray-400 hover:border-gray-500'} border-2 font-bold transition-all duration-300`}
              >
                Cancel
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Gather Modal */}
      {showGatherModal && (
        <div className="fixed inset-0 bg-black/80 flex items-center justify-center z-50 p-4 transition-colors duration-300" onClick={() => setShowGatherModal(false)}>
          <div className={`${theme === 'dark' ? 'bg-zinc-950' : 'bg-white'} border-4 ${theme === 'dark' ? 'border-yellow-600' : 'border-yellow-500'} max-w-md w-full transition-colors duration-300`} onClick={(e) => e.stopPropagation()}>
            <div className="bg-yellow-500 border-b-4 border-yellow-600 px-4 py-3">
              <h3 className="text-black font-bold text-lg">Gather Resources</h3>
            </div>
            <div className="p-6 space-y-4">
              <p className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} text-sm mb-4 transition-colors duration-300`}>
                Choose which resource to gather. Cost: 1 turn
              </p>
              <button
                onClick={() => handleGather('food')}
                disabled={loading}
                className="w-full px-4 py-3 bg-green-900 hover:bg-green-800 text-yellow-500 border-2 border-green-700 hover:border-green-600 font-bold transition-all duration-300 disabled:opacity-50"
              >
                Gather Food
              </button>
              <button
                onClick={() => handleGather('wood')}
                disabled={loading}
                className="w-full px-4 py-3 bg-amber-900 hover:bg-amber-800 text-yellow-500 border-2 border-amber-700 hover:border-amber-600 font-bold transition-all duration-300 disabled:opacity-50"
              >
                Gather Wood
              </button>
              <button
                onClick={() => handleGather('stone')}
                disabled={loading}
                className="w-full px-4 py-3 bg-gray-800 hover:bg-gray-700 text-yellow-500 border-2 border-gray-700 hover:border-gray-600 font-bold transition-all duration-300 disabled:opacity-50"
              >
                Gather Stone
              </button>
              <button
                onClick={() => setShowGatherModal(false)}
                className={`w-full px-4 py-2 ${theme === 'dark' ? 'bg-zinc-800 hover:bg-zinc-700 text-gray-400 border-zinc-700 hover:border-zinc-600' : 'bg-gray-200 hover:bg-gray-300 text-gray-700 border-gray-400 hover:border-gray-500'} border-2 font-bold transition-all duration-300`}
              >
                Cancel
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Transfer Gold Modal */}
      {showTransferModal && (
        <div className="fixed inset-0 bg-black/80 flex items-center justify-center z-50 p-4 transition-colors duration-300" onClick={() => {
          setShowTransferModal(false);
          setTransferUsername('');
          setTransferAmount('');
          setUsernameSearchResults([]);
        }}>
          <div className={`${theme === 'dark' ? 'bg-zinc-950' : 'bg-white'} border-4 ${theme === 'dark' ? 'border-yellow-600' : 'border-yellow-500'} max-w-md w-full transition-colors duration-300`} onClick={(e) => e.stopPropagation()}>
            <div className="bg-yellow-500 border-b-4 border-yellow-600 px-4 py-3">
              <h3 className="text-black font-bold text-lg">Transfer Gold</h3>
            </div>
            <div className="p-6 space-y-4">
              <div className={`${theme === 'dark' ? 'bg-zinc-900 border-yellow-600/30' : 'bg-gray-50 border-yellow-500/30'} border-2 p-3 mb-4 transition-colors duration-300`}>
                <p className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} text-xs mb-2 transition-colors duration-300`}>
                  <strong>Transfer fee:</strong> 3% (minimum 3 gold)
                </p>
                <p className={`${theme === 'dark' ? 'text-gray-400' : 'text-gray-600'} text-xs leading-relaxed transition-colors duration-300`}>
                  Minimum transfer: 100 gold
                </p>
                <p className={`text-[10px] mt-2 italic ${theme === 'dark' ? 'text-gray-500' : 'text-gray-600'} transition-colors duration-300`}>
                  You pay the fee. The recipient gets the rest.
                </p>
              </div>

              <div className="space-y-2">
                <label className={`block ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} text-sm font-bold mb-1 transition-colors duration-300`}>
                  Recipient Username
                </label>
                <div className="relative">
                  <input
                    type="text"
                    value={transferUsername}
                    onChange={(e) => {
                      setTransferUsername(e.target.value);
                      searchUsernames(e.target.value);
                    }}
                    placeholder="Start typing username..."
                    className={`w-full px-3 py-2 ${theme === 'dark' ? 'bg-zinc-900 border-yellow-600/50 text-yellow-500 placeholder-gray-600' : 'bg-white border-yellow-500/50 text-gray-900 placeholder-gray-400'} border-2 focus:outline-none focus:border-yellow-500 transition-colors duration-300`}
                    disabled={loading}
                  />
                  {usernameSearchResults.length > 0 && (
                    <div className={`absolute w-full mt-1 ${theme === 'dark' ? 'bg-zinc-900 border-yellow-600/50' : 'bg-white border-yellow-500/50'} border-2 max-h-40 overflow-y-auto z-10 transition-colors duration-300`}>
                      {usernameSearchResults.map((username) => (
                        <button
                          key={username}
                          type="button"
                          onClick={() => {
                            setTransferUsername(username);
                            setUsernameSearchResults([]);
                          }}
                          className={`w-full text-left px-3 py-2 ${theme === 'dark' ? 'hover:bg-yellow-600/10 text-yellow-500' : 'hover:bg-yellow-50 text-gray-900'} transition-colors duration-300`}
                        >
                          {username}
                        </button>
                      ))}
                    </div>
                  )}
                </div>
              </div>

              <div className="space-y-2">
                <label className={`block ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} text-sm font-bold mb-1 transition-colors duration-300`}>
                  Amount (min 100)
                </label>
                <input
                  type="number"
                  value={transferAmount}
                  onChange={(e) => setTransferAmount(e.target.value)}
                  placeholder="100"
                  min="100"
                  className={`w-full px-3 py-2 ${theme === 'dark' ? 'bg-zinc-900 border-yellow-600/50 text-yellow-500 placeholder-gray-600' : 'bg-white border-yellow-500/50 text-gray-900 placeholder-gray-400'} border-2 focus:outline-none focus:border-yellow-500 transition-colors duration-300`}
                  disabled={loading}
                />
                {transferAmount && parseInt(transferAmount) >= 100 && (
                  <p className={`text-xs ${theme === 'dark' ? 'text-gray-400' : 'text-gray-600'} transition-colors duration-300`}>
                    Fee: {Math.max(Math.floor(parseInt(transferAmount) * 0.03), 3)} gold |
                    Recipient gets: {parseInt(transferAmount) - Math.max(Math.floor(parseInt(transferAmount) * 0.03), 3)} gold
                  </p>
                )}
              </div>

              <button
                onClick={handleTransferGold}
                disabled={loading || !transferUsername || !transferAmount || parseInt(transferAmount) < 100}
                className="w-full px-4 py-3 bg-yellow-800 hover:bg-yellow-700 text-yellow-500 border-2 border-yellow-700 hover:border-yellow-600 font-bold transition-all duration-300 disabled:opacity-50"
              >
                {loading ? 'Transferring...' : 'Transfer Gold'}
              </button>

              <button
                onClick={() => {
                  setShowTransferModal(false);
                  setTransferUsername('');
                  setTransferAmount('');
                  setUsernameSearchResults([]);
                }}
                className={`w-full px-4 py-2 ${theme === 'dark' ? 'bg-zinc-800 hover:bg-zinc-700 text-gray-400 border-zinc-700 hover:border-zinc-600' : 'bg-gray-200 hover:bg-gray-300 text-gray-700 border-gray-400 hover:border-gray-500'} border-2 font-bold transition-all duration-300`}
              >
                Cancel
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
