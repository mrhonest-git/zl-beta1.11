import { useState, useEffect } from 'react';
import { useAuth } from '../contexts/AuthContext';
import { useTheme } from '../contexts/ThemeContext';
import { supabase } from '../lib/supabase';

interface Upgrades {
  halls_level: number;
  walls_level: number;
}

export default function Sanctuary() {
  const { player, refreshPlayer } = useAuth();
  const { theme } = useTheme();
  const [loading, setLoading] = useState(false);
  const [resultText, setResultText] = useState('');
  const [upgrades, setUpgrades] = useState<Upgrades>({ halls_level: 0, walls_level: 0 });

  useEffect(() => {
    if (player) {
      loadUpgrades();
    }
  }, [player?.id]);

  const loadUpgrades = async () => {
    if (!player) return;

    try {
      const { data, error } = await supabase.rpc('get_player_upgrades', {
        p_player_id: player.id,
      });

      if (error) throw error;
      if (data) {
        setUpgrades(data);
      }
    } catch (error: any) {
      console.error('Error loading upgrades:', error);
    }
  };

  const performUpgrade = async (upgradeType: 'halls' | 'walls') => {
    if (!player) return;

    setLoading(true);
    setResultText('');

    try {
      const { data, error } = await supabase.rpc(
        upgradeType === 'halls' ? 'upgrade_halls' : 'upgrade_walls',
        { p_player_id: player.id }
      );

      if (error) throw error;

      if (data && typeof data === 'object') {
        setResultText(data.resultText || data.resulttext || '> Upgrade completed!');
        await refreshPlayer();
        await loadUpgrades();
      }
    } catch (error: any) {
      setResultText(`> ERROR: ${error.message}`);
    } finally {
      setLoading(false);
    }
  };

  if (!player) return null;

  const hallsCost = {
    wood: 20 * (upgrades.halls_level + 1),
    gold: 30 * (upgrades.halls_level + 1),
  };

  const wallsCost = {
    stone: 15 * (upgrades.walls_level + 1),
    gold: 40 * (upgrades.walls_level + 1),
  };

  return (
    <div className="min-h-screen transition-colors duration-300">
      <div className="max-w-4xl mx-auto">
        {/* Hero Banner with Ruins */}
        <div className={`relative ${theme === 'dark' ? 'bg-zinc-950' : 'bg-white'} border-4 ${theme === 'dark' ? 'border-yellow-600' : 'border-yellow-500'} mb-6 overflow-hidden transition-colors duration-300`}>
          <div
            className="absolute inset-0 opacity-20 bg-cover bg-center"
            style={{
              backgroundImage: 'url(/image.png)',
              backgroundPosition: 'right center',
              filter: 'brightness(0.8) contrast(1.2)'
            }}
          />
          <div className={`relative ${theme === 'dark' ? 'bg-gradient-to-r from-zinc-950/95 via-zinc-950/80 to-zinc-950/60' : 'bg-gradient-to-r from-white/95 via-white/80 to-white/60'} border-b-4 ${theme === 'dark' ? 'border-yellow-600' : 'border-yellow-500'} px-4 py-6 transition-colors duration-300`}>
            <h2 className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold text-3xl mb-2 drop-shadow-[0_0_10px_rgba(234,179,8,0.8)] transition-colors duration-300`}>SANCTUARY</h2>
            <p className={`${theme === 'dark' ? 'text-yellow-500/90' : 'text-yellow-600/90'} text-sm transition-colors duration-300`}>Ancient Halls & Mighty Walls</p>
          </div>
          <div className={`relative p-6 ${theme === 'dark' ? 'bg-zinc-950/90' : 'bg-white/90'} transition-colors duration-300`}>
            <p className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} text-sm leading-relaxed mb-4 transition-colors duration-300`}>
              Your sanctuary is a place of growth and defense. Use your gathered resources to strengthen your position in Zeus' Legacy.
            </p>
            <p className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} text-xs leading-relaxed transition-colors duration-300`}>
              Wood builds Halls to increase your maximum health. Stone builds Walls to reduce losses from PvP attacks.
            </p>
          </div>
        </div>

        <div className="grid grid-cols-1 md:grid-cols-2 gap-6 mb-6">
          {/* Halls Upgrade */}
          <div className={`${theme === 'dark' ? 'bg-zinc-950' : 'bg-white'} border-4 ${theme === 'dark' ? 'border-yellow-600' : 'border-yellow-500'} transition-colors duration-300`}>
            <div className="bg-gradient-to-r from-amber-700 to-amber-600 border-b-4 border-amber-800 px-4 py-3 transition-colors duration-300">
              <h3 className="text-black font-bold text-lg">HALLS</h3>
            </div>
            <div className="p-6 space-y-4">
              <div className={`${theme === 'dark' ? 'bg-zinc-900' : 'bg-gray-50'} border-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} p-4 transition-colors duration-300`}>
                <div className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} text-sm space-y-2 transition-colors duration-300`}>
                  <div className="flex justify-between">
                    <span>Current Level:</span>
                    <span className="font-bold">{upgrades.halls_level}</span>
                  </div>
                  <div className="flex justify-between">
                    <span>Max Health Bonus:</span>
                    <span className="font-bold">+{upgrades.halls_level * 5} HP</span>
                  </div>
                  <div className="flex justify-between">
                    <span>Total Max Health:</span>
                    <span className="font-bold">{player.max_health} HP</span>
                  </div>
                </div>
              </div>

              <div className={`${theme === 'dark' ? 'bg-zinc-900' : 'bg-gray-50'} border-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} p-4 transition-colors duration-300`}>
                <p className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} text-xs mb-3 transition-colors duration-300`}>
                  Next Upgrade: +5 Max Health
                </p>
                <div className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} text-xs space-y-1 transition-colors duration-300`}>
                  <div className="flex justify-between">
                    <span>Cost:</span>
                    <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`}>4 turns</span>
                  </div>
                  <div className="flex justify-between">
                    <span>Wood:</span>
                    <span className={player.wood >= hallsCost.wood ? 'text-green-500' : 'text-red-500'}>
                      {hallsCost.wood} ({player.wood} available)
                    </span>
                  </div>
                  <div className="flex justify-between">
                    <span>Gold:</span>
                    <span className={player.gold >= hallsCost.gold ? 'text-green-500' : 'text-red-500'}>
                      {hallsCost.gold} ({player.gold} available)
                    </span>
                  </div>
                </div>
              </div>

              <button
                onClick={() => performUpgrade('halls')}
                disabled={loading || player.turns < 4 || player.wood < hallsCost.wood || player.gold < hallsCost.gold}
                className={`w-full px-4 py-3 bg-amber-800 hover:bg-amber-700 ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} border-2 border-amber-900 hover:border-amber-600 font-bold transition-all disabled:opacity-50 disabled:cursor-not-allowed duration-300`}
              >
                Upgrade Halls
              </button>
            </div>
          </div>

          {/* Walls Upgrade */}
          <div className={`${theme === 'dark' ? 'bg-zinc-950' : 'bg-white'} border-4 ${theme === 'dark' ? 'border-yellow-600' : 'border-yellow-500'} transition-colors duration-300`}>
            <div className="bg-gradient-to-r from-gray-700 to-gray-600 border-b-4 border-gray-800 px-4 py-3 transition-colors duration-300">
              <h3 className="text-black font-bold text-lg">WALLS</h3>
            </div>
            <div className="p-6 space-y-4">
              <div className={`${theme === 'dark' ? 'bg-zinc-900' : 'bg-gray-50'} border-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} p-4 transition-colors duration-300`}>
                <div className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} text-sm space-y-2 transition-colors duration-300`}>
                  <div className="flex justify-between">
                    <span>Current Level:</span>
                    <span className="font-bold">{upgrades.walls_level}</span>
                  </div>
                  <div className="flex justify-between">
                    <span>Loss Reduction:</span>
                    <span className="font-bold">{upgrades.walls_level * 2}%</span>
                  </div>
                  <div className="flex justify-between">
                    <span>Max Reduction:</span>
                    <span className="font-bold">20% (Level 10)</span>
                  </div>
                </div>
              </div>

              <div className={`${theme === 'dark' ? 'bg-zinc-900' : 'bg-gray-50'} border-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} p-4 transition-colors duration-300`}>
                <p className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} text-xs mb-3 transition-colors duration-300`}>
                  {upgrades.walls_level >= 10
                    ? 'Maximum level reached!'
                    : `Next Upgrade: +2% Loss Reduction`}
                </p>
                {upgrades.walls_level < 10 && (
                  <div className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} text-xs space-y-1 transition-colors duration-300`}>
                    <div className="flex justify-between">
                      <span>Cost:</span>
                      <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`}>4 turns</span>
                    </div>
                    <div className="flex justify-between">
                      <span>Stone:</span>
                      <span className={player.stone >= wallsCost.stone ? 'text-green-500' : 'text-red-500'}>
                        {wallsCost.stone} ({player.stone} available)
                      </span>
                    </div>
                    <div className="flex justify-between">
                      <span>Gold:</span>
                      <span className={player.gold >= wallsCost.gold ? 'text-green-500' : 'text-red-500'}>
                        {wallsCost.gold} ({player.gold} available)
                      </span>
                    </div>
                  </div>
                )}
              </div>

              <button
                onClick={() => performUpgrade('walls')}
                disabled={loading || upgrades.walls_level >= 10 || player.turns < 4 || player.stone < wallsCost.stone || player.gold < wallsCost.gold}
                className={`w-full px-4 py-3 bg-gray-800 hover:bg-gray-700 ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} border-2 border-gray-900 hover:border-gray-600 font-bold transition-all disabled:opacity-50 disabled:cursor-not-allowed duration-300`}
              >
                {upgrades.walls_level >= 10 ? 'Max Level' : 'Upgrade Walls'}
              </button>
            </div>
          </div>
        </div>

        {/* Result Display */}
        {resultText && (
          <div className={`${theme === 'dark' ? 'bg-black' : 'bg-white'} border-4 ${theme === 'dark' ? 'border-yellow-500' : 'border-yellow-600'} mb-6 transition-colors duration-300`}>
            <div className="bg-yellow-500 border-b-4 border-yellow-600 px-3 py-2 transition-colors duration-300">
              <h3 className="text-black font-bold text-sm font-sans">RESULT</h3>
            </div>
            <div className="p-4 space-y-3">
              {resultText.split('\n\n').map((paragraph: string, idx: number) => (
                <p key={idx} className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} text-xs leading-relaxed transition-colors duration-300`}>
                  {paragraph}
                </p>
              ))}
            </div>
          </div>
        )}
      </div>
    </div>
  );
}
