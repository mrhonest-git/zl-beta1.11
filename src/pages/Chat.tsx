import { useState, useEffect, useRef } from 'react';
import { useAuth } from '../contexts/AuthContext';
import { useTheme } from '../contexts/ThemeContext';
import { supabase } from '../lib/supabase';
import { Mail, Send, Trash2, Users, Search, Inbox } from 'lucide-react';
import UsernameDisplay from '../components/UsernameDisplay';

interface ChatMessage {
  id: string;
  created_at: string;
  user_id: string;
  username: string;
  donor_tier?: string;
  clan_name: string | null;
  channel_type: string;
  message: string;
  is_deleted: boolean;
  recipient_id?: string;
  recipient_username?: string;
}

interface ClanInfo {
  id: string;
  name: string;
}

interface DMConversation {
  other_user_id: string;
  other_username: string;
  last_message: string;
  last_message_time: string;
}

interface UnreadCount {
  sender_id: string;
  sender_username: string;
  unread_count: number;
  last_message_at: string;
}

interface SearchedUser {
  user_id: string;
  username: string;
  player_level: number;
  is_online: boolean;
}

type ChannelType = 'DM' | 'CLAN';

export default function Chat() {
  const { player } = useAuth();
  const { theme } = useTheme();
  const [activeChannel, setActiveChannel] = useState<ChannelType>('DM');
  const [messages, setMessages] = useState<ChatMessage[]>([]);
  const [messageInput, setMessageInput] = useState('');
  const [loading, setLoading] = useState(false);
  const [sending, setSending] = useState(false);
  const [clanInfo, setClanInfo] = useState<ClanInfo | null>(null);
  const [dmConversations, setDmConversations] = useState<DMConversation[]>([]);
  const [selectedUser, setSelectedUser] = useState<{id: string, username: string} | null>(null);
  const [hasOlderMessages, setHasOlderMessages] = useState(true);
  const [mutedUsers, setMutedUsers] = useState<string[]>([]);
  const [lastMessageTime, setLastMessageTime] = useState<number>(0);
  const [cooldownRemaining, setCooldownRemaining] = useState(0);
  const [onlinePlayers, setOnlinePlayers] = useState<any[]>([]);
  const [unreadCounts, setUnreadCounts] = useState<UnreadCount[]>([]);
  const [clanUnreadCount, setClanUnreadCount] = useState(0);
  const [searchQuery, setSearchQuery] = useState('');
  const [searchResults, setSearchResults] = useState<SearchedUser[]>([]);
  const [isSearching, setIsSearching] = useState(false);
  const [showCompose, setShowCompose] = useState(false);

  const messagesEndRef = useRef<HTMLDivElement>(null);
  const channelRef = useRef<any>(null);
  const searchInputRef = useRef<HTMLInputElement>(null);

  useEffect(() => {
    const stored = localStorage.getItem('mutedUsers');
    if (stored) {
      try {
        setMutedUsers(JSON.parse(stored));
      } catch (e) {
        console.error('Failed to parse muted users:', e);
      }
    }
  }, []);

  useEffect(() => {
    if (player) {
      loadClanInfo();
      loadDMConversations();
      loadOnlinePlayers();
      loadUnreadCounts();
      loadClanUnreadCount();
      updatePresence();
    }
  }, [player?.id]);

  useEffect(() => {
    if (unreadCounts.length > 0 && !selectedUser && activeChannel === 'DM') {
      const firstUnread = unreadCounts[0];
      setSelectedUser({ id: firstUnread.sender_id, username: firstUnread.sender_username });
    }
  }, [unreadCounts]);

  useEffect(() => {
    if (player) {
      if (activeChannel === 'DM' && selectedUser) {
        loadMessages();
        subscribeToMessages();
      } else if (activeChannel === 'CLAN' && clanInfo) {
        loadMessages();
        subscribeToMessages();
        markClanChatAsRead();
      }
    }

    return () => {
      if (channelRef.current) {
        supabase.removeChannel(channelRef.current);
      }
    };
  }, [player?.id, activeChannel, clanInfo?.id, selectedUser?.id]);

  useEffect(() => {
    scrollToBottom();
  }, [messages]);

  useEffect(() => {
    const interval = setInterval(() => {
      const elapsed = Date.now() - lastMessageTime;
      const remaining = Math.max(0, 3000 - elapsed);
      setCooldownRemaining(Math.ceil(remaining / 1000));
    }, 100);

    return () => clearInterval(interval);
  }, [lastMessageTime]);

  const updatePresence = async () => {
    if (!player) return;

    try {
      await supabase.rpc('update_player_presence', {
        p_player_id: player.id,
      });
    } catch (error) {
      console.error('Failed to update presence:', error);
    }

    const interval = setInterval(async () => {
      try {
        await supabase.rpc('update_player_presence', {
          p_player_id: player.id,
        });
      } catch (error) {
        console.error('Failed to update presence:', error);
      }
    }, 60000);

    return () => clearInterval(interval);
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

  const loadUnreadCounts = async () => {
    if (!player) return;

    try {
      const { data, error } = await supabase.rpc('get_unread_message_counts');
      if (error) throw error;
      setUnreadCounts(data || []);
    } catch (error) {
      console.error('Failed to load unread counts:', error);
    }
  };

  const markMessagesAsRead = async (senderUserId: string) => {
    if (!player) return;

    try {
      await supabase.rpc('mark_messages_as_read', {
        sender_user_id: senderUserId,
      });
      await loadUnreadCounts();
    } catch (error) {
      console.error('Failed to mark messages as read:', error);
    }
  };

  const searchUsers = async (query: string) => {
    if (!player || !query.trim()) {
      setSearchResults([]);
      return;
    }

    setIsSearching(true);
    try {
      const { data, error } = await supabase.rpc('search_users_for_messaging', {
        search_query: query.trim(),
      });
      if (error) throw error;
      setSearchResults(data || []);
    } catch (error) {
      console.error('Failed to search users:', error);
      setSearchResults([]);
    } finally {
      setIsSearching(false);
    }
  };

  const loadClanInfo = async () => {
    if (!player) return;

    const { data: memberData } = await supabase
      .from('clan_members')
      .select('clan:clans(id, name)')
      .eq('player_id', player.id)
      .maybeSingle();

    if (memberData && memberData.clan) {
      setClanInfo({
        id: (memberData.clan as any).id,
        name: (memberData.clan as any).name,
      });
    } else {
      setClanInfo(null);
    }
  };

  const loadDMConversations = async () => {
    if (!player) return;

    try {
      const { data, error } = await supabase.rpc('get_dm_conversations', {
        p_user_id: player.id,
      });

      if (error) throw error;

      if (data && data.success) {
        setDmConversations(data.data || []);
      }
    } catch (error) {
      console.error('Failed to load DM conversations:', error);
    }
  };

  const loadClanUnreadCount = async () => {
    if (!player) return;

    try {
      const { data, error } = await supabase.rpc('get_clan_chat_unread_count');
      if (error) throw error;
      setClanUnreadCount(data || 0);
    } catch (error) {
      console.error('Failed to load clan unread count:', error);
    }
  };

  const markClanChatAsRead = async () => {
    if (!player) return;

    try {
      const { error } = await supabase.rpc('mark_clan_chat_as_read');
      if (error) throw error;
      setClanUnreadCount(0);
    } catch (error) {
      console.error('Failed to mark clan chat as read:', error);
    }
  };

  const loadMessages = async (beforeTimestamp?: string) => {
    if (!player) return;

    if (activeChannel === 'DM' && !selectedUser) return;
    if (activeChannel === 'CLAN' && !clanInfo) return;

    setLoading(true);

    try {
      const { data, error } = await supabase.rpc('fetch_chat_messages', {
        p_user_id: player.id,
        p_channel_type: activeChannel,
        p_clan_id: activeChannel === 'CLAN' ? clanInfo?.id : null,
        p_other_user_id: activeChannel === 'DM' ? selectedUser?.id : null,
        p_before_timestamp: beforeTimestamp || null,
        p_limit: 50,
      });

      if (error) throw error;

      if (data && data.success) {
        const fetchedMessages = data.data || [];

        if (beforeTimestamp) {
          setMessages((prev) => [...fetchedMessages.reverse(), ...prev]);
        } else {
          setMessages(fetchedMessages.reverse());
        }

        setHasOlderMessages(fetchedMessages.length === 50);
      }
    } catch (error: any) {
      console.error('Failed to load messages:', error);
    } finally {
      setLoading(false);
    }
  };

  const subscribeToMessages = () => {
    if (channelRef.current) {
      supabase.removeChannel(channelRef.current);
    }

    if (activeChannel === 'DM' && selectedUser) {
      const channelName = `dm-${[player?.id, selectedUser.id].sort().join('-')}`;

      const channel = supabase
        .channel(channelName)
        .on(
          'postgres_changes',
          {
            event: 'INSERT',
            schema: 'public',
            table: 'chat_messages',
            filter: `channel_type=eq.DM`,
          },
          (payload) => {
            const newMessage = payload.new as ChatMessage;
            if (
              (newMessage.user_id === player?.id && newMessage.recipient_id === selectedUser.id) ||
              (newMessage.user_id === selectedUser.id && newMessage.recipient_id === player?.id)
            ) {
              setMessages((prev) => {
                if (prev.find((m) => m.id === newMessage.id)) {
                  return prev;
                }
                return [...prev, newMessage];
              });
              loadDMConversations();
              if (newMessage.user_id === selectedUser.id) {
                markMessagesAsRead(selectedUser.id);
              } else {
                loadUnreadCounts();
              }
            } else if (newMessage.recipient_id === player?.id) {
              loadUnreadCounts();
              loadDMConversations();
            }
          }
        )
        .subscribe();

      channelRef.current = channel;
    } else if (activeChannel === 'CLAN' && clanInfo) {
      const channelName = `clan-chat-${clanInfo.id}`;

      const channel = supabase
        .channel(channelName)
        .on(
          'postgres_changes',
          {
            event: 'INSERT',
            schema: 'public',
            table: 'chat_messages',
            filter: `clan_id=eq.${clanInfo.id}`,
          },
          (payload) => {
            const newMessage = payload.new as ChatMessage;
            setMessages((prev) => {
              if (prev.find((m) => m.id === newMessage.id)) {
                return prev;
              }
              return [...prev, newMessage];
            });
          }
        )
        .subscribe();

      channelRef.current = channel;
    }

    if (clanInfo && activeChannel !== 'CLAN') {
      const clanChannelName = `clan-unread-${clanInfo.id}`;
      const clanChannel = supabase
        .channel(clanChannelName)
        .on(
          'postgres_changes',
          {
            event: 'INSERT',
            schema: 'public',
            table: 'chat_messages',
            filter: `clan_id=eq.${clanInfo.id}`,
          },
          () => {
            loadClanUnreadCount();
          }
        )
        .subscribe();

      return () => {
        clanChannel.unsubscribe();
      };
    }
  };

  const sendMessage = async () => {
    if (!player || !messageInput.trim() || sending) return;

    if (activeChannel === 'DM' && !selectedUser) {
      alert('Please select a user to message');
      return;
    }

    const now = Date.now();
    if (now - lastMessageTime < 3000) {
      return;
    }

    setSending(true);

    try {
      const { data, error } = await supabase.rpc('post_chat_message', {
        p_user_id: player.id,
        p_channel_type: activeChannel,
        p_clan_id: activeChannel === 'CLAN' ? clanInfo?.id : null,
        p_message: messageInput,
        p_recipient_id: activeChannel === 'DM' ? selectedUser?.id : null,
      });

      if (error) throw error;

      if (data && data.success) {
        setMessageInput('');
        setLastMessageTime(Date.now());
        if (activeChannel === 'DM') {
          loadDMConversations();
        } else if (activeChannel === 'CLAN') {
          markClanChatAsRead();
        }
      } else {
        alert(data.message || 'Failed to send message');
      }
    } catch (error: any) {
      console.error('Failed to send message:', error);
      alert('Failed to send message');
    } finally {
      setSending(false);
    }
  };

  const deleteMessage = async (messageId: string) => {
    if (!player || !confirm('Delete this message?')) return;

    try {
      const { data, error } = await supabase.rpc('delete_chat_message', {
        p_user_id: player.id,
        p_message_id: messageId,
      });

      if (error) throw error;

      if (data && !data.success) {
        alert(data.message || 'Failed to delete message');
      }
    } catch (error: any) {
      console.error('Failed to delete message:', error);
      alert('Failed to delete message');
    }
  };

  const toggleMuteUser = (username: string) => {
    setMutedUsers((prev) => {
      const newMuted = prev.includes(username)
        ? prev.filter((u) => u !== username)
        : [...prev, username];

      localStorage.setItem('mutedUsers', JSON.stringify(newMuted));
      return newMuted;
    });
  };

  const scrollToBottom = () => {
    messagesEndRef.current?.scrollIntoView({ behavior: 'smooth' });
  };

  const loadOlderMessages = () => {
    if (messages.length > 0) {
      loadMessages(messages[0].created_at);
    }
  };

  const formatTime = (timestamp: string) => {
    const date = new Date(timestamp);
    return date.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
  };

  const canDeleteMessage = (message: ChatMessage) => {
    if (!player) return false;
    if (message.user_id === player.id) {
      const messageTime = new Date(message.created_at).getTime();
      const now = Date.now();
      return now - messageTime <= 5 * 60 * 1000;
    }
    return false;
  };

  const filteredMessages = messages.filter(
    (m) => !mutedUsers.includes(m.username)
  );

  const startDMWithUser = (userId: string, username: string) => {
    setSelectedUser({ id: userId, username });
    setActiveChannel('DM');
    setMessages([]);
    setSearchQuery('');
    setSearchResults([]);
    markMessagesAsRead(userId);
  };

  const getUnreadCount = (userId: string): number => {
    const unread = unreadCounts.find((uc) => uc.sender_id === userId);
    return unread ? unread.unread_count : 0;
  };

  if (!player) return null;

  const charCount = messageInput.length;
  const charLimit = 240;
  const canSend = charCount > 0 && charCount <= charLimit && cooldownRemaining === 0;

  return (
    <div className="min-h-screen">
      <div className="max-w-7xl mx-auto px-4 py-4">
        <div className={`${theme === 'dark' ? 'bg-zinc-950' : 'bg-white'} transition-colors duration-300 border-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'}`}>
          <div className="bg-gradient-to-r from-yellow-600 to-yellow-500 border-b-2 border-yellow-600 px-4 py-3 flex items-center gap-2">
            <Mail className="text-black" size={20} />
            <h1 className="text-black font-bold text-lg">MESSAGES</h1>
          </div>

          <div className="flex h-[600px]">
            {/* Left Sidebar - Conversations & Online */}
            <div className={`w-64 border-r-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} flex flex-col`}>
              <div className={`border-b-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} flex`}>
                <button
                  onClick={() => setActiveChannel('DM')}
                  className={`flex-1 px-3 py-2 font-bold text-xs transition-colors ${
                    activeChannel === 'DM'
                      ? 'bg-yellow-900/50 text-yellow-500'
                      : `${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} hover:text-yellow-500`
                  }`}
                >
                  [DMs]
                </button>
                {clanInfo && (
                  <button
                    onClick={() => {
                      setActiveChannel('CLAN');
                      setSelectedUser(null);
                    }}
                    className={`flex-1 px-3 py-2 font-bold text-xs transition-colors relative ${
                      activeChannel === 'CLAN'
                        ? 'bg-yellow-900/50 text-yellow-500'
                        : `${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} hover:text-yellow-500`
                    }`}
                  >
                    [CLAN]
                    {clanUnreadCount > 0 && (
                      <span className="absolute -top-1 -right-1 bg-red-500 text-white text-xs font-bold px-1.5 py-0.5 rounded-full">
                        {clanUnreadCount}
                      </span>
                    )}
                  </button>
                )}
              </div>

              <div className="flex-1 overflow-y-auto">
                {activeChannel === 'DM' && (
                  <div>
                    <div className={`p-2 border-b-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'}`}>
                      <button
                        onClick={() => {
                          setShowCompose(true);
                          searchInputRef.current?.focus();
                        }}
                        className="w-full px-3 py-2 bg-yellow-900 hover:bg-yellow-800 text-yellow-500 border-2 border-yellow-700 font-bold text-xs flex items-center justify-center gap-2"
                      >
                        <Send size={14} />
                        COMPOSE NEW MESSAGE
                      </button>
                    </div>

                    <div className={`p-2 border-b-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'}`}>
                      <div className="relative">
                        <Search className={`absolute left-2 top-1/2 transform -translate-y-1/2 ${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'}`} size={14} />
                        <input
                          ref={searchInputRef}
                          type="text"
                          value={searchQuery}
                          onChange={(e) => {
                            setSearchQuery(e.target.value);
                            searchUsers(e.target.value);
                          }}
                          placeholder="Search users to message..."
                          className={`w-full pl-8 pr-2 py-1 ${theme === 'dark' ? 'bg-zinc-900' : 'bg-gray-50'} transition-colors duration-300 border-2 ${theme === 'dark' ? 'border-yellow-600/50' : 'border-yellow-500/50'} focus:border-yellow-500 text-yellow-500 outline-none text-xs`}
                        />
                      </div>
                    </div>

                    {searchQuery.trim() && searchResults.length > 0 && (
                      <div>
                        <div className="bg-yellow-900/30 px-3 py-2 text-yellow-500 text-xs font-bold flex items-center gap-1">
                          <Search size={12} />
                          SEARCH RESULTS
                        </div>
                        <div className="p-2 space-y-1">
                          {searchResults.map((user) => (
                            <button
                              key={user.user_id}
                              onClick={() => startDMWithUser(user.user_id, user.username)}
                              className={`w-full text-left px-2 py-1 text-xs hover:bg-yellow-900/30 transition-colors ${
                                selectedUser?.id === user.user_id
                                  ? 'bg-yellow-900/50 text-yellow-500'
                                  : `${theme === 'dark' ? 'text-gray-400' : 'text-gray-600'}`
                              }`}
                            >
                              <div className="flex items-center justify-between">
                                <div className="font-bold">{user.username}</div>
                                <div className={`text-xs ${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'}`}>
                                  {user.is_online ? '🟢' : '⚫'} Lv.{user.player_level}
                                </div>
                              </div>
                            </button>
                          ))}
                        </div>
                      </div>
                    )}

                    {searchQuery.trim() && isSearching && (
                      <div className={`p-3 ${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} text-xs text-center`}>Searching...</div>
                    )}

                    {searchQuery.trim() && !isSearching && searchResults.length === 0 && (
                      <div className={`p-3 ${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} text-xs text-center`}>No users found</div>
                    )}

                    {!searchQuery.trim() && (
                      <>
                        <div className="bg-yellow-900/30 px-3 py-2 text-yellow-500 text-xs font-bold flex items-center gap-1">
                          <Users size={12} />
                          ONLINE NOW
                        </div>
                        <div className="p-2 space-y-1">
                          {onlinePlayers
                            .filter((p) => p.player_id !== player.id)
                            .map((p) => (
                              <button
                                key={p.player_id}
                                onClick={() => startDMWithUser(p.player_id, p.username)}
                                className={`w-full text-left px-2 py-1 text-xs hover:bg-yellow-900/30 transition-colors ${
                                  selectedUser?.id === p.player_id
                                    ? 'bg-yellow-900/50 text-yellow-500'
                                    : `${theme === 'dark' ? 'text-gray-400' : 'text-gray-600'}`
                                }`}
                              >
                                <div className="flex items-center justify-between">
                                  <div>
                                    <div className="font-bold">
                                      <UsernameDisplay
                                        username={p.username}
                                        donorTier={p.donor_tier || 'NONE'}
                                      />
                                    </div>
                                    {p.clan_name && (
                                      <div className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} text-xs`}>&lt;{p.clan_name}&gt;</div>
                                    )}
                                  </div>
                                  {getUnreadCount(p.player_id) > 0 && (
                                    <div className="bg-red-500 text-white text-xs font-bold px-1.5 py-0.5 rounded-full">
                                      {getUnreadCount(p.player_id)}
                                    </div>
                                  )}
                                </div>
                              </button>
                            ))}
                          {onlinePlayers.filter((p) => p.player_id !== player.id).length === 0 && (
                            <div className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} text-xs p-2`}>No one else online</div>
                          )}
                        </div>
                      </>
                    )}

                    {!searchQuery.trim() && dmConversations.length > 0 && (
                      <>
                        <div className="bg-yellow-900/30 px-3 py-2 text-yellow-500 text-xs font-bold flex items-center gap-1">
                          <Inbox size={12} />
                          INBOX ({dmConversations.length})
                        </div>
                        <div className="p-2 space-y-1">
                          {dmConversations.map((conv) => {
                            const unreadCount = getUnreadCount(conv.other_user_id);
                            const isUnread = unreadCount > 0;
                            return (
                              <button
                                key={conv.other_user_id}
                                onClick={() => startDMWithUser(conv.other_user_id, conv.other_username)}
                                className={`w-full text-left px-2 py-1.5 text-xs hover:bg-yellow-900/30 transition-colors rounded ${
                                  selectedUser?.id === conv.other_user_id
                                    ? 'bg-yellow-900/50 text-yellow-500 border-2 border-yellow-600'
                                    : isUnread
                                    ? 'bg-red-900/20 border-2 border-red-500/30 text-yellow-400'
                                    : `${theme === 'dark' ? 'text-gray-400' : 'text-gray-600'} border-2 border-transparent`
                                }`}
                              >
                                <div className="flex items-center justify-between gap-2">
                                  <div className="flex-1 min-w-0">
                                    <div className={`font-bold ${isUnread ? 'text-yellow-400' : ''}`}>
                                      {conv.other_username}
                                    </div>
                                    <div className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} truncate text-xs`}>
                                      {conv.last_message.substring(0, 35)}...
                                    </div>
                                    <div className={`${theme === 'dark' ? 'text-gray-700' : 'text-gray-800'} text-xs mt-0.5`}>
                                      {new Date(conv.last_message_time).toLocaleString([], {
                                        month: 'short',
                                        day: 'numeric',
                                        hour: '2-digit',
                                        minute: '2-digit'
                                      })}
                                    </div>
                                  </div>
                                  {isUnread && (
                                    <div className="bg-red-500 text-white text-xs font-bold px-1.5 py-0.5 rounded-full flex-shrink-0">
                                      {unreadCount}
                                    </div>
                                  )}
                                </div>
                              </button>
                            );
                          })}
                        </div>
                      </>
                    )}

                    {!searchQuery.trim() && dmConversations.length === 0 && (
                      <div className={`p-4 text-center ${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} text-xs`}>
                        <Inbox size={32} className="mx-auto mb-2 opacity-30" />
                        <div className="mb-1">No messages yet</div>
                        <div>Search for a player above to start a conversation</div>
                      </div>
                    )}
                  </div>
                )}

                {activeChannel === 'CLAN' && clanInfo && (
                  <div className="p-3">
                    <div className="text-yellow-500 text-sm font-bold mb-2">{clanInfo.name}</div>
                    <div className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} text-xs`}>Clan chat for all members</div>
                  </div>
                )}
              </div>
            </div>

            {/* Right Side - Messages */}
            <div className="flex-1 flex flex-col">
              {activeChannel === 'DM' && !selectedUser ? (
                <div className="flex-1 flex items-center justify-center">
                  <div className="text-center p-8">
                    <Mail className={`mx-auto mb-4 ${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'}`} size={48} />
                    <div className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} text-lg font-bold mb-2`}>No Conversation Selected</div>
                    <div className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} text-sm`}>
                      {unreadCounts.length > 0 ? (
                        <>You have {unreadCounts.reduce((sum, uc) => sum + uc.unread_count, 0)} unread messages.<br />Click on a conversation to view it.</>
                      ) : (
                        <>Use the search bar to find someone to message,<br />or wait for someone to message you.</>
                      )}
                    </div>
                  </div>
                </div>
              ) : (
                <>
                  {selectedUser && activeChannel === 'DM' && (
                    <div className={`bg-yellow-900/30 px-4 py-2 border-b-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'}`}>
                      <div className="text-yellow-500 font-bold">{selectedUser.username}</div>
                    </div>
                  )}

                  <div className={`flex-1 overflow-y-auto p-4 ${theme === 'dark' ? 'bg-zinc-900/50' : 'bg-gray-50'} transition-colors duration-300 font-mono text-xs`}>
                    {hasOlderMessages && messages.length > 0 && (
                      <div className="mb-3 text-center">
                        <button
                          onClick={loadOlderMessages}
                          disabled={loading}
                          className={`px-3 py-1 ${theme === 'dark' ? 'bg-zinc-900' : 'bg-gray-50'} transition-colors duration-300 hover:bg-yellow-600/10 border-2 ${theme === 'dark' ? 'border-yellow-600/50' : 'border-yellow-500/50'} hover:border-yellow-500 text-yellow-500 text-xs disabled:opacity-50`}
                        >
                          {loading ? 'Loading...' : '[Load Older]'}
                        </button>
                      </div>
                    )}

                    {filteredMessages.length === 0 ? (
                      <div className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} text-center py-8`}>
                        No messages yet. Start the conversation!
                      </div>
                    ) : (
                      <div className="space-y-2">
                        {filteredMessages.map((msg) => (
                          <div key={msg.id} className="flex items-start gap-2 group">
                            <div className="flex-1">
                              <span className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'}`}>[{formatTime(msg.created_at)}]</span>
                              <span className="text-yellow-500 ml-1 font-bold">
                                <UsernameDisplay
                                  username={msg.username}
                                  donorTier={msg.donor_tier || 'NONE'}
                                />:
                              </span>
                              <span className={`ml-1 ${msg.is_deleted ? `${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} italic` : `${theme === 'dark' ? 'text-gray-300' : 'text-gray-800'}`}`}>
                                {msg.message}
                              </span>
                            </div>
                            <div className="flex gap-1 opacity-0 group-hover:opacity-100 transition-opacity">
                              {!msg.is_deleted && canDeleteMessage(msg) && (
                                <button
                                  onClick={() => deleteMessage(msg.id)}
                                  className="text-red-500 hover:text-red-400 p-1"
                                  title="Delete message"
                                >
                                  <Trash2 size={12} />
                                </button>
                              )}
                            </div>
                          </div>
                        ))}
                        <div ref={messagesEndRef} />
                      </div>
                    )}
                  </div>

                  <div className={`p-3 border-t-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'}`}>
                    <div className="flex gap-2">
                      <input
                        type="text"
                        value={messageInput}
                        onChange={(e) => setMessageInput(e.target.value)}
                        onKeyPress={(e) => {
                          if (e.key === 'Enter' && canSend) {
                            sendMessage();
                          }
                        }}
                        placeholder="Type your message..."
                        maxLength={240}
                        disabled={sending}
                        className={`flex-1 px-3 py-2 ${theme === 'dark' ? 'bg-zinc-900' : 'bg-gray-50'} transition-colors duration-300 border-2 ${theme === 'dark' ? 'border-yellow-600/50' : 'border-yellow-500/50'} focus:border-yellow-500 text-yellow-500 outline-none font-mono text-sm disabled:opacity-50`}
                      />
                      <button
                        onClick={sendMessage}
                        disabled={!canSend || sending}
                        className="px-4 py-2 bg-yellow-900 hover:bg-yellow-800 text-yellow-500 border-2 border-yellow-700 font-bold disabled:opacity-50 flex items-center gap-2"
                      >
                        <Send size={16} />
                        Send
                      </button>
                    </div>
                    <div className="flex justify-between items-center mt-1 text-xs">
                      <div className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'}`}>
                        {charCount}/{charLimit} characters
                      </div>
                      {cooldownRemaining > 0 && (
                        <div className="text-red-500">Wait {cooldownRemaining}s</div>
                      )}
                    </div>
                  </div>
                </>
              )}
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
