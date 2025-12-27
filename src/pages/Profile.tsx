import { useAuth } from '../contexts/AuthContext';
import { useTheme } from '../contexts/ThemeContext';
import { User, Shield, Sword, Heart, Zap, Users, ArrowLeft, Send } from 'lucide-react';
import { useState, useEffect } from 'react';
import { supabase, Player } from '../lib/supabase';
import CharacterSprite from '../components/CharacterSprite';
import DonorEmblem from '../components/DonorEmblem';

interface ClanInfo {
  id: string;
  name: string;
  clan_type: string;
  member_count: number;
  role: string;
}

interface ProtectionStatus {
  is_protected: boolean;
  protection_expires_at: string | null;
  reason: string;
}

interface ProfileProps {
  playerId?: string;
}

export default function Profile({ playerId }: ProfileProps) {
  const { player: currentPlayer } = useAuth();
  const { theme } = useTheme();
  const [player, setPlayer] = useState<Player | null>(null);
  const [loading, setLoading] = useState(true);
  const [clanInfo, setClanInfo] = useState<ClanInfo | null>(null);
  const [protectionStatus, setProtectionStatus] = useState<ProtectionStatus | null>(null);
  const [transferUsername, setTransferUsername] = useState('');
  const [transferAmount, setTransferAmount] = useState('');
  const [transferring, setTransferring] = useState(false);
  const [transferMessage, setTransferMessage] = useState('');
  const [usernameSuggestions, setUsernameSuggestions] = useState<string[]>([]);
  const [showSuggestions, setShowSuggestions] = useState(false);

  useEffect(() => {
    loadPlayerData();
  }, [playerId, currentPlayer?.id]);

  const loadPlayerData = async () => {
    setLoading(true);
    try {
      const targetPlayerId = playerId || currentPlayer?.id;

      if (!targetPlayerId) {
        setLoading(false);
        return;
      }

      const { data, error } = await supabase
        .from('players')
        .select('*')
        .eq('id', targetPlayerId)
        .single();

      if (error) throw error;
      setPlayer(data);
    } catch (error) {
      console.error('Failed to load player:', error);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    if (player) {
      loadClanInfo();
      loadProtectionStatus();
    }
  }, [player?.id]);

  const loadClanInfo = async () => {
    if (!player) return;

    const { data: memberData } = await supabase
      .from('clan_members')
      .select(`
        role,
        clan:clans(id, name, clan_type, member_count)
      `)
      .eq('player_id', player.id)
      .maybeSingle();

    if (memberData && memberData.clan) {
      setClanInfo({
        id: (memberData.clan as any).id,
        name: (memberData.clan as any).name,
        clan_type: (memberData.clan as any).clan_type,
        member_count: (memberData.clan as any).member_count,
        role: memberData.role,
      });
    } else {
      setClanInfo(null);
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
      } else {
        setProtectionStatus(null);
      }
    } catch (error) {
      console.error('Failed to load protection status:', error);
      setProtectionStatus(null);
    }
  };

  const searchUsernames = async (query: string) => {
    if (query.trim().length < 2) {
      setUsernameSuggestions([]);
      setShowSuggestions(false);
      return;
    }

    try {
      const { data, error } = await supabase.rpc('search_usernames', {
        search_query: query.trim()
      });

      if (error) throw error;
      const usernames = data ? data.map((row: any) => row.username) : [];
      setUsernameSuggestions(usernames);
      setShowSuggestions(usernames.length > 0);
    } catch (error) {
      console.error('Failed to search usernames:', error);
      setUsernameSuggestions([]);
      setShowSuggestions(false);
    }
  };

  const handleUsernameChange = (value: string) => {
    setTransferUsername(value);
    searchUsernames(value);
  };

  const selectUsername = (username: string) => {
    setTransferUsername(username);
    setShowSuggestions(false);
    setUsernameSuggestions([]);
  };

  const handleTransferGold = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!transferUsername.trim() || !transferAmount) {
      setTransferMessage('Please enter username and amount');
      return;
    }

    const amount = parseInt(transferAmount);
    if (isNaN(amount) || amount < 100) {
      setTransferMessage('Minimum transfer amount is 100 gold');
      return;
    }

    setTransferring(true);
    setTransferMessage('');

    try {
      const { data, error } = await supabase.rpc('action_transfer_gold', {
        target_username: transferUsername.trim(),
        amount: amount
      });

      if (error) throw error;

      if (data?.success) {
        setTransferMessage(data.message);
        setTransferUsername('');
        setTransferAmount('');
        await loadPlayerData();
      } else {
        setTransferMessage(data?.message || 'Transfer failed');
      }
    } catch (error: any) {
      console.error('Failed to transfer gold:', error);
      setTransferMessage(error.message || 'Failed to transfer gold');
    } finally {
      setTransferring(false);
    }
  };

  if (loading) {
    return (
      <div className="flex items-center justify-center py-12">
        <div className={`transition-colors duration-300 ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'}`}>Loading profile...</div>
      </div>
    );
  }

  if (!player) return null;

  const isOwnProfile = !playerId || player.id === currentPlayer?.id;

  const calculateXpNeeded = (level: number): number => {
    return Math.floor(100 * Math.pow(level, 1.5));
  };

  const xpNeeded = calculateXpNeeded(player.level);

  const stats = [
    { label: 'Level', value: player.level, icon: Zap },
    { label: 'Experience', value: `${player.xp} / ${xpNeeded}`, icon: User },
    { label: 'Health', value: `${player.health} / ${player.max_health}`, icon: Heart },
    { label: 'Attack', value: player.attack, icon: Sword },
    { label: 'Defense', value: player.defense, icon: Shield },
    { label: 'Gold', value: player.gold, icon: User },
  ];

  const resources = [
    { label: 'Food', value: player.food, icon: 'Food' },
    { label: 'Wood', value: player.wood, icon: 'Wood' },
    { label: 'Stone', value: player.stone, icon: 'Stone' },
    { label: 'Favor', value: player.favor, icon: 'Favor' },
  ];

  const xpProgress = (player.xp / xpNeeded) * 100;

  const getFactionBonuses = (faction: string): string[] => {
    switch (faction) {
      case 'Zeus':
        return [
          '+10% gold from Work and Quests',
          'Increased PvP damage variance (higher highs, lower lows)',
        ];
      case 'Athena':
        return [
          '+15% effective defense in combat',
          '-25% resource losses when defeated in PvP',
        ];
      case 'Ares':
        return [
          '+20% attack power in combat',
          '+10% resource losses when defeated (high risk, high reward)',
        ];
      case 'Hermes':
        return [
          '+10 turn cap (90 maximum turns)',
          '+50% health regeneration rate',
        ];
      default:
        return [];
    }
  };

  return (
    <div className="space-y-8 max-w-4xl mx-auto transition-colors duration-300">
      {/* Back Button */}
      {!isOwnProfile && (
        <button
          onClick={() => window.dispatchEvent(new CustomEvent('navigate', { detail: 'profile' }))}
          className={`flex items-center gap-2 px-4 py-2 border-2 transition-colors duration-300 ${
            theme === 'dark'
              ? 'bg-black border-yellow-500 text-yellow-500 hover:bg-yellow-900/20'
              : 'bg-white border-yellow-500 text-yellow-600 hover:bg-yellow-50'
          }`}
        >
          <ArrowLeft size={16} />
          <span>Back to Your Profile</span>
        </button>
      )}

      {/* Header */}
      <div className="text-center mb-8">
        <div className="mx-auto mb-4 inline-block">
          <CharacterSprite
            attack={player.attack}
            defense={player.defense}
            xp={player.xp}
            faction={player.faction}
            health={player.health}
            maxHealth={player.max_health}
            username={player.username}
          />
        </div>
        <div className="flex items-center justify-center gap-2 mb-2">
          <DonorEmblem tier={player.donor_tier || 'NONE'} size="small" />
          <h1 className={`text-4xl font-bold transition-colors duration-300 ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'}`}>{player.username}</h1>
        </div>
        <p className={`text-sm mb-2 transition-colors duration-300 ${theme === 'dark' ? 'text-gray-400' : 'text-gray-600'}`}>{player.player_id}</p>
        <p className={`text-lg transition-colors duration-300 ${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'}`}>{player.faction}</p>
        {clanInfo && (
          <div className={`mt-2 flex items-center justify-center gap-2 transition-colors duration-300 ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'}`}>
            <Users size={16} />
            <span className="text-sm">
              {clanInfo.name} <span className={`transition-colors duration-300 ${theme === 'dark' ? 'text-gray-600' : 'text-gray-500'}`}>[{clanInfo.role}]</span>
            </span>
          </div>
        )}
      </div>

      {/* New Player Protection Status */}
      {protectionStatus?.is_protected && (
        <div className={`bg-gradient-to-r from-blue-900/50 to-cyan-900/50 border-4 ${theme === 'dark' ? 'border-cyan-500/50' : 'border-cyan-500/60'} transition-colors duration-300`}>
          <div className={`bg-cyan-500/20 border-b-4 ${theme === 'dark' ? 'border-cyan-600/50' : 'border-cyan-600/60'} px-6 py-3 flex items-center gap-2 transition-colors duration-300`}>
            <Shield className="text-cyan-400" size={20} />
            <h2 className="text-xl font-bold text-cyan-400">New Player Protection</h2>
          </div>
          <div className={`p-6 space-y-3 ${theme === 'dark' ? 'bg-black' : 'bg-cyan-50'} transition-colors duration-300`}>
            <div className="flex items-start gap-3">
              <Shield className="text-cyan-400 mt-1" size={20} />
              <div className="flex-1">
                <p className="text-cyan-300 font-semibold mb-2">This player is currently protected!</p>
                <div className={`space-y-2 text-sm ${theme === 'dark' ? 'text-gray-400' : 'text-gray-600'} transition-colors duration-300`}>
                  <p className="flex items-start gap-2">
                    <span className="text-cyan-400">•</span>
                    <span>Cannot attack other players while protected</span>
                  </p>
                  <p className="flex items-start gap-2">
                    <span className="text-cyan-400">•</span>
                    <span>If attacked, losses are reduced by 80%</span>
                  </p>
                  <p className="flex items-start gap-2">
                    <span className="text-cyan-400">•</span>
                    <span>Attacks against protected players yield 80% less loot</span>
                  </p>
                </div>
                <div className={`mt-4 pt-4 border-t-2 ${theme === 'dark' ? 'border-cyan-900/50' : 'border-cyan-300/50'} transition-colors duration-300`}>
                  <p className={`text-xs ${theme === 'dark' ? 'text-gray-500' : 'text-gray-600'} transition-colors duration-300`}>
                    <span className="font-semibold text-cyan-400">Protection ends when:</span>
                    {' '}Player reaches Level 5 OR after 72 hours (whichever comes first)
                  </p>
                  {protectionStatus.protection_expires_at && (
                    <p className={`text-xs ${theme === 'dark' ? 'text-gray-500' : 'text-gray-600'} mt-2 transition-colors duration-300`}>
                      <span className="font-semibold text-cyan-400">Expires:</span>
                      {' '}{new Date(protectionStatus.protection_expires_at).toLocaleString()}
                    </p>
                  )}
                </div>
              </div>
            </div>
          </div>
        </div>
      )}

      {/* Clan Info */}
      {clanInfo && (
        <div className={`${theme === 'dark' ? 'bg-black' : 'bg-white'} border-4 ${theme === 'dark' ? 'border-yellow-500' : 'border-yellow-500'} transition-colors duration-300`}>
          <div className="bg-yellow-500 border-b-4 border-yellow-600 px-6 py-3 flex items-center gap-2">
            <Users className="text-black" size={20} />
            <h2 className="text-xl font-bold text-black">Clan Affiliation</h2>
          </div>
          <div className={`p-6 space-y-2 ${theme === 'dark' ? 'bg-black' : 'bg-gray-50'} transition-colors duration-300`}>
            <div className="flex items-center justify-between">
              <span className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>Clan:</span>
              <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold transition-colors duration-300`}>{clanInfo.name}</span>
            </div>
            <div className="flex items-center justify-between">
              <span className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>Type:</span>
              <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`}>{clanInfo.clan_type}</span>
            </div>
            <div className="flex items-center justify-between">
              <span className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>Role:</span>
              <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`}>{clanInfo.role}</span>
            </div>
            <div className="flex items-center justify-between">
              <span className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>Members:</span>
              <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`}>{clanInfo.member_count}/20</span>
            </div>
          </div>
        </div>
      )}

      {/* Faction Bonuses */}
      <div className={`${theme === 'dark' ? 'bg-black' : 'bg-white'} border-4 ${theme === 'dark' ? 'border-yellow-500' : 'border-yellow-500'} transition-colors duration-300`}>
        <div className="bg-yellow-500 border-b-4 border-yellow-600 px-6 py-3">
          <h2 className="text-xl font-bold text-black">
            {player.faction} Passive Bonuses
          </h2>
        </div>
        <div className={`p-6 space-y-2 ${theme === 'dark' ? 'bg-black' : 'bg-gray-50'} transition-colors duration-300`}>
          {getFactionBonuses(player.faction).map((bonus, index) => (
            <div key={index} className={`flex items-start space-x-3 ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`}>
              <span className="font-bold">•</span>
              <span className="font-medium">{bonus}</span>
            </div>
          ))}
          <p className={`text-xs ${theme === 'dark' ? 'text-gray-600' : 'text-gray-500'} mt-4 transition-colors duration-300`}>
            These bonuses are permanent and cannot be changed
          </p>
        </div>
      </div>

      {/* Character Stats */}
      <div className="space-y-4">
        <h2 className={`text-2xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mb-4 transition-colors duration-300`}>Character Stats</h2>
        <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
          {stats.map((stat) => {
            const Icon = stat.icon;

            return (
              <div
                key={stat.label}
                className={`${theme === 'dark' ? 'bg-black' : 'bg-white'} border-4 ${theme === 'dark' ? 'border-yellow-500' : 'border-yellow-500'} p-6 transition-colors duration-300`}
              >
                <div className="flex items-center justify-between mb-2">
                  <p className={`text-sm ${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>{stat.label}</p>
                  <Icon size={20} className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`} />
                </div>
                <p className={`text-2xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`}>{stat.value}</p>
              </div>
            );
          })}
        </div>
      </div>

      {/* XP Progress */}
      <div className={`${theme === 'dark' ? 'bg-black' : 'bg-white'} border-4 ${theme === 'dark' ? 'border-yellow-500' : 'border-yellow-500'} p-6 transition-colors duration-300`}>
        <div className="flex items-center justify-between mb-3">
          <h3 className={`text-lg font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`}>Experience Progress</h3>
          <span className={`text-sm ${theme === 'dark' ? 'text-gray-500' : 'text-gray-600'} transition-colors duration-300`}>{xpProgress.toFixed(1)}%</span>
        </div>
        <div className={`w-full ${theme === 'dark' ? 'bg-zinc-800' : 'bg-gray-200'} h-8 border-2 ${theme === 'dark' ? 'border-yellow-600/50' : 'border-yellow-500/50'} overflow-hidden transition-colors duration-300`}>
          <div
            className="bg-gradient-to-r from-yellow-600 to-yellow-500 h-full transition-all duration-500 flex items-center justify-center"
            style={{ width: `${Math.min(xpProgress, 100)}%` }}
          >
            {xpProgress > 10 && (
              <span className="text-xs font-bold text-black">{Math.round(xpProgress)}%</span>
            )}
          </div>
        </div>
        <p className={`text-xs ${theme === 'dark' ? 'text-gray-600' : 'text-gray-500'} mt-2 transition-colors duration-300`}>
          {player.xp} / {xpNeeded} XP to next level
        </p>
      </div>

      {/* Resources */}
      <div className="space-y-4">
        <h2 className={`text-2xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mb-4 transition-colors duration-300`}>Resources</h2>
        <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
          {resources.map((resource) => {
            return (
              <div
                key={resource.label}
                className={`${theme === 'dark' ? 'bg-black' : 'bg-white'} border-4 ${theme === 'dark' ? 'border-yellow-500' : 'border-yellow-500'} p-6 text-center transition-colors duration-300`}
              >
                <div className={`text-xl mb-2 font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`}>{resource.icon}</div>
                <p className={`text-xs ${theme === 'dark' ? 'text-gray-600' : 'text-gray-600'} mb-1 transition-colors duration-300`}>{resource.label}</p>
                <p className={`text-2xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`}>{resource.value}</p>
              </div>
            );
          })}
        </div>
      </div>

      {/* Account Info */}
      <div className={`${theme === 'dark' ? 'bg-black' : 'bg-white'} border-4 ${theme === 'dark' ? 'border-yellow-500' : 'border-yellow-500'} p-6 space-y-4 transition-colors duration-300`}>
        <h2 className={`text-lg font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mb-4 transition-colors duration-300`}>Account Information</h2>
        <InfoRow label="Player ID" value={player.player_id} theme={theme} />
        <InfoRow
          label="Member Since"
          value={new Date(player.created_at).toLocaleDateString()}
          theme={theme}
        />
        <InfoRow
          label="Last Updated"
          value={new Date(player.updated_at).toLocaleDateString()}
          theme={theme}
        />
        {isOwnProfile && <InfoRow label="Available Turns" value={player.turns.toString()} theme={theme} />}
      </div>

      {/* Gold Transfer - Only show on own profile */}
      {isOwnProfile && (
        <div className={`${theme === 'dark' ? 'bg-black' : 'bg-white'} border-4 ${theme === 'dark' ? 'border-yellow-500' : 'border-yellow-500'} transition-colors duration-300`}>
          <div className="bg-yellow-500 border-b-4 border-yellow-600 px-6 py-3 flex items-center gap-2">
            <Send className="text-black" size={20} />
            <h2 className="text-xl font-bold text-black">Transfer Gold</h2>
          </div>
          <div className={`p-6 ${theme === 'dark' ? 'bg-black' : 'bg-gray-50'} transition-colors duration-300`}>
            <form onSubmit={handleTransferGold} className="space-y-4">
              <div className="relative">
                <label className={`block text-sm font-medium ${theme === 'dark' ? 'text-gray-400' : 'text-gray-700'} mb-2 transition-colors duration-300`}>
                  Recipient Username
                </label>
                <input
                  type="text"
                  value={transferUsername}
                  onChange={(e) => handleUsernameChange(e.target.value)}
                  onBlur={() => setTimeout(() => setShowSuggestions(false), 200)}
                  onFocus={() => transferUsername.length >= 2 && usernameSuggestions.length > 0 && setShowSuggestions(true)}
                  placeholder="Start typing username..."
                  disabled={transferring}
                  className={`w-full px-4 py-3 ${theme === 'dark' ? 'bg-zinc-900 border-yellow-600/50 text-yellow-500 placeholder-gray-600' : 'bg-white border-yellow-500/50 text-gray-900 placeholder-gray-400'} border-2 focus:border-yellow-500 focus:outline-none disabled:opacity-50 transition-colors duration-300`}
                  autoComplete="off"
                />
                {showSuggestions && usernameSuggestions.length > 0 && (
                  <div className={`absolute z-10 w-full mt-1 ${theme === 'dark' ? 'bg-zinc-900 border-yellow-600/50' : 'bg-white border-yellow-500/50'} border-2 max-h-48 overflow-y-auto transition-colors duration-300`}>
                    {usernameSuggestions.map((username, index) => (
                      <button
                        key={index}
                        type="button"
                        onClick={() => selectUsername(username)}
                        className={`w-full px-4 py-2 text-left ${theme === 'dark' ? 'text-yellow-500 hover:bg-yellow-500/10 border-yellow-600/20' : 'text-gray-900 hover:bg-yellow-50 border-yellow-300/20'} transition-colors duration-300 border-b last:border-0`}
                      >
                        {username}
                      </button>
                    ))}
                  </div>
                )}
              </div>
              <div>
                <label className={`block text-sm font-medium ${theme === 'dark' ? 'text-gray-400' : 'text-gray-700'} mb-2 transition-colors duration-300`}>
                  Amount (minimum 100 gold)
                </label>
                <input
                  type="number"
                  value={transferAmount}
                  onChange={(e) => setTransferAmount(e.target.value)}
                  placeholder="100"
                  min="100"
                  disabled={transferring}
                  className={`w-full px-4 py-3 ${theme === 'dark' ? 'bg-zinc-900 border-yellow-600/50 text-yellow-500 placeholder-gray-600' : 'bg-white border-yellow-500/50 text-gray-900 placeholder-gray-400'} border-2 focus:border-yellow-500 focus:outline-none disabled:opacity-50 transition-colors duration-300`}
                />
              </div>
              <div className={`${theme === 'dark' ? 'bg-zinc-900/50 border-yellow-600/30' : 'bg-gray-100 border-yellow-500/30'} border-2 p-4 space-y-2 transition-colors duration-300`}>
                <p className={`text-sm ${theme === 'dark' ? 'text-gray-400' : 'text-gray-600'} transition-colors duration-300`}>
                  <span className={`font-semibold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`}>Transfer Fee:</span> 3% of amount (minimum 3 gold)
                </p>
                <p className={`text-sm ${theme === 'dark' ? 'text-gray-400' : 'text-gray-600'} transition-colors duration-300`}>
                  <span className={`font-semibold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`}>Minimum Transfer:</span> 100 gold
                </p>
                {transferAmount && parseInt(transferAmount) >= 100 && (
                  <div className={`pt-2 border-t ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/30'} space-y-1 transition-colors duration-300`}>
                    <p className={`text-sm ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`}>
                      Amount to transfer: <span className="font-bold">{transferAmount} gold</span>
                    </p>
                    <p className={`text-sm ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`}>
                      Transfer fee: <span className="font-bold">{Math.max(Math.floor(parseInt(transferAmount) * 0.03), 3)} gold</span>
                    </p>
                    <p className={`text-sm ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`}>
                      Recipient receives: <span className="font-bold">{parseInt(transferAmount) - Math.max(Math.floor(parseInt(transferAmount) * 0.03), 3)} gold</span>
                    </p>
                  </div>
                )}
              </div>
              <button
                type="submit"
                disabled={transferring || !transferUsername.trim() || !transferAmount}
                className="w-full px-6 py-3 bg-yellow-500 hover:bg-yellow-600 text-black font-bold transition-all duration-300 disabled:opacity-50 disabled:cursor-not-allowed flex items-center justify-center gap-2"
              >
                <Send size={20} />
                {transferring ? 'Transferring...' : 'Transfer Gold'}
              </button>
              {transferMessage && (
                <div className={`p-4 border-2 ${transferMessage.includes('failed') || transferMessage.includes('Insufficient') || transferMessage.includes('Minimum') || transferMessage.includes('not found') ? 'border-red-500 bg-red-900/20 text-red-400' : 'border-green-500 bg-green-900/20 text-green-400'} transition-colors duration-300`}>
                  {transferMessage}
                </div>
              )}
            </form>
          </div>
        </div>
      )}

      {/* Stats Summary */}
      <div className={`${theme === 'dark' ? 'bg-black' : 'bg-white'} border-4 ${theme === 'dark' ? 'border-yellow-500' : 'border-yellow-500'} p-6 transition-colors duration-300`}>
        <h2 className={`text-lg font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mb-4 transition-colors duration-300`}>Combat Summary</h2>
        <div className="grid grid-cols-2 md:grid-cols-3 gap-4">
          <SummaryStat label="Total Power" value={player.attack + player.defense} theme={theme} />
          <SummaryStat label="Attack Ratio" value={((player.attack / (player.attack + player.defense)) * 100).toFixed(1) + '%'} theme={theme} />
          <SummaryStat label="Defense Ratio" value={((player.defense / (player.attack + player.defense)) * 100).toFixed(1) + '%'} theme={theme} />
        </div>
      </div>

      {/* Profile Tips */}
      <div className={`${theme === 'dark' ? 'bg-black' : 'bg-white'} border-4 ${theme === 'dark' ? 'border-yellow-500' : 'border-yellow-500'} p-6 space-y-3 transition-colors duration-300`}>
        <h3 className={`text-lg font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`}>Tips for Success</h3>
        <ul className={`space-y-2 text-sm ${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>
          <li className="flex items-start space-x-3">
            <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold transition-colors duration-300`}>•</span>
            <span>Balance your attack and defense to become a formidable warrior.</span>
          </li>
          <li className="flex items-start space-x-3">
            <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold transition-colors duration-300`}>•</span>
            <span>Accumulate resources by gathering and completing quests.</span>
          </li>
          <li className="flex items-start space-x-3">
            <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold transition-colors duration-300`}>•</span>
            <span>Higher levels unlock more powerful abilities and better rewards.</span>
          </li>
          <li className="flex items-start space-x-3">
            <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold transition-colors duration-300`}>•</span>
            <span>Use turns wisely - they regenerate but are limited.</span>
          </li>
          <li className="flex items-start space-x-3">
            <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold transition-colors duration-300`}>•</span>
            <span>Engage in PvP combat when you feel ready to test your strength.</span>
          </li>
        </ul>
      </div>
    </div>
  );
}

interface InfoRowProps {
  label: string;
  value: string;
  theme: 'light' | 'dark';
}

function InfoRow({ label, value, theme }: InfoRowProps) {
  return (
    <div className={`flex items-center justify-between py-2 border-b-2 ${theme === 'dark' ? 'border-yellow-900/30' : 'border-yellow-500/30'} last:border-b-0 transition-colors duration-300`}>
      <span className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>{label}</span>
      <span className={`font-mono ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} text-sm break-all transition-colors duration-300`}>{value}</span>
    </div>
  );
}

interface SummaryStatProps {
  label: string;
  value: string | number;
  theme: 'light' | 'dark';
}

function SummaryStat({ label, value, theme }: SummaryStatProps) {
  return (
    <div className={`${theme === 'dark' ? 'bg-zinc-900/50 border-yellow-600/50' : 'bg-gray-100 border-yellow-500/50'} border-2 p-4 text-center transition-colors duration-300`}>
      <p className={`text-xs ${theme === 'dark' ? 'text-gray-600' : 'text-gray-600'} mb-1 transition-colors duration-300`}>{label}</p>
      <p className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`}>
        {value}
      </p>
    </div>
  );
}
