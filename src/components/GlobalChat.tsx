import { useState, useEffect, useRef } from 'react';
import { useAuth } from '../contexts/AuthContext';
import { useTheme } from '../contexts/ThemeContext';
import { supabase } from '../lib/supabase';
import { MessageSquare, Send, X, Users } from 'lucide-react';
import UsernameDisplay from './UsernameDisplay';

interface ChatMessage {
  id: number;
  message: string;
  created_at: string;
  player: {
    id: string;
    player_id: string;
    username: string;
    level: number;
    donor_tier: 'NONE' | 'GREEN' | 'ORANGE' | 'RED' | 'PURPLE';
  };
}

export default function GlobalChat() {
  const { player } = useAuth();
  const { theme } = useTheme();
  const [activeTab, setActiveTab] = useState<'global' | 'clan'>('global');
  const [isInClan, setIsInClan] = useState(false);
  const [messages, setMessages] = useState<ChatMessage[]>([]);
  const [newMessage, setNewMessage] = useState('');
  const [sending, setSending] = useState(false);
  const messagesContainerRef = useRef<HTMLDivElement>(null);
  const isFirstLoadRef = useRef(true);
  const previousMessageCountRef = useRef(0);

  useEffect(() => {
    if (player) {
      checkClanMembership();
    }
  }, [player?.id]);

  useEffect(() => {
    if (player) {
      loadMessages();

      const interval = setInterval(loadMessages, 5000);

      const tableName = activeTab === 'global' ? 'global_chat' : 'clan_chat';
      const channel = supabase
        .channel(`${activeTab}_chat_changes`)
        .on(
          'postgres_changes',
          {
            event: 'INSERT',
            schema: 'public',
            table: tableName,
          },
          () => {
            loadMessages();
          }
        )
        .subscribe();

      return () => {
        clearInterval(interval);
        supabase.removeChannel(channel);
      };
    }
  }, [player?.id, activeTab]);

  useEffect(() => {
    // Only auto-scroll if there's a new message AND user is near bottom
    if (!isFirstLoadRef.current && messages.length > previousMessageCountRef.current) {
      const container = messagesContainerRef.current;
      if (container) {
        const isNearBottom = container.scrollHeight - container.scrollTop - container.clientHeight < 100;
        if (isNearBottom) {
          scrollToBottom();
        }
      }
    }
    previousMessageCountRef.current = messages.length;
  }, [messages]);

  const scrollToBottom = () => {
    if (messagesContainerRef.current) {
      messagesContainerRef.current.scrollTop = messagesContainerRef.current.scrollHeight;
    }
  };

  const checkClanMembership = async () => {
    if (!player) return;

    try {
      const { data } = await supabase
        .from('clan_members')
        .select('clan_id')
        .eq('player_id', player.id)
        .maybeSingle();

      setIsInClan(!!data?.clan_id);
    } catch (error) {
      console.error('Failed to check clan membership:', error);
    }
  };

  const loadMessages = async () => {
    try {
      const rpcFunction = activeTab === 'global' ? 'fetch_global_messages' : 'fetch_clan_messages';
      const { data, error } = await supabase.rpc(rpcFunction, { p_limit: 50 });
      if (error) throw error;
      setMessages((data || []).reverse());

      if (isFirstLoadRef.current) {
        setTimeout(() => {
          scrollToBottom();
          isFirstLoadRef.current = false;
        }, 150);
      }
    } catch (error) {
      console.error('Failed to load messages:', error);
    }
  };

  const handleSendMessage = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!newMessage.trim() || sending) return;

    setSending(true);
    try {
      const rpcFunction = activeTab === 'global' ? 'send_global_message' : 'send_clan_message';
      const { data, error } = await supabase.rpc(rpcFunction, {
        p_message: newMessage.trim(),
      });

      if (error) throw error;

      const result = data as { success: boolean; error?: string };
      if (!result.success) {
        throw new Error(result.error || 'Failed to send message');
      }

      setNewMessage('');
      await loadMessages();
      scrollToBottom();
    } catch (error: any) {
      console.error('Failed to send message:', error);
      alert(error.message || 'Failed to send message');
    } finally {
      setSending(false);
    }
  };

  const handleDeleteMessage = async (messageId: number) => {
    if (!confirm('Delete this message?')) return;

    try {
      const { data, error } = await supabase.rpc('admin_delete_global_chat_message', {
        p_message_id: messageId,
      });

      if (error) throw error;

      const result = data as { success: boolean; error?: string };
      if (!result.success) {
        throw new Error(result.error || 'Failed to delete message');
      }

      await loadMessages();
    } catch (error: any) {
      console.error('Failed to delete message:', error);
      alert(error.message || 'Failed to delete message');
    }
  };

  const formatTimestamp = (timestamp: string) => {
    const date = new Date(timestamp);
    const now = new Date();
    const diffMs = now.getTime() - date.getTime();
    const diffMins = Math.floor(diffMs / 60000);

    if (diffMins < 1) return 'Just now';
    if (diffMins < 60) return `${diffMins}m ago`;

    return date.toLocaleTimeString('en-US', {
      hour: 'numeric',
      minute: '2-digit',
      hour12: true
    });
  };

  const handleTabChange = (tab: 'global' | 'clan') => {
    setActiveTab(tab);
    isFirstLoadRef.current = true;
    setMessages([]);
  };

  if (!player) return null;

  return (
    <div className={`border-2 shadow-lg transition-colors duration-300 ${
      theme === 'dark'
        ? 'bg-zinc-950 border-yellow-600/30 shadow-black/50'
        : 'bg-white border-yellow-500/30 shadow-gray-300/50'
    }`}>
      <div className="bg-gradient-to-r from-yellow-600 to-yellow-500 border-b-2 border-yellow-600 px-3 py-2">
        <div className="flex items-center gap-2 mb-2">
          <MessageSquare className="text-black" size={16} />
          <h3 className="text-black font-bold text-sm font-sans">CHAT</h3>
        </div>
        {isInClan && (
          <div className="flex gap-1">
            <button
              onClick={() => handleTabChange('global')}
              className={`flex-1 px-2 py-1 text-xs font-bold transition-all ${
                activeTab === 'global'
                  ? 'bg-black text-yellow-500'
                  : 'bg-yellow-600 text-black hover:bg-yellow-700'
              }`}
            >
              GLOBAL
            </button>
            <button
              onClick={() => handleTabChange('clan')}
              className={`flex-1 px-2 py-1 text-xs font-bold transition-all flex items-center justify-center gap-1 ${
                activeTab === 'clan'
                  ? 'bg-black text-yellow-500'
                  : 'bg-yellow-600 text-black hover:bg-yellow-700'
              }`}
            >
              <Users size={12} />
              CLAN
            </button>
          </div>
        )}
      </div>

      <div className={`transition-colors duration-300 ${theme === 'dark' ? 'bg-zinc-900/50' : 'bg-gray-50/50'}`}>
        <div ref={messagesContainerRef} className="p-2 space-y-1 max-h-[450px] overflow-y-auto custom-scrollbar">
          {messages.length === 0 ? (
            <div className={`text-center py-8 text-xs ${theme === 'dark' ? 'text-gray-600' : 'text-gray-500'}`}>
              {activeTab === 'global'
                ? 'No messages yet. Be the first to chat!'
                : 'No clan messages yet. Start the conversation!'}
            </div>
          ) : (
            messages.map((msg) => (
              <div
                key={msg.id}
                className={`border p-2 hover:border-yellow-500/40 transition-colors group relative ${
                  theme === 'dark'
                    ? 'bg-zinc-900/50 border-yellow-600/20'
                    : 'bg-white border-yellow-500/20'
                }`}
              >
                <div className="flex items-start justify-between gap-2 mb-1">
                  <UsernameDisplay
                    username={msg.player.username}
                    donorTier={msg.player.donor_tier}
                    emblemSize="small"
                  />
                  <div className="flex items-center gap-2">
                    <span className="text-[10px] text-gray-600 font-mono flex-shrink-0">
                      {formatTimestamp(msg.created_at)}
                    </span>
                    {player?.is_admin && activeTab === 'global' && (
                      <button
                        onClick={() => handleDeleteMessage(msg.id)}
                        className="opacity-0 group-hover:opacity-100 transition-opacity p-1 hover:bg-red-600/20 border border-red-600/30 hover:border-red-500"
                        title="Delete message"
                      >
                        <X size={10} className="text-red-500" />
                      </button>
                    )}
                  </div>
                </div>
                <p className={`text-xs leading-relaxed break-words ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'}`}>
                  {msg.message}
                </p>
              </div>
            ))
          )}
        </div>

        <form onSubmit={handleSendMessage} className={`p-2 border-t-2 transition-colors duration-300 ${
          theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/30'
        }`}>
          <div className="flex gap-2">
            <input
              type="text"
              value={newMessage}
              onChange={(e) => setNewMessage(e.target.value)}
              placeholder={activeTab === 'global' ? 'Type a message...' : 'Message your clan...'}
              maxLength={500}
              disabled={sending}
              className={`flex-1 border-2 focus:border-yellow-500 px-3 py-2 text-xs outline-none disabled:opacity-50 transition-colors duration-300 ${
                theme === 'dark'
                  ? 'bg-zinc-900 border-yellow-600/30 text-yellow-500 placeholder-gray-600'
                  : 'bg-white border-yellow-500/30 text-gray-900 placeholder-gray-400'
              }`}
            />
            <button
              type="submit"
              disabled={sending || !newMessage.trim()}
              className="bg-yellow-600 hover:bg-yellow-500 text-black px-3 py-2 border-2 border-yellow-600 disabled:opacity-50 disabled:cursor-not-allowed transition-colors"
            >
              <Send size={14} />
            </button>
          </div>
        </form>
      </div>
    </div>
  );
}
