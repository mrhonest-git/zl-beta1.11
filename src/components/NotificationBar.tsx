import { useState, useEffect } from 'react';
import { useAuth } from '../contexts/AuthContext';
import { useTheme } from '../contexts/ThemeContext';
import { supabase } from '../lib/supabase';
import { X, Bell } from 'lucide-react';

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

export default function NotificationBar() {
  const { player, refreshPlayer } = useAuth();
  const { theme } = useTheme();
  const [notifications, setNotifications] = useState<Notification[]>([]);
  const [loading, setLoading] = useState(false);
  const [showAll, setShowAll] = useState(false);

  useEffect(() => {
    if (player) {
      loadNotifications();
      const interval = setInterval(loadNotifications, 30000);
      return () => clearInterval(interval);
    }
  }, [player?.id]);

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
      alert(error.message);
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
      alert(error.message);
    } finally {
      setLoading(false);
    }
  };

  const renderNotificationAction = (notification: Notification) => {
    switch (notification.action_type) {
      case 'war_respond':
        return (
          <div className="flex gap-2 mt-2">
            <button
              onClick={() => handleWarResponse(notification.id, notification.action_data.war_id, true)}
              disabled={loading}
              className="px-3 py-1 bg-green-900 hover:bg-green-800 text-yellow-500 border border-green-700 text-xs font-bold disabled:opacity-50 transition-colors"
            >
              Accept War
            </button>
            <button
              onClick={() => handleWarResponse(notification.id, notification.action_data.war_id, false)}
              disabled={loading}
              className="px-3 py-1 bg-red-900 hover:bg-red-800 text-yellow-500 border border-red-700 text-xs font-bold disabled:opacity-50 transition-colors"
            >
              Decline
            </button>
          </div>
        );

      case 'clan_invite_respond':
        return (
          <div className="flex gap-2 mt-2">
            <button
              onClick={() => handleClanInviteResponse(notification.id, notification.action_data.clan_id, true)}
              disabled={loading}
              className="px-3 py-1 bg-green-900 hover:bg-green-800 text-yellow-500 border border-green-700 text-xs font-bold disabled:opacity-50 transition-colors"
            >
              Accept
            </button>
            <button
              onClick={() => handleClanInviteResponse(notification.id, notification.action_data.clan_id, false)}
              disabled={loading}
              className="px-3 py-1 bg-red-900 hover:bg-red-800 text-yellow-500 border border-red-700 text-xs font-bold disabled:opacity-50 transition-colors"
            >
              Decline
            </button>
          </div>
        );

      default:
        return null;
    }
  };

  const displayedNotifications = showAll ? notifications : notifications.slice(0, 3);

  return (
    <div className={`${theme === 'dark' ? 'bg-zinc-900' : 'bg-gray-100'} border-b-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} transition-colors duration-300`}>
      <div className="max-w-7xl mx-auto px-4 py-2">
        <div className="flex items-center justify-between mb-2">
          <div className="flex items-center gap-2">
            <Bell className={`w-4 h-4 ${theme === 'dark' ? 'text-yellow-500' : 'text-yellow-600'}`} />
            <h3 className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold text-sm transition-colors duration-300`}>
              NOTIFICATIONS {notifications.length > 0 && `(${notifications.length})`}
            </h3>
          </div>
          {notifications.length > 3 && (
            <button
              onClick={() => setShowAll(!showAll)}
              className={`text-xs ${theme === 'dark' ? 'text-yellow-500 hover:text-yellow-400' : 'text-yellow-600 hover:text-yellow-500'} transition-colors duration-300`}
            >
              {showAll ? 'Show Less' : `Show All (${notifications.length})`}
            </button>
          )}
        </div>

        {notifications.length === 0 ? (
          <p className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-500'} text-xs text-center py-2 transition-colors duration-300`}>
            No notifications at this time
          </p>
        ) : (
          <div className="space-y-2">
            {displayedNotifications.map((notification) => (
            <div
              key={notification.id}
              className={`${theme === 'dark' ? 'bg-zinc-950' : 'bg-white'} border-2 ${
                notification.type === 'clan_war_declared'
                  ? 'border-red-500'
                  : theme === 'dark' ? 'border-yellow-600/50' : 'border-yellow-500/50'
              } p-3 transition-colors duration-300`}
            >
              <div className="flex justify-between items-start">
                <div className="flex-1">
                  <div className="flex items-center gap-2 mb-1">
                    <h4 className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold text-sm transition-colors duration-300`}>
                      {notification.title}
                    </h4>
                    {notification.expires_at && (
                      <span className={`text-xs ${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>
                        Expires: {new Date(notification.expires_at).toLocaleString()}
                      </span>
                    )}
                  </div>
                  <p className={`${theme === 'dark' ? 'text-gray-400' : 'text-gray-600'} text-xs mb-1 transition-colors duration-300`}>
                    {notification.message}
                  </p>
                  {renderNotificationAction(notification)}
                </div>
                <button
                  onClick={() => dismissNotification(notification.id)}
                  disabled={loading}
                  className={`ml-3 ${theme === 'dark' ? 'text-gray-600 hover:text-gray-400' : 'text-gray-700 hover:text-gray-500'} disabled:opacity-50 transition-colors duration-300`}
                  title="Dismiss"
                >
                  <X className="w-4 h-4" />
                </button>
              </div>
            </div>
            ))}
          </div>
        )}
      </div>
    </div>
  );
}
