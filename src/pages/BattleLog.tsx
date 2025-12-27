import { useState, useEffect } from 'react';
import { useAuth } from '../contexts/AuthContext';
import { useTheme } from '../contexts/ThemeContext';
import { supabase, BattleLog as BattleLogType } from '../lib/supabase';
import UsernameDisplay from '../components/UsernameDisplay';

type FilterType = 'all' | 'wins' | 'losses';

export default function BattleLog() {
  const { player } = useAuth();
  const { theme } = useTheme();
  const [battles, setBattles] = useState<BattleLogType[]>([]);
  const [loading, setLoading] = useState(true);
  const [filter, setFilter] = useState<FilterType>('all');
  const [filteredBattles, setFilteredBattles] = useState<BattleLogType[]>([]);
  const [monospace, setMonospace] = useState(() => {
    return localStorage.getItem('monospace') === 'true';
  });

  useEffect(() => {
    fetchBattles();
  }, [player?.id]);

  useEffect(() => {
    if (filter === 'all') {
      setFilteredBattles(battles);
    } else if (filter === 'wins') {
      setFilteredBattles(battles.filter(b => b.winner_id === player?.id));
    } else {
      setFilteredBattles(battles.filter(b => b.winner_id !== player?.id));
    }
  }, [filter, battles, player?.id]);

  useEffect(() => {
    localStorage.setItem('monospace', monospace.toString());
  }, [monospace]);

  const fetchBattles = async () => {
    if (!player) return;

    try {
      const { data, error } = await supabase
        .from('battle_logs')
        .select('*')
        .or(`attacker_id.eq.${player.id},defender_id.eq.${player.id}`)
        .order('created_at', { ascending: false })
        .limit(100);

      if (error) throw error;
      setBattles(data || []);
    } catch (error) {
      console.error('Failed to fetch battles:', error);
    } finally {
      setLoading(false);
    }
  };

  if (!player) return null;

  const fontClass = monospace ? 'font-mono' : '';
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
    <div className={`min-h-screen ${fontClass} transition-colors duration-300`}>
      <div className={`border-b-4 p-3 mb-4 transition-colors duration-300 ${
        theme === 'dark'
          ? 'bg-black border-yellow-500'
          : 'bg-white border-yellow-500'
      }`}>
        <div className="max-w-7xl mx-auto flex items-center justify-between">
          <h1 className={`font-bold transition-colors duration-300 ${
            theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'
          }`}>
            BATTLE LOG
          </h1>
          <button
            onClick={() => setMonospace(!monospace)}
            className={`text-xs border px-2 py-1 transition-colors duration-300 ${
              theme === 'dark'
                ? 'text-gray-400 hover:text-yellow-500 border-gray-600'
                : 'text-gray-600 hover:text-gray-900 border-gray-400'
            }`}
          >
            {monospace ? 'Sans' : 'Mono'}
          </button>
        </div>
      </div>

      <div className="max-w-7xl mx-auto px-4">
        <div className="grid grid-cols-1 lg:grid-cols-4 gap-4 mb-4">
          <div className={`border-4 transition-colors duration-300 ${
            theme === 'dark'
              ? 'bg-white border-black'
              : 'bg-white border-black'
          }`}>
            <div className={`border-b-4 px-3 py-2 transition-colors duration-300 ${
              theme === 'dark'
                ? 'bg-yellow-500 border-black'
                : 'bg-yellow-500 border-black'
            }`}>
              <h3 className="text-black font-bold text-sm">TOTAL</h3>
            </div>
            <div className="p-3 text-center">
              <div className="text-2xl font-bold text-black">{stats.totalBattles}</div>
            </div>
          </div>
          <div className={`border-4 transition-colors duration-300 ${
            theme === 'dark'
              ? 'bg-white border-black'
              : 'bg-white border-black'
          }`}>
            <div className={`border-b-4 px-3 py-2 transition-colors duration-300 ${
              theme === 'dark'
                ? 'bg-yellow-500 border-black'
                : 'bg-yellow-500 border-black'
            }`}>
              <h3 className="text-black font-bold text-sm">VICTORIES</h3>
            </div>
            <div className="p-3 text-center">
              <div className="text-2xl font-bold text-black">{stats.wins}</div>
            </div>
          </div>
          <div className={`border-4 transition-colors duration-300 ${
            theme === 'dark'
              ? 'bg-white border-black'
              : 'bg-white border-black'
          }`}>
            <div className={`border-b-4 px-3 py-2 transition-colors duration-300 ${
              theme === 'dark'
                ? 'bg-yellow-500 border-black'
                : 'bg-yellow-500 border-black'
            }`}>
              <h3 className="text-black font-bold text-sm">DEFEATS</h3>
            </div>
            <div className="p-3 text-center">
              <div className="text-2xl font-bold text-black">{stats.losses}</div>
            </div>
          </div>
          <div className={`border-4 transition-colors duration-300 ${
            theme === 'dark'
              ? 'bg-white border-black'
              : 'bg-white border-black'
          }`}>
            <div className={`border-b-4 px-3 py-2 transition-colors duration-300 ${
              theme === 'dark'
                ? 'bg-yellow-500 border-black'
                : 'bg-yellow-500 border-black'
            }`}>
              <h3 className="text-black font-bold text-sm">WIN RATE</h3>
            </div>
            <div className="p-3 text-center">
              <div className="text-2xl font-bold text-black">{stats.winRate}%</div>
            </div>
          </div>
        </div>

        <div className="flex gap-2 mb-4">
          <button
            onClick={() => setFilter('all')}
            className={`px-3 py-2 text-xs border-2 transition-colors duration-300 ${
              filter === 'all'
                ? 'bg-yellow-500 border-yellow-600 text-black font-bold'
                : theme === 'dark'
                  ? 'bg-white border-black text-black hover:bg-yellow-100'
                  : 'bg-white border-black text-black hover:bg-yellow-100'
            }`}
          >
            [All Battles]
          </button>
          <button
            onClick={() => setFilter('wins')}
            className={`px-3 py-2 text-xs border-2 transition-colors duration-300 ${
              filter === 'wins'
                ? 'bg-yellow-500 border-yellow-600 text-black font-bold'
                : theme === 'dark'
                  ? 'bg-white border-black text-black hover:bg-yellow-100'
                  : 'bg-white border-black text-black hover:bg-yellow-100'
            }`}
          >
            [Victories: {stats.wins}]
          </button>
          <button
            onClick={() => setFilter('losses')}
            className={`px-3 py-2 text-xs border-2 transition-colors duration-300 ${
              filter === 'losses'
                ? 'bg-yellow-500 border-yellow-600 text-black font-bold'
                : theme === 'dark'
                  ? 'bg-white border-black text-black hover:bg-yellow-100'
                  : 'bg-white border-black text-black hover:bg-yellow-100'
            }`}
          >
            [Defeats: {stats.losses}]
          </button>
        </div>

        <div className={`border-4 transition-colors duration-300 ${
          theme === 'dark'
            ? 'bg-white border-black'
            : 'bg-white border-black'
        }`}>
          <div className={`border-b-4 px-3 py-2 transition-colors duration-300 ${
            theme === 'dark'
              ? 'bg-yellow-500 border-black'
              : 'bg-yellow-500 border-black'
          }`}>
            <h3 className="text-black font-bold text-sm">BATTLE HISTORY</h3>
          </div>
          <div className="divide-y-2 divide-black max-h-[600px] overflow-y-auto">
            {loading ? (
              <div className={`text-center py-12 text-sm transition-colors duration-300 ${
                theme === 'dark' ? 'text-gray-500' : 'text-gray-600'
              }`}>
                Loading battles...
              </div>
            ) : filteredBattles.length === 0 ? (
              <div className={`text-center py-12 text-sm transition-colors duration-300 ${
                theme === 'dark' ? 'text-gray-500' : 'text-gray-600'
              }`}>
                {filter === 'all' ? 'No battles yet. Start your PvP journey!' : 'No battles match filter.'}
              </div>
            ) : (
              filteredBattles.map((battle) => (
                <BattleCard key={battle.id} battle={battle} currentPlayerId={player.id} theme={theme} />
              ))
            )}
          </div>
        </div>
      </div>
    </div>
  );
}

interface BattleCardProps {
  battle: BattleLogType;
  currentPlayerId: string;
  theme: 'light' | 'dark';
}

function BattleCard({ battle, currentPlayerId, theme }: BattleCardProps) {
  const isWinner = battle.winner_id === currentPlayerId;
  const wasAttacker = battle.attacker_id === currentPlayerId;
  const opponentName = wasAttacker ? battle.defender_username : battle.attacker_username;
  const myPower = wasAttacker ? battle.attacker_power : battle.defender_power;
  const opponentPower = wasAttacker ? battle.defender_power : battle.attacker_power;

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
        <div className="border-2 p-2 mt-2 bg-yellow-100 border-yellow-500 transition-colors duration-300">
          <div className="text-xs text-black font-bold">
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
        <div className="border-2 p-2 mt-2 bg-red-100 border-red-500 transition-colors duration-300">
          <div className="text-xs text-black font-bold">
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
        <div className="border-2 p-2 mt-2 bg-gray-100 border-gray-400 transition-colors duration-300">
          <div className={`text-xs font-bold transition-colors duration-300 ${
            theme === 'dark' ? 'text-gray-600' : 'text-gray-700'
          }`}>
            Attack failed - no resources stolen
          </div>
        </div>
      );
    }

    return null;
  };

  return (
    <div className={`p-3 transition-colors duration-300 ${
      theme === 'dark'
        ? 'bg-gray-50 hover:bg-yellow-50'
        : 'bg-gray-50 hover:bg-yellow-50'
    }`}>
      <div className="flex items-start justify-between mb-2">
        <div className="flex-1">
          <div className="flex items-center space-x-2 mb-1">
            <span className={`text-xs font-bold transition-colors duration-300 ${
              isWinner ? 'text-black' : theme === 'dark' ? 'text-gray-600' : 'text-gray-700'
            }`}>
              {isWinner ? '[WIN]' : '[LOSS]'}
            </span>
            <span className={`text-xs transition-colors duration-300 ${
              theme === 'dark' ? 'text-gray-600' : 'text-gray-700'
            }`}>
              {wasAttacker ? 'ATK' : 'DEF'}
            </span>
            <span className={`text-xs transition-colors duration-300 ${
              theme === 'dark' ? 'text-gray-600' : 'text-gray-700'
            }`}>
              vs
            </span>
            <span className="text-sm text-black font-bold">
              <UsernameDisplay username={opponentName} donorTier="NONE" />
            </span>
          </div>
          <div className={`text-xs transition-colors duration-300 ${
            theme === 'dark' ? 'text-gray-600' : 'text-gray-700'
          }`}>
            {formatDate(battle.created_at)}
          </div>
        </div>
      </div>

      <div className="grid grid-cols-2 gap-2 mb-2 text-xs">
        <div>
          <span className={`transition-colors duration-300 ${
            theme === 'dark' ? 'text-gray-600' : 'text-gray-700'
          }`}>
            Your Power:
          </span>
          <span className="text-black ml-1 font-bold">{myPower}</span>
        </div>
        <div>
          <span className={`transition-colors duration-300 ${
            theme === 'dark' ? 'text-gray-600' : 'text-gray-700'
          }`}>
            Enemy Power:
          </span>
          <span className="text-black ml-1 font-bold">{opponentPower}</span>
        </div>
      </div>

      {renderLootSection()}
    </div>
  );
}
