import { useState, useEffect } from 'react';
import { useAuth } from '../contexts/AuthContext';
import { useTheme } from '../contexts/ThemeContext';
import { supabase, Player } from '../lib/supabase';
import { Trophy, Loader, TrendingUp, Swords, Shield } from 'lucide-react';
import UsernameDisplay from '../components/UsernameDisplay';

type LeaderboardType = 'level' | 'gold' | 'attack' | 'defense' | 'power' | 'clan' | 'clan_pvp';

interface RankedPlayer extends Player {
  rank: number;
  power?: number;
}

interface ClanLeaderboard {
  clan_id: string;
  clan_name: string;
  clan_type: string;
  gold: number;
  member_count: number;
  reputation?: number;
  pvp_prestige?: number;
  leader_username: string;
  rank: number;
}

export default function Leaderboard() {
  const { player } = useAuth();
  const { theme } = useTheme();
  const [players, setPlayers] = useState<RankedPlayer[]>([]);
  const [clans, setClans] = useState<ClanLeaderboard[]>([]);
  const [loading, setLoading] = useState(true);
  const [leaderboardType, setLeaderboardType] = useState<LeaderboardType>('level');
  const [filteredPlayers, setFilteredPlayers] = useState<RankedPlayer[]>([]);
  const [playerRank, setPlayerRank] = useState(0);

  useEffect(() => {
    fetchLeaderboard();
  }, [leaderboardType]);

  useEffect(() => {
    if (leaderboardType === 'clan' || leaderboardType === 'clan_pvp') {
      setFilteredPlayers([]);
      setPlayerRank(0);
      return;
    }

    const sorted = [...players].sort((a, b) => {
      switch (leaderboardType) {
        case 'level':
          return b.level - a.level;
        case 'gold':
          return b.gold - a.gold;
        case 'attack':
          return b.attack - a.attack;
        case 'defense':
          return b.defense - a.defense;
        case 'power':
          return (b.power || 0) - (a.power || 0);
        default:
          return 0;
      }
    });

    const ranked = sorted.map((p, idx) => ({
      ...p,
      rank: idx + 1,
    }));

    setFilteredPlayers(ranked);

    if (player) {
      const currentPlayerRank = ranked.findIndex(p => p.id === player.id) + 1;
      setPlayerRank(currentPlayerRank);
    }
  }, [players, leaderboardType, player?.id]);

  const fetchLeaderboard = async () => {
    setLoading(true);
    try {
      if (leaderboardType === 'power') {
        const { data, error } = await supabase.rpc('get_power_leaderboard', { limit_count: 100 });
        if (error) throw error;
        setPlayers(data || []);
      } else if (leaderboardType === 'clan') {
        const { data, error } = await supabase.rpc('get_clan_reputation_leaderboard', { limit_count: 50 });
        if (error) throw error;
        setClans(data || []);
      } else if (leaderboardType === 'clan_pvp') {
        const { data, error } = await supabase.rpc('get_clan_pvp_prestige_leaderboard', { limit_count: 50 });
        if (error) throw error;
        setClans(data || []);
      } else {
        const { data, error } = await supabase
          .from('players')
          .select('*')
          .order(
            leaderboardType === 'level'
              ? 'level'
              : leaderboardType === 'gold'
                ? 'gold'
                : leaderboardType === 'attack'
                  ? 'attack'
                  : 'defense',
            { ascending: false }
          )
          .limit(100);

        if (error) throw error;
        setPlayers((data || []).map((p, idx) => ({ ...p, rank: idx + 1 })));
      }
    } catch (error) {
      console.error('Failed to fetch leaderboard:', error);
    } finally {
      setLoading(false);
    }
  };

  if (!player) return null;

  const getLeaderboardTitle = () => {
    switch (leaderboardType) {
      case 'level':
        return 'Highest Level';
      case 'gold':
        return 'Richest Warriors';
      case 'attack':
        return 'Strongest Attackers';
      case 'defense':
        return 'Best Defenders';
      case 'power':
        return 'Most Powerful Warriors';
      case 'clan':
        return 'Top Clans by Reputation';
      case 'clan_pvp':
        return 'Top Clans by PvP Prestige';
      default:
        return 'Leaderboard';
    }
  };

  const getStatValue = (p: RankedPlayer) => {
    switch (leaderboardType) {
      case 'level':
        return p.level;
      case 'gold':
        return p.gold;
      case 'attack':
        return p.attack;
      case 'defense':
        return p.defense;
      case 'power':
        return p.power || (p.attack + p.defense);
      default:
        return 0;
    }
  };

  return (
    <div className="min-h-screen transition-colors duration-300">
      <div className="space-y-8 max-w-5xl mx-auto">
        {/* Header */}
        <div className="text-center">
          <h1 className={`text-4xl font-bold mb-2 transition-colors duration-300 ${
            theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'
          }`}>
            Global Leaderboard
          </h1>
          <p className={`transition-colors duration-300 ${
            theme === 'dark' ? 'text-gray-500' : 'text-gray-600'
          }`}>
            See where you stand among all warriors
          </p>
        </div>

      {/* Your Rank */}
      {playerRank > 0 && (
        <div className={`p-6 text-center border-4 transition-colors duration-300 ${
          theme === 'dark'
            ? 'bg-black border-yellow-500'
            : 'bg-white border-yellow-500'
        }`}>
          <p className={`text-sm mb-2 font-bold transition-colors duration-300 ${
            theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'
          }`}>
            Your Current Rank
          </p>
          <div className="flex items-center justify-center space-x-4">
            <Trophy className={`transition-colors duration-300 ${
              theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'
            }`} size={32} />
            <div>
              <p className={`text-3xl font-bold transition-colors duration-300 ${
                theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'
              }`}>
                #{playerRank}
              </p>
              <p className={`text-sm transition-colors duration-300 ${
                theme === 'dark' ? 'text-gray-500' : 'text-gray-600'
              }`}>
                {getLeaderboardTitle()}
              </p>
            </div>
          </div>
        </div>
      )}

      {/* Leaderboard Type Selector */}
      <div className="flex gap-2 flex-wrap justify-center">
        <LeaderboardButton
          label="Level"
          isActive={leaderboardType === 'level'}
          onClick={() => setLeaderboardType('level')}
          theme={theme}
        />
        <LeaderboardButton
          label="Gold"
          isActive={leaderboardType === 'gold'}
          onClick={() => setLeaderboardType('gold')}
          theme={theme}
        />
        <LeaderboardButton
          label="Attack"
          isActive={leaderboardType === 'attack'}
          onClick={() => setLeaderboardType('attack')}
          theme={theme}
        />
        <LeaderboardButton
          label="Defense"
          isActive={leaderboardType === 'defense'}
          onClick={() => setLeaderboardType('defense')}
          theme={theme}
        />
        <LeaderboardButton
          label="Power"
          isActive={leaderboardType === 'power'}
          onClick={() => setLeaderboardType('power')}
          theme={theme}
        />
        <LeaderboardButton
          label="Clans (Rep)"
          isActive={leaderboardType === 'clan'}
          onClick={() => setLeaderboardType('clan')}
          theme={theme}
        />
        <LeaderboardButton
          label="Clans (PvP)"
          isActive={leaderboardType === 'clan_pvp'}
          onClick={() => setLeaderboardType('clan_pvp')}
          theme={theme}
        />
      </div>

      {/* Leaderboard List */}
      <div className={`border-4 overflow-hidden transition-colors duration-300 ${
        theme === 'dark'
          ? 'bg-black border-yellow-500'
          : 'bg-white border-yellow-500'
      }`}>
        {loading ? (
          <div className={`flex items-center justify-center space-x-2 py-12 transition-colors duration-300 ${
            theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'
          }`}>
            <Loader className="animate-spin" size={20} />
            <span>Loading leaderboard...</span>
          </div>
        ) : leaderboardType === 'clan' || leaderboardType === 'clan_pvp' ? (
          clans.length === 0 ? (
            <div className={`text-center py-12 transition-colors duration-300 ${
              theme === 'dark' ? 'text-gray-500' : 'text-gray-600'
            }`}>
              <Trophy className="mx-auto mb-3 opacity-50" size={32} />
              <p>No clans found</p>
            </div>
          ) : (
            <div className={`divide-y-2 transition-colors duration-300 ${
              theme === 'dark' ? 'divide-yellow-900/30' : 'divide-yellow-500/30'
            }`}>
              {/* Clan Header */}
              <div className={`hidden md:grid grid-cols-12 gap-4 p-4 font-bold text-sm transition-colors duration-300 ${
                theme === 'dark'
                  ? 'bg-yellow-500 text-black'
                  : 'bg-yellow-500 text-black'
              }`}>
                <div className="col-span-1">Rank</div>
                <div className="col-span-3">Clan Name</div>
                <div className="col-span-2">Leader</div>
                <div className="col-span-2">Members</div>
                <div className="col-span-2">Gold</div>
                <div className="col-span-2">{leaderboardType === 'clan_pvp' ? 'PvP Prestige' : 'Reputation'}</div>
              </div>

              {/* Clan Rows */}
              {clans.map((clan) => (
                <ClanLeaderboardRow key={clan.clan_id} clan={clan} theme={theme} showPrestige={leaderboardType === 'clan_pvp'} />
              ))}
            </div>
          )
        ) : filteredPlayers.length === 0 ? (
          <div className={`text-center py-12 transition-colors duration-300 ${
            theme === 'dark' ? 'text-gray-500' : 'text-gray-600'
          }`}>
            <Trophy className="mx-auto mb-3 opacity-50" size={32} />
            <p>No players found</p>
          </div>
        ) : (
          <div className={`divide-y-2 transition-colors duration-300 ${
            theme === 'dark' ? 'divide-yellow-900/30' : 'divide-yellow-500/30'
          }`}>
            {/* Player Header */}
            <div className={`hidden md:grid grid-cols-12 gap-4 p-4 font-bold text-sm transition-colors duration-300 ${
              theme === 'dark'
                ? 'bg-yellow-500 text-black'
                : 'bg-yellow-500 text-black'
            }`}>
              <div className="col-span-1">Rank</div>
              <div className="col-span-4">Player</div>
              <div className="col-span-2">Level</div>
              <div className="col-span-2">Faction</div>
              <div className="col-span-3">{getLeaderboardTitle()}</div>
            </div>

            {/* Player Rows */}
            {filteredPlayers.map((rankedPlayer) => (
              <LeaderboardRow
                key={rankedPlayer.id}
                player={rankedPlayer}
                isCurrentPlayer={rankedPlayer.id === player.id}
                leaderboardType={leaderboardType}
                statValue={getStatValue(rankedPlayer)}
                theme={theme}
              />
            ))}
          </div>
        )}
      </div>

        {/* Stats Information */}
        <div className={`border-4 p-6 space-y-4 transition-colors duration-300 ${
          theme === 'dark'
            ? 'bg-black border-yellow-500'
            : 'bg-white border-yellow-500'
        }`}>
          <h3 className={`text-lg font-bold mb-4 flex items-center space-x-2 transition-colors duration-300 ${
            theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'
          }`}>
            <TrendingUp size={20} />
            <span>Leaderboard Information</span>
          </h3>
          <div className={`space-y-3 text-sm transition-colors duration-300 ${
            theme === 'dark' ? 'text-gray-500' : 'text-gray-700'
          }`}>
            <p>
              <span className={`font-bold transition-colors duration-300 ${
                theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'
              }`}>
                Level:
              </span> Represents your overall progression. Increases with experience.
            </p>
            <p>
              <span className={`font-bold transition-colors duration-300 ${
                theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'
              }`}>
                Gold:
              </span> Your accumulated wealth from work and victories in combat.
            </p>
            <p>
              <span className={`font-bold transition-colors duration-300 ${
                theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'
              }`}>
                Attack:
              </span> Your offensive power in PvP combat. Train to increase this stat.
            </p>
            <p>
              <span className={`font-bold transition-colors duration-300 ${
                theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'
              }`}>
                Defense:
              </span> Your defensive capability in battles. Mitigates incoming damage.
            </p>
            <p>
              <span className={`font-bold transition-colors duration-300 ${
                theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'
              }`}>
                Power:
              </span> Combined attack and defense score. Shows overall combat strength.
            </p>
            <p>
              <span className={`font-bold transition-colors duration-300 ${
                theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'
              }`}>
                Clan Reputation:
              </span> Calculated from clan gold and member count. Shows overall clan wealth and influence.
            </p>
            <p>
              <span className={`font-bold transition-colors duration-300 ${
                theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'
              }`}>
                Clan PvP Prestige:
              </span> Earned through PvP victories (+5 base, +1 per level advantage, +3 for underdog wins). Never decays. Shows combat dominance.
            </p>
            <p className={`pt-2 border-t-2 transition-colors duration-300 ${
              theme === 'dark' ? 'border-yellow-900/30' : 'border-yellow-500/30'
            }`}>
              Leaderboards update in real-time as players progress. Compete with others to climb the ranks and become a legend!
            </p>
          </div>
        </div>
      </div>
    </div>
  );
}

interface LeaderboardButtonProps {
  label: string;
  isActive: boolean;
  onClick: () => void;
  theme: 'light' | 'dark';
}

function LeaderboardButton({ label, isActive, onClick, theme }: LeaderboardButtonProps) {
  return (
    <button
      onClick={onClick}
      className={`px-6 py-2 font-bold transition-all border-2 duration-300 ${
        isActive
          ? 'bg-yellow-500 text-black border-yellow-600'
          : theme === 'dark'
            ? 'bg-black text-yellow-500 border-yellow-600/50 hover:border-yellow-500'
            : 'bg-white text-yellow-600 border-yellow-500/50 hover:border-yellow-500'
      }`}
    >
      {label}
    </button>
  );
}

interface LeaderboardRowProps {
  player: RankedPlayer;
  isCurrentPlayer: boolean;
  leaderboardType: LeaderboardType;
  statValue: number;
  theme: 'light' | 'dark';
}

function LeaderboardRow({
  player,
  isCurrentPlayer,
  statValue,
  theme,
}: LeaderboardRowProps) {
  const getMedalEmoji = (rank: number) => {
    switch (rank) {
      case 1:
        return '🥇';
      case 2:
        return '🥈';
      case 3:
        return '🥉';
      default:
        return null;
    }
  };

  const handlePlayerClick = () => {
    window.dispatchEvent(
      new CustomEvent('navigate', {
        detail: { page: 'profile', params: { playerId: player.id } },
      })
    );
  };

  return (
    <div
      onClick={handlePlayerClick}
      className={`p-4 transition-colors cursor-pointer duration-300 ${
        isCurrentPlayer
          ? 'bg-yellow-900/30'
          : theme === 'dark'
            ? 'hover:bg-zinc-900/50'
            : 'hover:bg-gray-100'
      }`}
    >
      {/* Mobile view */}
      <div className="md:hidden space-y-2">
        <div className="flex items-start justify-between">
          <div className="flex items-center space-x-3">
            <span className={`text-2xl font-bold transition-colors duration-300 ${
              theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'
            }`}>
              {getMedalEmoji(player.rank) || `#${player.rank}`}
            </span>
            <div>
              <p className={`font-bold transition-colors duration-300 ${
                theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'
              }`}>
                <UsernameDisplay
                  username={player.username}
                  donorTier={player.donor_tier || 'NONE'}
                  playerId={player.id}
                />
                {isCurrentPlayer && (
                  <span className={`text-xs ml-2 transition-colors duration-300 ${
                    theme === 'dark' ? 'text-gray-600' : 'text-gray-700'
                  }`}>
                    (You)
                  </span>
                )}
              </p>
              <p className={`text-xs transition-colors duration-300 ${
                theme === 'dark' ? 'text-gray-600' : 'text-gray-700'
              }`}>
                {player.faction}
              </p>
            </div>
          </div>
        </div>
        <div className="grid grid-cols-2 gap-2 text-xs">
          <div className={`p-2 border transition-colors duration-300 ${
            theme === 'dark'
              ? 'bg-zinc-900/50 border-yellow-600/50'
              : 'bg-gray-50 border-yellow-500/50'
          }`}>
            <span className={`transition-colors duration-300 ${
              theme === 'dark' ? 'text-gray-600' : 'text-gray-700'
            }`}>
              Level:
            </span>
            <span className={`font-bold ml-1 transition-colors duration-300 ${
              theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'
            }`}>
              {player.level}
            </span>
          </div>
          <div className={`p-2 border transition-colors duration-300 ${
            theme === 'dark'
              ? 'bg-zinc-900/50 border-yellow-600/50'
              : 'bg-gray-50 border-yellow-500/50'
          }`}>
            <span className={`transition-colors duration-300 ${
              theme === 'dark' ? 'text-gray-600' : 'text-gray-700'
            }`}>
              Value:
            </span>
            <span className={`font-bold ml-1 transition-colors duration-300 ${
              theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'
            }`}>
              {statValue}
            </span>
          </div>
        </div>
      </div>

      {/* Desktop view */}
      <div className="hidden md:grid grid-cols-12 gap-4 items-center">
        <div className="col-span-1">
          <span className="text-2xl">
            {getMedalEmoji(player.rank) || (
              <span className={`text-lg font-bold transition-colors duration-300 ${
                theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'
              }`}>
                #{player.rank}
              </span>
            )}
          </span>
        </div>
        <div className="col-span-4">
          <p className={`font-bold transition-colors duration-300 ${
            theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'
          }`}>
            <UsernameDisplay
              username={player.username}
              donorTier={player.donor_tier || 'NONE'}
              playerId={player.id}
            />
            {isCurrentPlayer && (
              <span className={`text-xs ml-2 transition-colors duration-300 ${
                theme === 'dark' ? 'text-gray-600' : 'text-gray-700'
              }`}>
                (You)
              </span>
            )}
          </p>
        </div>
        <div className="col-span-2">
          <span className={`font-bold transition-colors duration-300 ${
            theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'
          }`}>
            {player.level}
          </span>
        </div>
        <div className="col-span-2">
          <span className={`text-sm transition-colors duration-300 ${
            theme === 'dark' ? 'text-gray-500' : 'text-gray-700'
          }`}>
            {player.faction}
          </span>
        </div>
        <div className="col-span-3">
          <span className={`font-bold text-lg transition-colors duration-300 ${
            theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'
          }`}>
            {statValue}
          </span>
        </div>
      </div>
    </div>
  );
}

interface ClanLeaderboardRowProps {
  clan: ClanLeaderboard;
  theme: 'light' | 'dark';
  showPrestige?: boolean;
}

function ClanLeaderboardRow({ clan, theme, showPrestige }: ClanLeaderboardRowProps) {
  const getMedalEmoji = (rank: number) => {
    switch (rank) {
      case 1:
        return '🥇';
      case 2:
        return '🥈';
      case 3:
        return '🥉';
      default:
        return null;
    }
  };

  return (
    <div className={`p-4 transition-colors duration-300 ${
      theme === 'dark' ? 'hover:bg-zinc-900/50' : 'hover:bg-gray-100'
    }`}>
      {/* Mobile view */}
      <div className="md:hidden space-y-2">
        <div className="flex items-start justify-between">
          <div className="flex items-center space-x-3">
            <span className={`text-2xl font-bold transition-colors duration-300 ${
              theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'
            }`}>
              {getMedalEmoji(clan.rank) || `#${clan.rank}`}
            </span>
            <div>
              <p className={`font-bold transition-colors duration-300 ${
                theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'
              }`}>
                {clan.clan_name}
              </p>
              <p className={`text-xs transition-colors duration-300 ${
                theme === 'dark' ? 'text-gray-600' : 'text-gray-700'
              }`}>
                {clan.clan_type}
              </p>
            </div>
          </div>
        </div>
        <div className="grid grid-cols-2 gap-2 text-xs">
          <div className={`p-2 border transition-colors duration-300 ${
            theme === 'dark'
              ? 'bg-zinc-900/50 border-yellow-600/50'
              : 'bg-gray-50 border-yellow-500/50'
          }`}>
            <span className={`transition-colors duration-300 ${
              theme === 'dark' ? 'text-gray-600' : 'text-gray-700'
            }`}>
              Leader:
            </span>
            <span className={`font-bold ml-1 transition-colors duration-300 ${
              theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'
            }`}>
              {clan.leader_username}
            </span>
          </div>
          <div className={`p-2 border transition-colors duration-300 ${
            theme === 'dark'
              ? 'bg-zinc-900/50 border-yellow-600/50'
              : 'bg-gray-50 border-yellow-500/50'
          }`}>
            <span className={`transition-colors duration-300 ${
              theme === 'dark' ? 'text-gray-600' : 'text-gray-700'
            }`}>
              Members:
            </span>
            <span className={`font-bold ml-1 transition-colors duration-300 ${
              theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'
            }`}>
              {clan.member_count}
            </span>
          </div>
          <div className={`p-2 border transition-colors duration-300 ${
            theme === 'dark'
              ? 'bg-zinc-900/50 border-yellow-600/50'
              : 'bg-gray-50 border-yellow-500/50'
          }`}>
            <span className={`transition-colors duration-300 ${
              theme === 'dark' ? 'text-gray-600' : 'text-gray-700'
            }`}>
              Gold:
            </span>
            <span className={`font-bold ml-1 transition-colors duration-300 ${
              theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'
            }`}>
              {clan.gold}
            </span>
          </div>
          <div className={`p-2 border transition-colors duration-300 ${
            theme === 'dark'
              ? 'bg-zinc-900/50 border-yellow-600/50'
              : 'bg-gray-50 border-yellow-500/50'
          }`}>
            <span className={`transition-colors duration-300 ${
              theme === 'dark' ? 'text-gray-600' : 'text-gray-700'
            }`}>
              {showPrestige ? 'Prestige:' : 'Reputation:'}
            </span>
            <span className={`font-bold ml-1 transition-colors duration-300 ${
              theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'
            }`}>
              {showPrestige ? clan.pvp_prestige : clan.reputation}
            </span>
          </div>
        </div>
      </div>

      {/* Desktop view */}
      <div className="hidden md:grid grid-cols-12 gap-4 items-center">
        <div className="col-span-1">
          <span className="text-2xl">
            {getMedalEmoji(clan.rank) || (
              <span className={`text-lg font-bold transition-colors duration-300 ${
                theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'
              }`}>
                #{clan.rank}
              </span>
            )}
          </span>
        </div>
        <div className="col-span-3">
          <div>
            <p className={`font-bold transition-colors duration-300 ${
              theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'
            }`}>
              {clan.clan_name}
            </p>
            <p className={`text-xs transition-colors duration-300 ${
              theme === 'dark' ? 'text-gray-500' : 'text-gray-700'
            }`}>
              {clan.clan_type}
            </p>
          </div>
        </div>
        <div className="col-span-2">
          <span className={`text-sm transition-colors duration-300 ${
            theme === 'dark' ? 'text-gray-500' : 'text-gray-700'
          }`}>
            {clan.leader_username}
          </span>
        </div>
        <div className="col-span-2">
          <span className={`font-bold transition-colors duration-300 ${
            theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'
          }`}>
            {clan.member_count}
          </span>
        </div>
        <div className="col-span-2">
          <span className={`font-bold transition-colors duration-300 ${
            theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'
          }`}>
            {clan.gold}
          </span>
        </div>
        <div className="col-span-2">
          <span className={`font-bold text-lg transition-colors duration-300 ${
            theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'
          }`}>
            {showPrestige ? clan.pvp_prestige : clan.reputation}
          </span>
        </div>
      </div>
    </div>
  );
}
