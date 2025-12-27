import { useState, useEffect } from 'react';
import { useAuth } from '../contexts/AuthContext';
import { useTheme } from '../contexts/ThemeContext';
import { supabase, Player, BattleLog } from '../lib/supabase';

interface PvPResult {
  success: boolean;
  resultText: string;
  targetName?: string;
  rewards?: Record<string, number>;
}

type FilterType = 'all' | 'wins' | 'losses';

export default function PvP() {
  const { player, refreshPlayer } = useAuth();
  const { theme } = useTheme();
  const [targets, setTargets] = useState<Player[]>([]);
  const [filteredTargets, setFilteredTargets] = useState<Player[]>([]);
  const [loading, setLoading] = useState(false);
  const [searchLoading, setSearchLoading] = useState(true);
  const [result, setResult] = useState<PvPResult | null>(null);
  const [searchLevel, setSearchLevel] = useState('');
  const [battles, setBattles] = useState<BattleLog[]>([]);
  const [filter, setFilter] = useState<FilterType>('all');
  const [filteredBattles, setFilteredBattles] = useState<BattleLog[]>([]);
  const [showBattleLog, setShowBattleLog] = useState(false);
  const [isProtected, setIsProtected] = useState(false);
  const [protectionExpiresAt, setProtectionExpiresAt] = useState<string | null>(null);
  const [targetProtectionStatus, setTargetProtectionStatus] = useState<Record<string, { is_protected: boolean, protection_expires_at: string | null }>>({});
  const [targetIncapacitationStatus, setTargetIncapacitationStatus] = useState<Record<string, { is_incapacitated: boolean, incapacitated_until: string | null }>>({});
  const [targetClanNames, setTargetClanNames] = useState<Record<string, string>>({});
  const [recentAttacks, setRecentAttacks] = useState<number>(0);
  const [lastAttacker, setLastAttacker] = useState<string | null>(null);
  const [lastAttackTime, setLastAttackTime] = useState<string | null>(null);
  const [showAttackNotification, setShowAttackNotification] = useState(false);
  const [showAllBattles, setShowAllBattles] = useState(false);
  const [playerIncapacitated, setPlayerIncapacitated] = useState(false);
  const [playerIncapacitatedUntil, setPlayerIncapacitatedUntil] = useState<string | null>(null);

  useEffect(() => {
    if (player) {
      refreshPlayer();
      loadTargets();
      fetchBattles();
      loadProtectionStatus();
      checkRecentAttacks();
      checkPlayerIncapacitation();

      const interval = setInterval(() => {
        refreshPlayer();
        checkPlayerIncapacitation();
      }, 30000);

      return () => clearInterval(interval);
    }
  }, [player?.id]);

  const checkPlayerIncapacitation = () => {
    if (!player) return;

    const isIncapacitated = player.incapacitated_until && new Date(player.incapacitated_until) > new Date();
    setPlayerIncapacitated(isIncapacitated);
    setPlayerIncapacitatedUntil(player.incapacitated_until || null);
  };

  const checkRecentAttacks = async () => {
    if (!player) return;

    try {
      const oneDayAgo = new Date(Date.now() - 24 * 60 * 60 * 1000).toISOString();
      const { data, error } = await supabase
        .from('battle_logs')
        .select('*')
        .eq('defender_id', player.id)
        .gte('created_at', oneDayAgo)
        .order('created_at', { ascending: false });

      if (error) throw error;

      if (data && data.length > 0) {
        const mostRecentAttackTime = data[0].created_at;
        const dismissedAttackTime = localStorage.getItem(`pvp_dismissed_${player.id}`);

        setRecentAttacks(data.length);
        setLastAttacker(data[0].attacker_username);
        setLastAttackTime(mostRecentAttackTime);

        if (!dismissedAttackTime || new Date(mostRecentAttackTime) > new Date(dismissedAttackTime)) {
          setShowAttackNotification(true);
        } else {
          setShowAttackNotification(false);
        }
      } else {
        setRecentAttacks(0);
        setLastAttacker(null);
        setLastAttackTime(null);
        setShowAttackNotification(false);
      }
    } catch (error) {
      console.error('Failed to check recent attacks:', error);
    }
  };

  useEffect(() => {
    filterTargets();
  }, [targets, searchLevel]);

  useEffect(() => {
    checkPlayerIncapacitation();
  }, [player?.incapacitated_until]);

  useEffect(() => {
    if (showAllBattles) {
      // When showing all battles, don't apply win/loss filters
      setFilteredBattles(battles);
    } else if (filter === 'all') {
      setFilteredBattles(battles);
    } else if (filter === 'wins') {
      setFilteredBattles(battles.filter(b => b.winner_id === player?.id));
    } else {
      setFilteredBattles(battles.filter(b => b.winner_id !== player?.id));
    }
  }, [filter, battles, player?.id, showAllBattles]);

  const loadProtectionStatus = async () => {
    if (!player) return;

    try {
      const { data, error } = await supabase.rpc('get_protection_status', {
        player_user_id: player.id
      });

      if (error) throw error;

      if (data && data.length > 0) {
        setIsProtected(data[0].is_protected);
        setProtectionExpiresAt(data[0].protection_expires_at);
      } else {
        setIsProtected(false);
        setProtectionExpiresAt(null);
      }
    } catch (error) {
      console.error('Failed to load protection status:', error);
      setIsProtected(false);
      setProtectionExpiresAt(null);
    }
  };

  const loadTargets = async () => {
    if (!player) return;

    try {
      setSearchLoading(true);
      const { data, error } = await supabase
        .from('players')
        .select('*')
        .neq('id', player.id)
        .order('level', { ascending: false })
        .limit(50);

      if (error) throw error;
      setTargets(data || []);
      setFilteredTargets(data || []);

      if (data) {
        const protectionStatuses: Record<string, { is_protected: boolean, protection_expires_at: string | null }> = {};
        const incapacitationStatuses: Record<string, { is_incapacitated: boolean, incapacitated_until: string | null }> = {};
        const clanNames: Record<string, string> = {};

        for (const target of data) {
          const { data: statusData } = await supabase.rpc('get_protection_status', {
            player_user_id: target.id,
          });
          if (statusData && statusData.length > 0) {
            protectionStatuses[target.id] = {
              is_protected: statusData[0].is_protected,
              protection_expires_at: statusData[0].protection_expires_at
            };
          } else {
            protectionStatuses[target.id] = { is_protected: false, protection_expires_at: null };
          }

          const isIncapacitated = target.incapacitated_until && new Date(target.incapacitated_until) > new Date();
          incapacitationStatuses[target.id] = {
            is_incapacitated: isIncapacitated,
            incapacitated_until: target.incapacitated_until
          };

          const { data: clanData } = await supabase
            .from('clan_members')
            .select('clan_id, clans(name)')
            .eq('player_id', target.id)
            .single();

          if (clanData && clanData.clans) {
            clanNames[target.id] = (clanData.clans as any).name;
          }
        }

        setTargetProtectionStatus(protectionStatuses);
        setTargetIncapacitationStatus(incapacitationStatuses);
        setTargetClanNames(clanNames);
      }
    } catch (error) {
      console.error('Failed to load targets:', error);
    } finally {
      setSearchLoading(false);
    }
  };

  const fetchBattles = async (fetchAll: boolean = false) => {
    if (!player) return;

    try {
      let query = supabase
        .from('battle_logs')
        .select('*')
        .order('created_at', { ascending: false })
        .limit(1000);

      // If not fetching all battles, filter to only player's battles
      if (!fetchAll) {
        query = query.or(`attacker_id.eq.${player.id},defender_id.eq.${player.id}`);
      }

      const { data, error } = await query;

      if (error) throw error;
      setBattles(data || []);
    } catch (error) {
      console.error('Failed to fetch battles:', error);
    }
  };

  useEffect(() => {
    if (player && showBattleLog) {
      fetchBattles(showAllBattles);
    }
  }, [showAllBattles, showBattleLog, player?.id]);

  const canRetaliate = (targetId: string): boolean => {
    if (!player || !player.last_attacked_by || !player.last_attacked_at) return false;
    if (player.last_attacked_by !== targetId) return false;

    const attackedAt = new Date(player.last_attacked_at);
    const now = new Date();
    const hoursSince = (now.getTime() - attackedAt.getTime()) / (1000 * 60 * 60);

    return hoursSince < 2;
  };

  const getRetaliationTimeLeft = (): string | null => {
    if (!player || !player.last_attacked_by || !player.last_attacked_at) return null;

    const attackedAt = new Date(player.last_attacked_at);
    const now = new Date();
    const hoursSince = (now.getTime() - attackedAt.getTime()) / (1000 * 60 * 60);

    if (hoursSince >= 2) return null;

    const minutesLeft = Math.floor((2 - hoursSince) * 60);
    return `${minutesLeft}m`;
  };

  const filterTargets = () => {
    let filtered = targets;

    if (searchLevel) {
      const searchLevelNum = parseInt(searchLevel);
      filtered = filtered.filter((t) => t.level === searchLevelNum);
    }

    setFilteredTargets(filtered);
  };

  const handleAttack = async (targetId: string) => {
    if (!player) return;

    setLoading(true);
    setResult(null);

    try {
      const { data, error } = await supabase.rpc('action_pvp_attack', {
        p_attacker_id: player.id,
        p_target_id: targetId,
      });

      if (error) throw error;

      const targetPlayer = targets.find((t) => t.id === targetId);

      console.log('PvP Response:', data);

      setResult({
        success: data.error === undefined,
        resultText: data.error || data.resultText || data.resulttext || data.result_text || 'Battle completed!',
        targetName: targetPlayer?.username,
        rewards: data.rewards,
      });

      await refreshPlayer();
      await fetchBattles();
    } catch (error: any) {
      setResult({
        success: false,
        resultText: `ERROR: ${error.message}`,
      });
    } finally {
      setLoading(false);
    }
  };

  if (!player) return null;

  const stats = {
    totalBattles: battles.length,
    wins: battles.filter(b => b.winner_id === player.id).length,
    losses: battles.filter(b => b.winner_id !== player.id).length,
    winRate:
      battles.length > 0
        ? ((battles.filter(b => b.winner_id === player.id).length / battles.length) * 100).toFixed(1)
        : '0',
  };

  return (
    <div className="min-h-screen transition-colors duration-300">
      <div className={`${theme === 'dark' ? 'bg-black' : 'bg-white'} border-b-4 ${theme === 'dark' ? 'border-yellow-500' : 'border-yellow-600'} p-3 mb-4 transition-colors duration-300`}>
        <div className="max-w-7xl mx-auto">
          <h1 className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold font-sans transition-colors duration-300`}>PVP ARENA</h1>
        </div>
      </div>

      <div className="max-w-7xl mx-auto px-4">
        {showAttackNotification && recentAttacks > 0 && (
          <div className={`mb-4 ${theme === 'dark' ? 'bg-red-950' : 'bg-red-100'} border-4 border-red-500 transition-colors duration-300`}>
            <div className="flex items-center justify-between p-3">
              <div>
                <h3 className={`${theme === 'dark' ? 'text-red-400' : 'text-red-700'} font-bold text-sm transition-colors duration-300`}>
                  ⚠️ YOU WERE ATTACKED!
                </h3>
                <p className={`${theme === 'dark' ? 'text-red-300' : 'text-red-600'} text-xs mt-1 transition-colors duration-300`}>
                  {recentAttacks === 1
                    ? `${lastAttacker} attacked you in the last 24 hours!`
                    : `You were attacked ${recentAttacks} times in the last 24 hours! (Most recent: ${lastAttacker})`
                  }
                </p>
                <button
                  onClick={() => setShowBattleLog(true)}
                  className="mt-2 px-3 py-1 text-xs bg-red-500 hover:bg-red-600 border-2 border-red-600 text-white font-bold transition-colors duration-300"
                >
                  [View Battle Log]
                </button>
              </div>
              <button
                onClick={() => {
                  if (player && lastAttackTime) {
                    localStorage.setItem(`pvp_dismissed_${player.id}`, lastAttackTime);
                  }
                  setShowAttackNotification(false);
                }}
                className={`${theme === 'dark' ? 'text-red-400 hover:text-red-300' : 'text-red-600 hover:text-red-500'} font-bold text-xl transition-colors duration-300`}
              >
                ×
              </button>
            </div>
          </div>
        )}

        <div className="flex gap-2 mb-4">
          <button
            onClick={() => setShowBattleLog(false)}
            className={`px-4 py-2 text-sm border-2 font-bold transition-all transition-colors duration-300 ${
              !showBattleLog
                ? 'bg-yellow-500 border-yellow-600 text-black'
                : `${theme === 'dark' ? 'bg-black border-yellow-600/50 text-yellow-500' : 'bg-white border-yellow-500/40 text-yellow-600'} hover:border-yellow-500`
            }`}
          >
            [Attack Targets]
          </button>
          <button
            onClick={() => setShowBattleLog(true)}
            className={`px-4 py-2 text-sm border-2 font-bold transition-all transition-colors duration-300 ${
              showBattleLog
                ? 'bg-yellow-500 border-yellow-600 text-black'
                : `${theme === 'dark' ? 'bg-black border-yellow-600/50 text-yellow-500' : 'bg-white border-yellow-500/40 text-yellow-600'} hover:border-yellow-500`
            }`}
          >
            [Battle Log] ({stats.totalBattles})
          </button>
        </div>

        {showBattleLog ? (
          <div>
            <div className="grid grid-cols-1 md:grid-cols-4 gap-4 mb-4">
              <div className={`${theme === 'dark' ? 'bg-black' : 'bg-white'} border-4 ${theme === 'dark' ? 'border-yellow-500' : 'border-yellow-600'} transition-colors duration-300`}>
                <div className="bg-yellow-500 border-b-4 border-yellow-600 px-3 py-2 transition-colors duration-300">
                  <h3 className="text-black font-bold text-xs font-sans">TOTAL</h3>
                </div>
                <div className="p-3 text-center">
                  <div className={`text-2xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`}>{stats.totalBattles}</div>
                </div>
              </div>
              <div className={`${theme === 'dark' ? 'bg-black' : 'bg-white'} border-4 ${theme === 'dark' ? 'border-yellow-500' : 'border-yellow-600'} transition-colors duration-300`}>
                <div className="bg-yellow-500 border-b-4 border-yellow-600 px-3 py-2 transition-colors duration-300">
                  <h3 className="text-black font-bold text-xs font-sans">VICTORIES</h3>
                </div>
                <div className="p-3 text-center">
                  <div className={`text-2xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`}>{stats.wins}</div>
                </div>
              </div>
              <div className={`${theme === 'dark' ? 'bg-black' : 'bg-white'} border-4 ${theme === 'dark' ? 'border-yellow-500' : 'border-yellow-600'} transition-colors duration-300`}>
                <div className="bg-yellow-500 border-b-4 border-yellow-600 px-3 py-2 transition-colors duration-300">
                  <h3 className="text-black font-bold text-xs font-sans">DEFEATS</h3>
                </div>
                <div className="p-3 text-center">
                  <div className={`text-2xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`}>{stats.losses}</div>
                </div>
              </div>
              <div className={`${theme === 'dark' ? 'bg-black' : 'bg-white'} border-4 ${theme === 'dark' ? 'border-yellow-500' : 'border-yellow-600'} transition-colors duration-300`}>
                <div className="bg-yellow-500 border-b-4 border-yellow-600 px-3 py-2 transition-colors duration-300">
                  <h3 className="text-black font-bold text-xs font-sans">WIN RATE</h3>
                </div>
                <div className="p-3 text-center">
                  <div className={`text-2xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`}>{stats.winRate}%</div>
                </div>
              </div>
            </div>

            <div className="flex flex-wrap gap-2 mb-4">
              <button
                onClick={() => setShowAllBattles(false)}
                className={`px-3 py-2 text-xs border-2 transition-colors duration-300 ${
                  !showAllBattles
                    ? 'bg-yellow-500 border-yellow-600 text-black font-bold'
                    : `${theme === 'dark' ? 'bg-black border-yellow-600/50 text-yellow-500' : 'bg-white border-yellow-500/40 text-yellow-600'} hover:border-yellow-500`
                }`}
              >
                [My Battles]
              </button>
              <button
                onClick={() => setShowAllBattles(true)}
                className={`px-3 py-2 text-xs border-2 transition-colors duration-300 ${
                  showAllBattles
                    ? 'bg-yellow-500 border-yellow-600 text-black font-bold'
                    : `${theme === 'dark' ? 'bg-black border-yellow-600/50 text-yellow-500' : 'bg-white border-yellow-500/40 text-yellow-600'} hover:border-yellow-500`
                }`}
              >
                [All Battles]
              </button>

              {!showAllBattles && (
                <>
                  <div className="w-px bg-yellow-600/30"></div>
                  <button
                    onClick={() => setFilter('all')}
                    className={`px-3 py-2 text-xs border-2 transition-colors duration-300 ${
                      filter === 'all'
                        ? 'bg-yellow-500 border-yellow-600 text-black font-bold'
                        : `${theme === 'dark' ? 'bg-black border-yellow-600/50 text-yellow-500' : 'bg-white border-yellow-500/40 text-yellow-600'} hover:border-yellow-500`
                    }`}
                  >
                    [All]
                  </button>
                  <button
                    onClick={() => setFilter('wins')}
                    className={`px-3 py-2 text-xs border-2 transition-colors duration-300 ${
                      filter === 'wins'
                        ? 'bg-yellow-500 border-yellow-600 text-black font-bold'
                        : `${theme === 'dark' ? 'bg-black border-yellow-600/50 text-yellow-500' : 'bg-white border-yellow-500/40 text-yellow-600'} hover:border-yellow-500`
                    }`}
                  >
                    [Wins: {stats.wins}]
                  </button>
                  <button
                    onClick={() => setFilter('losses')}
                    className={`px-3 py-2 text-xs border-2 transition-colors duration-300 ${
                      filter === 'losses'
                        ? 'bg-yellow-500 border-yellow-600 text-black font-bold'
                        : `${theme === 'dark' ? 'bg-black border-yellow-600/50 text-yellow-500' : 'bg-white border-yellow-500/40 text-yellow-600'} hover:border-yellow-500`
                    }`}
                  >
                    [Losses: {stats.losses}]
                  </button>
                </>
              )}
            </div>

            <div className={`${theme === 'dark' ? 'bg-black' : 'bg-white'} border-4 ${theme === 'dark' ? 'border-yellow-500' : 'border-yellow-600'} transition-colors duration-300`}>
              <div className="bg-yellow-500 border-b-4 border-yellow-600 px-3 py-2 transition-colors duration-300">
                <h3 className="text-black font-bold text-sm font-sans">BATTLE HISTORY</h3>
              </div>
              <div className="divide-y-2 divide-yellow-900/30 max-h-[600px] overflow-y-auto">
                {filteredBattles.length === 0 ? (
                  <div className={`text-center py-12 ${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} text-sm transition-colors duration-300`}>
                    {showAllBattles ? 'No battles in the arena yet.' : filter === 'all' ? 'No battles yet. Start your PvP journey!' : 'No battles match filter.'}
                  </div>
                ) : (
                  filteredBattles.map((battle) => (
                    <BattleCard key={battle.id} battle={battle} currentPlayerId={player.id} theme={theme} showAllMode={showAllBattles} />
                  ))
                )}
              </div>
            </div>
          </div>
        ) : (
          <div className="grid grid-cols-1 lg:grid-cols-3 gap-4">
          <div className="space-y-4">
            {playerIncapacitated && playerIncapacitatedUntil && (
              <div className="bg-gradient-to-r from-red-900/50 to-red-900/50 border-4 border-red-500 transition-colors duration-300">
                <div className="bg-red-500/20 border-b-4 border-red-600/50 px-3 py-2 transition-colors duration-300">
                  <h3 className="text-red-400 font-bold text-sm font-sans">INCAPACITATED</h3>
                </div>
                <div className="p-3 space-y-2 text-xs">
                  <p className="text-red-300 font-semibold">You are critically wounded!</p>
                  <p className={`${theme === 'dark' ? 'text-gray-400' : 'text-gray-600'} transition-colors duration-300`}>You cannot attack other players while incapacitated.</p>
                  <p className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} text-xs transition-colors duration-300`}>
                    Recovery time: {new Date(playerIncapacitatedUntil).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })}
                    <br/>({Math.ceil((new Date(playerIncapacitatedUntil).getTime() - new Date().getTime()) / 60000)} minutes remaining)
                  </p>
                </div>
              </div>
            )}

            {isProtected && (
              <div className="bg-gradient-to-r from-blue-900/50 to-cyan-900/50 border-4 border-cyan-500/50 transition-colors duration-300">
                <div className="bg-cyan-500/20 border-b-4 border-cyan-600/50 px-3 py-2 transition-colors duration-300">
                  <h3 className="text-cyan-400 font-bold text-sm font-sans">NEW PLAYER PROTECTION</h3>
                </div>
                <div className="p-3 space-y-2 text-xs">
                  <p className="text-cyan-300 font-semibold">You are protected!</p>
                  <p className={`${theme === 'dark' ? 'text-gray-400' : 'text-gray-600'} transition-colors duration-300`}>You cannot attack other players while protected.</p>
                  <p className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} text-xs transition-colors duration-300`}>
                    Protection ends 72 hours after account creation
                    {protectionExpiresAt && (
                      <><br/>Expires: {new Date(protectionExpiresAt).toLocaleString()}</>
                    )}
                  </p>
                </div>
              </div>
            )}

            <div className={`${theme === 'dark' ? 'bg-black' : 'bg-white'} border-4 ${theme === 'dark' ? 'border-yellow-500' : 'border-yellow-600'} transition-colors duration-300`}>
              <div className="bg-yellow-500 border-b-4 border-yellow-600 px-3 py-2 transition-colors duration-300">
                <h3 className="text-black font-bold text-sm font-sans">YOUR STATS</h3>
              </div>
              <div className="p-4 space-y-2 text-sm">
                <div className="flex justify-between">
                  <span className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>Level:</span>
                  <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold transition-colors duration-300`}>{player.level}</span>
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
                  <span className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>Turns:</span>
                  <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold transition-colors duration-300`}>{player.turns}</span>
                </div>
              </div>
            </div>

            <div className={`${theme === 'dark' ? 'bg-black' : 'bg-white'} border-4 ${theme === 'dark' ? 'border-yellow-500' : 'border-yellow-600'} transition-colors duration-300`}>
              <div className="bg-yellow-500 border-b-4 border-yellow-600 px-3 py-2 transition-colors duration-300">
                <h3 className="text-black font-bold text-sm font-sans">SEARCH</h3>
              </div>
              <div className="p-3 space-y-2">
                <input
                  type="number"
                  placeholder="Level filter..."
                  value={searchLevel}
                  onChange={(e) => setSearchLevel(e.target.value)}
                  className={`w-full ${theme === 'dark' ? 'bg-black border-2 border-yellow-500 text-yellow-500 placeholder-gray-600' : 'bg-white border-2 border-yellow-600 text-yellow-600 placeholder-gray-700'} px-3 py-2 text-sm focus:outline-none focus:border-yellow-400 transition-colors duration-300`}
                />
                <button
                  onClick={() => setSearchLevel('')}
                  className={`w-full ${theme === 'dark' ? 'bg-black hover:bg-yellow-900 text-yellow-500' : 'bg-white hover:bg-yellow-50 text-yellow-600'} px-3 py-2 border-2 ${theme === 'dark' ? 'border-yellow-500' : 'border-yellow-600'} text-sm font-medium transition-colors duration-300`}
                >
                  [Clear Filter]
                </button>
                <div className={`text-xs ${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} pt-2 transition-colors duration-300`}>
                  {filteredTargets.length} targets found
                </div>
              </div>
            </div>

            <div className={`${theme === 'dark' ? 'bg-black' : 'bg-white'} border-4 ${theme === 'dark' ? 'border-yellow-500' : 'border-yellow-600'} transition-colors duration-300`}>
              <div className="bg-yellow-500 border-b-4 border-yellow-600 px-3 py-2 transition-colors duration-300">
                <h3 className="text-black font-bold text-sm font-sans">INFO</h3>
              </div>
              <div className={`p-3 text-xs ${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} space-y-1 transition-colors duration-300`}>
                <p>• Attacks cost 6 turns</p>
                <p>• Winner steals gold and resources</p>
                <p>• Both fighters take health damage</p>
                <p>• Health reaches 0 = incapacitated 1 hour</p>
                <p>• Cannot attack incapacitated players</p>
                <p>• Retaliate within 2h for +10% power</p>
                {player.faction === 'Zeus' && <p className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`}>• Zeus: High variance combat</p>}
                {player.faction === 'Athena' && <p className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`}>• Athena: +15% defense, -25% losses</p>}
                {player.faction === 'Ares' && <p className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`}>• Ares: +20% attack, +10% losses</p>}
              </div>
            </div>

            {player.last_attacked_by && getRetaliationTimeLeft() && (
              <div className="bg-red-950 border-4 border-red-500 transition-colors duration-300">
                <div className="bg-red-500 border-b-4 border-red-600 px-3 py-2 transition-colors duration-300">
                  <h3 className="text-black font-bold text-sm font-sans">REVENGE AVAILABLE</h3>
                </div>
                <div className="p-3 text-xs text-red-400 space-y-1">
                  <p>You were recently attacked!</p>
                  <p className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold transition-colors duration-300`}>+10% combat power vs your attacker</p>
                  <p>Time remaining: {getRetaliationTimeLeft()}</p>
                </div>
              </div>
            )}
          </div>

          <div className="lg:col-span-2 space-y-4">
            {result && (
              <div className="bg-yellow-900/20 border-4 border-yellow-500 transition-colors duration-300">
                <div className="bg-yellow-500 border-b-4 border-yellow-600 px-3 py-2 transition-colors duration-300">
                  <h3 className="text-black font-bold text-sm font-sans">
                    {result.success ? '[VICTORY]' : '[DEFEAT]'} {result.targetName && `vs ${result.targetName}`}
                  </h3>
                </div>
                <div className="p-4">
                  <pre className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} text-xs whitespace-pre-wrap leading-relaxed font-mono transition-colors duration-300`}>
{result.resultText.replace(/\\n/g, '\n')}
                  </pre>
                </div>
              </div>
            )}

            <div className={`${theme === 'dark' ? 'bg-black' : 'bg-white'} border-4 ${theme === 'dark' ? 'border-yellow-500' : 'border-yellow-600'} transition-colors duration-300`}>
              <div className="bg-yellow-500 border-b-4 border-yellow-600 px-3 py-2 transition-colors duration-300">
                <h3 className="text-black font-bold text-sm font-sans">AVAILABLE TARGETS</h3>
              </div>
              <div className="p-3 space-y-2 max-h-96 overflow-y-auto">
                {searchLoading ? (
                  <div className={`text-center ${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} py-8 text-sm transition-colors duration-300`}>Loading...</div>
                ) : filteredTargets.length === 0 ? (
                  <div className={`text-center ${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} py-8 text-sm transition-colors duration-300`}>No targets found</div>
                ) : (
                  filteredTargets.map((target) => {
                    const isIncapacitated = targetIncapacitationStatus[target.id]?.is_incapacitated;
                    const incapacitatedUntil = targetIncapacitationStatus[target.id]?.incapacitated_until;

                    return (
                      <div
                        key={target.id}
                        className={`bg-yellow-900/10 p-3 transition-colors duration-300 ${
                          isIncapacitated
                            ? 'border-2 border-red-500 opacity-60'
                            : targetProtectionStatus[target.id]?.is_protected
                            ? 'border-2 border-cyan-500/50'
                            : canRetaliate(target.id)
                            ? 'border-4 border-red-500'
                            : 'border-2 border-yellow-700'
                        }`}
                      >
                      <div className="flex items-start justify-between mb-2">
                        <div className="text-sm">
                          <div className="flex items-center gap-2">
                            <button
                              onClick={(e) => {
                                e.stopPropagation();
                                window.dispatchEvent(new CustomEvent('navigate', {
                                  detail: { page: 'profile', params: { playerId: target.id } }
                                }));
                              }}
                              className={`${theme === 'dark' ? 'text-yellow-500 hover:text-yellow-400' : 'text-gray-900 hover:text-gray-700'} font-bold transition-colors duration-300`}
                            >
                              {target.username}
                              {targetClanNames[target.id] && (
                                <span className={`ml-1 ${theme === 'dark' ? 'text-yellow-600' : 'text-gray-600'} text-xs transition-colors duration-300`}>
                                  [{targetClanNames[target.id]}]
                                </span>
                              )}
                            </button>
                            {isIncapacitated && (
                              <span className="text-red-500 text-xs font-bold">[INCAPACITATED]</span>
                            )}
                            {!isIncapacitated && canRetaliate(target.id) && (
                              <span className="text-red-500 text-xs font-bold">[REVENGE]</span>
                            )}
                            {targetProtectionStatus[target.id]?.is_protected && (
                              <span className="text-cyan-400 text-xs font-bold">[PROTECTED]</span>
                            )}
                          </div>
                          <div className={`text-xs ${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} transition-colors duration-300`}>{target.faction}</div>
                        </div>
                        <button
                          onClick={() => handleAttack(target.id)}
                          disabled={loading || player.turns < 6 || isProtected || playerIncapacitated || isIncapacitated}
                          className={`px-3 py-1 text-xs font-bold disabled:opacity-50 border-2 transition-colors duration-300 ${
                            isIncapacitated
                              ? 'bg-gray-700 border-gray-600 text-gray-400'
                              : canRetaliate(target.id)
                              ? 'bg-red-500 hover:bg-red-600 border-red-600 text-white'
                              : 'bg-yellow-500 hover:bg-yellow-600 border-yellow-600 text-black'
                          }`}
                        >
                          {isIncapacitated ? '[DOWN]' : loading ? 'ATTACKING...' : canRetaliate(target.id) ? '[REVENGE]' : '[ATTACK]'}
                        </button>
                      </div>
                      <div className="grid grid-cols-4 gap-2 text-xs">
                        <div>
                          <span className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} transition-colors duration-300`}>Lv:</span>
                          <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} ml-1 font-bold transition-colors duration-300`}>{target.level}</span>
                        </div>
                        <div>
                          <span className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} transition-colors duration-300`}>ATK:</span>
                          <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} ml-1 font-bold transition-colors duration-300`}>{target.attack}</span>
                        </div>
                        <div>
                          <span className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} transition-colors duration-300`}>DEF:</span>
                          <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} ml-1 font-bold transition-colors duration-300`}>{target.defense}</span>
                        </div>
                        <div>
                          <span className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} transition-colors duration-300`}>Gold:</span>
                          <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} ml-1 font-bold transition-colors duration-300`}>{target.gold}</span>
                        </div>
                      </div>
                      {isIncapacitated && incapacitatedUntil && (
                        <div className="mt-2 pt-2 border-t border-red-900/50">
                          <p className="text-xs text-red-400 font-bold">
                            Player is unconscious and critically wounded!
                            <br/>Cannot be attacked until: {new Date(incapacitatedUntil).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })}
                            <br/><span className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>({Math.ceil((new Date(incapacitatedUntil).getTime() - new Date().getTime()) / 60000)} minutes remaining)</span>
                          </p>
                        </div>
                      )}
                      {!isIncapacitated && targetProtectionStatus[target.id]?.is_protected && (
                        <div className="mt-2 pt-2 border-t border-cyan-900/50">
                          <p className="text-xs text-cyan-400">
                            Protected player: 80% reduced loot if attacked
                            {targetProtectionStatus[target.id]?.protection_expires_at && (
                              <><br/>Protection expires: {new Date(targetProtectionStatus[target.id]!.protection_expires_at!).toLocaleString()}</>
                            )}
                          </p>
                        </div>
                      )}
                    </div>
                    );
                  })
                )}
              </div>
            </div>
          </div>
        </div>
        )}
      </div>
    </div>
  );
}

interface BattleCardProps {
  battle: BattleLog;
  currentPlayerId: string;
  theme: 'light' | 'dark';
  showAllMode?: boolean;
}

function BattleCard({ battle, currentPlayerId, theme, showAllMode = false }: BattleCardProps) {
  const isWinner = battle.winner_id === currentPlayerId;
  const wasAttacker = battle.attacker_id === currentPlayerId;
  const opponent = wasAttacker ? battle.defender_username : battle.attacker_username;
  const opponentId = wasAttacker ? battle.defender_id : battle.attacker_id;
  const myPower = wasAttacker ? battle.attacker_power : battle.defender_power;
  const opponentPower = wasAttacker ? battle.defender_power : battle.attacker_power;

  // For "All Battles" view, show attacker vs defender
  const isPlayerInvolved = battle.attacker_id === currentPlayerId || battle.defender_id === currentPlayerId;

  const goldAmount = battle.gold_stolen || 0;
  const foodAmount = battle.food_stolen || 0;
  const woodAmount = battle.wood_stolen || 0;
  const stoneAmount = battle.stone_stolen || 0;
  const anyLoot = goldAmount > 0 || foodAmount > 0 || woodAmount > 0 || stoneAmount > 0;

  const formatDate = (dateString: string) => {
    const date = new Date(dateString);
    return date.toLocaleDateString() + ' ' + date.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
  };

  const renderLootSection = () => {
    if (isWinner && anyLoot) {
      return (
        <div className="bg-yellow-900/30 border-2 border-yellow-500/50 p-2 mt-2 transition-colors duration-300">
          <div className={`text-xs ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold transition-colors duration-300`}>
            Stolen:
            {goldAmount > 0 && <span className="ml-2">Gold: {goldAmount}</span>}
            {foodAmount > 0 && <span className="ml-2">Food: {foodAmount}</span>}
            {woodAmount > 0 && <span className="ml-2">Wood: {woodAmount}</span>}
            {stoneAmount > 0 && <span className="ml-2">Stone: {stoneAmount}</span>}
          </div>
        </div>
      );
    }

    if (!isWinner && !wasAttacker && anyLoot) {
      return (
        <div className="bg-red-900/30 border-2 border-red-500/50 p-2 mt-2 transition-colors duration-300">
          <div className="text-xs text-red-400 font-bold">
            Lost:
            {goldAmount > 0 && <span className="ml-2">Gold: {goldAmount}</span>}
            {foodAmount > 0 && <span className="ml-2">Food: {foodAmount}</span>}
            {woodAmount > 0 && <span className="ml-2">Wood: {woodAmount}</span>}
            {stoneAmount > 0 && <span className="ml-2">Stone: {stoneAmount}</span>}
          </div>
        </div>
      );
    }

    if (!isWinner && wasAttacker) {
      return (
        <div className="bg-gray-900/30 border-2 border-gray-600/50 p-2 mt-2 transition-colors duration-300">
          <div className={`text-xs ${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} font-bold transition-colors duration-300`}>
            Attack failed - no resources stolen
          </div>
        </div>
      );
    }

    return null;
  };

  if (showAllMode) {
    // Show all battles view
    const attackerWon = battle.winner_id === battle.attacker_id;

    return (
      <div className={`p-3 ${theme === 'dark' ? 'bg-zinc-900/30 hover:bg-yellow-900/20' : 'bg-gray-50 hover:bg-yellow-50'} transition-colors duration-300 ${isPlayerInvolved ? 'border-l-4 border-yellow-500' : ''}`}>
        <div className="flex items-start justify-between mb-2">
          <div className="flex-1">
            <div className="flex items-center space-x-2 mb-1">
              <button
                onClick={() => {
                  window.dispatchEvent(new CustomEvent('navigate', {
                    detail: { page: 'profile', params: { playerId: battle.attacker_id } }
                  }));
                }}
                className={`text-sm ${theme === 'dark' ? 'text-yellow-500 hover:text-yellow-400' : 'text-gray-900 hover:text-gray-700'} font-bold transition-colors duration-300`}
              >
                {battle.attacker_username}
              </button>
              <span className={`text-xs ${attackerWon ? (theme === 'dark' ? 'text-yellow-500' : 'text-yellow-600') : (theme === 'dark' ? 'text-gray-600' : 'text-gray-700')} font-bold transition-colors duration-300`}>
                {attackerWon ? '[⚔️ DEFEATED]' : '[💔 LOST TO]'}
              </span>
              <button
                onClick={() => {
                  window.dispatchEvent(new CustomEvent('navigate', {
                    detail: { page: 'profile', params: { playerId: battle.defender_id } }
                  }));
                }}
                className={`text-sm ${theme === 'dark' ? 'text-yellow-500 hover:text-yellow-400' : 'text-gray-900 hover:text-gray-700'} font-bold transition-colors duration-300`}
              >
                {battle.defender_username}
              </button>
            </div>
            <div className={`text-xs ${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} transition-colors duration-300`}>
              {formatDate(battle.created_at)}
              {isPlayerInvolved && <span className="ml-2 text-yellow-500 font-bold">(You)</span>}
            </div>
          </div>
        </div>

        <div className="grid grid-cols-2 gap-2 text-xs">
          <div>
            <span className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} transition-colors duration-300`}>Attacker Power:</span>
            <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} ml-1 font-bold transition-colors duration-300`}>{battle.attacker_power}</span>
          </div>
          <div>
            <span className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} transition-colors duration-300`}>Defender Power:</span>
            <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} ml-1 font-bold transition-colors duration-300`}>{battle.defender_power}</span>
          </div>
        </div>

        {attackerWon && anyLoot && (
          <div className="bg-yellow-900/30 border-2 border-yellow-500/50 p-2 mt-2 transition-colors duration-300">
            <div className={`text-xs ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold transition-colors duration-300`}>
              Stolen:
              {goldAmount > 0 && <span className="ml-2">Gold: {goldAmount}</span>}
              {foodAmount > 0 && <span className="ml-2">Food: {foodAmount}</span>}
              {woodAmount > 0 && <span className="ml-2">Wood: {woodAmount}</span>}
              {stoneAmount > 0 && <span className="ml-2">Stone: {stoneAmount}</span>}
            </div>
          </div>
        )}
      </div>
    );
  }

  // Show personal battles view
  return (
    <div className={`p-3 ${theme === 'dark' ? 'bg-zinc-900/30 hover:bg-yellow-900/20' : 'bg-gray-50 hover:bg-yellow-50'} transition-colors duration-300`}>
      <div className="flex items-start justify-between mb-2">
        <div className="flex-1">
          <div className="flex items-center space-x-2 mb-1">
            <span className={`text-xs font-bold ${isWinner ? (theme === 'dark' ? 'text-yellow-500' : 'text-yellow-600') : (theme === 'dark' ? 'text-gray-600' : 'text-gray-700')} transition-colors duration-300`}>
              {isWinner ? '[WIN]' : '[LOSS]'}
            </span>
            <span className={`text-xs ${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} transition-colors duration-300`}>
              {wasAttacker ? 'ATK' : 'DEF'}
            </span>
            <span className={`text-xs ${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} transition-colors duration-300`}>vs</span>
            <button
              onClick={() => {
                window.dispatchEvent(new CustomEvent('navigate', {
                  detail: { page: 'profile', params: { playerId: opponentId } }
                }));
              }}
              className={`text-sm ${theme === 'dark' ? 'text-yellow-500 hover:text-yellow-400' : 'text-gray-900 hover:text-gray-700'} font-bold transition-colors duration-300`}
            >
              {opponent}
            </button>
          </div>
          <div className={`text-xs ${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} transition-colors duration-300`}>{formatDate(battle.created_at)}</div>
        </div>
      </div>

      <div className="grid grid-cols-2 gap-2 mb-2 text-xs">
        <div>
          <span className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} transition-colors duration-300`}>Your Power:</span>
          <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} ml-1 font-bold transition-colors duration-300`}>{myPower}</span>
        </div>
        <div>
          <span className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} transition-colors duration-300`}>Enemy Power:</span>
          <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} ml-1 font-bold transition-colors duration-300`}>{opponentPower}</span>
        </div>
      </div>

      {renderLootSection()}
    </div>
  );
}
