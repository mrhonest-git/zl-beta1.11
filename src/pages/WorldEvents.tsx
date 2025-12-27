import { useState, useEffect } from 'react';
import { supabase } from '../lib/supabase';
import { useTheme } from '../contexts/ThemeContext';
import { Clock } from 'lucide-react';

interface WorldEvent {
  id: string;
  created_at: string;
  event_type: string;
  public_text: string;
  related_player_username: string | null;
  related_clan_name: string | null;
}

export default function WorldEvents() {
  const { theme } = useTheme();
  const [events, setEvents] = useState<WorldEvent[]>([]);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    loadEvents();
  }, []);

  const loadEvents = async () => {
    setLoading(true);
    try {
      const { data, error } = await supabase.rpc('get_world_events');

      if (error) throw error;

      setEvents(data || []);
    } catch (error) {
      console.error('Error loading world events:', error);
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

  if (loading) {
    return (
      <div className="flex items-center justify-center min-h-screen">
        <div className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} text-xl transition-colors duration-300`}>Loading world events...</div>
      </div>
    );
  }

  return (
    <div className="max-w-4xl mx-auto">
      <div className={`${theme === 'dark' ? 'bg-black' : 'bg-white'} border-4 ${theme === 'dark' ? 'border-yellow-600' : 'border-yellow-500'} p-6 shadow-2xl ${theme === 'dark' ? 'shadow-yellow-500/20' : 'shadow-yellow-500/30'} transition-colors duration-300`}>
        <div className="mb-6">
          <h1 className={`text-3xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mb-2 font-cinzel tracking-wider transition-colors duration-300`}>
            WORLD EVENTS
          </h1>
          <p className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} text-sm font-mono transition-colors duration-300`}>
            System Bulletin - Read-Only Archive
          </p>
        </div>

        {events.length === 0 ? (
          <div className={`${theme === 'dark' ? 'bg-zinc-900' : 'bg-gray-100'} border-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/30'} p-8 text-center transition-colors duration-300`}>
            <p className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-800'} font-mono transition-colors duration-300`}>
              No world events recorded yet.
            </p>
          </div>
        ) : (
          <div className={`max-h-[600px] overflow-y-auto custom-scrollbar ${theme === 'dark' ? 'bg-zinc-900/50' : 'bg-gray-50'} border-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/30'} p-3 transition-colors duration-300`}>
            <div className="space-y-3">
              {events.map((event) => (
                <div
                  key={event.id}
                  className={`${theme === 'dark' ? 'bg-zinc-900' : 'bg-white'} border-2 ${theme === 'dark' ? 'border-yellow-600/30 hover:border-yellow-600/50' : 'border-yellow-500/30 hover:border-yellow-500/50'} p-4 transition-colors duration-300`}
                >
                  <div className="flex items-start gap-3">
                    <div className="text-2xl flex-shrink-0 mt-0.5">
                      {getEventIcon(event.event_type)}
                    </div>
                    <div className="flex-1 min-w-0">
                      <p className={`${theme === 'dark' ? 'text-gray-300' : 'text-gray-700'} font-mono text-sm leading-relaxed break-words transition-colors duration-300`}>
                        {event.public_text}
                      </p>
                      <div className={`flex items-center gap-2 mt-2 text-xs ${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} transition-colors duration-300`}>
                        <Clock size={12} />
                        <span className="font-mono">
                          {formatTimestamp(event.created_at)}
                        </span>
                        <span className={`${theme === 'dark' ? 'text-yellow-600/50' : 'text-yellow-500/50'} transition-colors duration-300`}>•</span>
                        <span className={`${theme === 'dark' ? 'text-yellow-600/70' : 'text-gray-900'} uppercase tracking-wide transition-colors duration-300`}>
                          {event.event_type.replace('_', ' ')}
                        </span>
                      </div>
                    </div>
                  </div>
                </div>
              ))}
            </div>
          </div>
        )}
      </div>
    </div>
  );
}
