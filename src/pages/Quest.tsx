import { useState, useEffect } from 'react';
import { useAuth } from '../contexts/AuthContext';
import { useTheme } from '../contexts/ThemeContext';
import { supabase } from '../lib/supabase';

interface QuestResult {
  success: boolean;
  resultText: string;
  questName?: string;
  rewards?: Record<string, number>;
  xpGained?: number;
  goldGained?: number;
  levelUp?: boolean;
  levelsGained?: number;
  newLevel?: number;
  legendary?: boolean;
  successRate?: number;
  attackModifier?: number;
}

interface QuestLogEntry {
  id: string;
  created_at: string;
  result_text: string;
  quest_info: string;
  success: boolean;
  turns_spent: number;
  gold_gained: number;
  xp_gained: number;
}

interface QuestStats {
  total_quests: number;
  successful_quests: number;
  failed_quests: number;
  success_rate: number;
  total_xp_gained: number;
  total_gold_gained: number;
}

export default function Quest() {
  const { player, refreshPlayer } = useAuth();
  const { theme } = useTheme();
  const [loading, setLoading] = useState(false);
  const [result, setResult] = useState<QuestResult | null>(null);
  const [questLog, setQuestLog] = useState<QuestLogEntry[]>([]);
  const [questStats, setQuestStats] = useState<QuestStats | null>(null);
  const [showLog, setShowLog] = useState(false);

  useEffect(() => {
    if (player) {
      refreshPlayer();
      loadQuestData();

      const interval = setInterval(() => {
        refreshPlayer();
      }, 30000);

      return () => clearInterval(interval);
    }
  }, [player?.id]);

  const loadQuestData = async () => {
    if (!player) return;

    try {
      const [logResponse, statsResponse] = await Promise.all([
        supabase.rpc('get_quest_log', { p_player_id: player.id, p_limit: 20 }),
        supabase.rpc('get_quest_stats', { p_player_id: player.id }),
      ]);

      if (logResponse.data) {
        setQuestLog(logResponse.data);
      }

      if (statsResponse.data) {
        setQuestStats(statsResponse.data);
      }
    } catch (error) {
      console.error('Failed to load quest data:', error);
    }
  };

  if (!player) return null;

  const handleQuest = async () => {
    setLoading(true);
    setResult(null);

    try {
      const { data, error } = await supabase.rpc('action_quest', {
        player_uuid: player.id,
      });

      if (error) throw error;

      if (data.error) {
        setResult({
          success: false,
          resultText: data.error,
        });
      } else {
        setResult({
          success: data.success === true,
          resultText: data.message || 'Quest completed!',
          questName: data.quest_name,
          rewards: {
            xp: data.xp_gained,
            gold: data.gold_gained,
          },
          xpGained: data.xp_gained || 0,
          goldGained: data.gold_gained || 0,
          levelUp: (data.levels_gained || 0) > 0,
          levelsGained: data.levels_gained || 0,
          newLevel: data.new_level,
          legendary: data.legendary || false,
          successRate: data.success_rate,
          attackModifier: data.attack_modifier,
        });
      }

      await refreshPlayer();
      await loadQuestData();
    } catch (error: any) {
      setResult({
        success: false,
        resultText: `ERROR: ${error.message}`,
      });
    } finally {
      setLoading(false);
    }
  };

  const getResultHeader = (success: boolean, levelUp?: boolean, legendary?: boolean) => {
    if (legendary && success) return '✨ LEGENDARY QUEST SUCCESS! ✨';
    if (legendary && !success) return '⚡ LEGENDARY QUEST FAILED ⚡';
    if (levelUp) return 'LEVEL UP!';
    if (success) return 'QUEST SUCCESS!';
    return 'QUEST FAILED';
  };

  const getResultBorderColor = (legendary?: boolean) => {
    if (legendary) return 'border-amber-500 shadow-lg shadow-amber-500/50';
    return theme === 'dark' ? 'border-yellow-500' : 'border-yellow-500';
  };

  const getResultHeaderColor = (legendary?: boolean) => {
    if (legendary) return 'bg-gradient-to-r from-amber-500 to-yellow-500 border-b-4 border-amber-600';
    return 'bg-yellow-500 border-b-4 border-yellow-600';
  };

  return (
    <div className="min-h-screen transition-colors duration-300">
      {/* Header */}
      <div className={`${theme === 'dark' ? 'bg-black' : 'bg-white'} border-b-4 ${theme === 'dark' ? 'border-yellow-500' : 'border-yellow-500'} p-3 mb-4 transition-colors duration-300`}>
        <div className="max-w-7xl mx-auto">
          <h1 className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold font-sans transition-colors duration-300`}>QUEST BOARD</h1>
        </div>
      </div>

      <div className="max-w-5xl mx-auto px-4">
        <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
          {/* Left - Quest Info */}
          <div className="space-y-4">
            <div className={`${theme === 'dark' ? 'bg-black' : 'bg-white'} border-4 ${theme === 'dark' ? 'border-yellow-500' : 'border-yellow-500'} transition-colors duration-300`}>
              <div className="bg-yellow-500 border-b-4 border-yellow-600 px-3 py-2">
                <h3 className="text-black font-bold text-sm font-sans">YOUR STATS</h3>
              </div>
              <div className={`p-4 space-y-2 text-sm ${theme === 'dark' ? 'bg-black' : 'bg-gray-50'} transition-colors duration-300`}>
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

            <div className={`${theme === 'dark' ? 'bg-black' : 'bg-white'} border-4 ${theme === 'dark' ? 'border-yellow-500' : 'border-yellow-500'} transition-colors duration-300`}>
              <div className="bg-yellow-500 border-b-4 border-yellow-600 px-3 py-2">
                <h3 className="text-black font-bold text-sm font-sans">ACTION</h3>
              </div>
              <div className={`p-3 space-y-2 ${theme === 'dark' ? 'bg-black' : 'bg-gray-50'} transition-colors duration-300`}>
                <p className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} text-xs mb-2 transition-colors duration-300`}>Cost: 5 turns</p>
                <button
                  onClick={handleQuest}
                  disabled={loading || player.turns < 5}
                  className={`w-full ${theme === 'dark' ? 'bg-black hover:bg-yellow-900' : 'bg-white hover:bg-yellow-50'} text-center px-4 py-3 border-2 ${theme === 'dark' ? 'border-yellow-600' : 'border-yellow-500'} text-sm ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold disabled:opacity-50 transition-all duration-300`}
                >
                  {loading ? '> PROCESSING...' : '> [START QUEST]'}
                </button>
              </div>
            </div>

            <div className={`${theme === 'dark' ? 'bg-black' : 'bg-white'} border-4 ${theme === 'dark' ? 'border-yellow-500' : 'border-yellow-500'} transition-colors duration-300`}>
              <div className="bg-yellow-500 border-b-4 border-yellow-600 px-3 py-2">
                <h3 className="text-black font-bold text-sm font-sans">INFO</h3>
              </div>
              <div className={`p-3 text-xs ${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} space-y-1 ${theme === 'dark' ? 'bg-black' : 'bg-gray-50'} transition-colors duration-300`}>
                <p>• Quests cost 5 turns</p>
                <p>• Base success rate: 75-85%</p>
                <p className={`${theme === 'dark' ? 'text-yellow-500/80' : 'text-yellow-600/80'} transition-colors duration-300`}>• Higher attack = better success!</p>
                <p>• Success: XP + Gold rewards</p>
                <p>• Failure: Minor health damage</p>
                <p className={`${theme === 'dark' ? 'text-amber-500/70' : 'text-amber-600/70'} transition-colors duration-300`}>• 0.05% chance for LEGENDARY quest!</p>
              </div>
            </div>

            <div className={`bg-gradient-to-br from-amber-900/30 to-yellow-900/20 border-4 ${theme === 'dark' ? 'border-amber-600/50' : 'border-amber-600/60'} transition-colors duration-300`}>
              <div className="bg-gradient-to-r from-amber-600 to-yellow-600 border-b-4 border-amber-700 px-3 py-2">
                <h3 className="text-black font-bold text-sm font-sans">⚡ LEGENDARY QUESTS</h3>
              </div>
              <div className={`p-3 text-xs space-y-1 ${theme === 'dark' ? 'bg-black/20' : 'bg-amber-50'} transition-colors duration-300`}>
                <p className="text-amber-400 font-bold mb-1">Ultra-rare encounters!</p>
                <p className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>• 1 in 2,000 chance (0.05%)</p>
                <p className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`}>• 3-5x normal rewards</p>
                <p className={`${theme === 'dark' ? 'text-orange-500' : 'text-orange-600'} transition-colors duration-300`}>• Epic narrative quests</p>
                <p className={`${theme === 'dark' ? 'text-red-500' : 'text-red-600'} transition-colors duration-300`}>• Higher risk, higher reward!</p>
              </div>
            </div>
          </div>

          {/* Right - Result */}
          <div className="md:col-span-2">
            {result ? (
              <div className="space-y-4">
                <div className={`${theme === 'dark' ? 'bg-yellow-900/20' : 'bg-yellow-100/50'} border-4 ${getResultBorderColor(result.legendary)} transition-colors duration-300`}>
                  <div className={`${getResultHeaderColor(result.legendary)} px-3 py-2`}>
                    <h3 className="text-black font-bold text-sm font-sans">
                      {getResultHeader(result.success, result.levelUp, result.legendary)}
                    </h3>
                  </div>
                  <div className={`p-4 space-y-3 ${theme === 'dark' ? 'bg-black/30' : 'bg-white/50'} transition-colors duration-300`}>
                    {result.questName && (
                      <h4 className={`${result.legendary ? 'text-amber-300' : theme === 'dark' ? 'text-yellow-400' : 'text-yellow-700'} font-bold text-sm border-b-2 ${result.legendary ? 'border-amber-500' : 'border-yellow-600'} pb-2 mb-2 transition-colors duration-300`}>
                        {result.questName}
                      </h4>
                    )}
                    {result.resultText.replace(/\\n/g, '\n').split('\n\n').map((paragraph: string, idx: number) => (
                      <p key={idx} className={`${result.legendary ? 'text-amber-400' : theme === 'dark' ? 'text-yellow-500' : 'text-yellow-600'} text-xs leading-relaxed transition-colors duration-300`}>
                        {paragraph}
                      </p>
                    ))}
                  </div>
                </div>

                {result.success && (result.xpGained! > 0 || result.goldGained! > 0) && (
                  <div className={`${theme === 'dark' ? 'bg-black' : 'bg-white'} border-4 ${result.legendary ? 'border-amber-500' : 'border-green-600'} transition-colors duration-300`}>
                    <div className={`${result.legendary ? 'bg-gradient-to-r from-amber-600 to-yellow-600 border-b-4 border-amber-700' : 'bg-green-600 border-b-4 border-green-700'} px-3 py-2`}>
                      <h3 className="text-black font-bold text-sm font-sans">REWARDS</h3>
                    </div>
                    <div className={`p-4 grid grid-cols-2 gap-3 text-xs ${theme === 'dark' ? 'bg-black' : 'bg-gray-50'} transition-colors duration-300`}>
                      {result.xpGained! > 0 && (
                        <div>
                          <p className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} mb-1 transition-colors duration-300`}>XP Gained</p>
                          <p className="text-blue-400 font-bold">+{result.xpGained}</p>
                        </div>
                      )}
                      {result.goldGained! > 0 && (
                        <div>
                          <p className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} mb-1 transition-colors duration-300`}>Gold Gained</p>
                          <p className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold transition-colors duration-300`}>+{result.goldGained}</p>
                        </div>
                      )}
                      {result.levelUp && result.levelsGained! > 0 && (
                        <div>
                          <p className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} mb-1 transition-colors duration-300`}>Level Up!</p>
                          <p className="text-green-400 font-bold">+{result.levelsGained} (Now Lv. {result.newLevel})</p>
                        </div>
                      )}
                    </div>
                  </div>
                )}

                {result.successRate !== undefined && result.attackModifier !== undefined && (
                  <div className={`${theme === 'dark' ? 'bg-black' : 'bg-white'} border-4 ${theme === 'dark' ? 'border-gray-700' : 'border-gray-400'} transition-colors duration-300`}>
                    <div className={`${theme === 'dark' ? 'bg-gray-700' : 'bg-gray-300'} border-b-4 ${theme === 'dark' ? 'border-gray-800' : 'border-gray-400'} px-3 py-2 transition-colors duration-300`}>
                      <h3 className={`${theme === 'dark' ? 'text-white' : 'text-black'} font-bold text-sm font-sans transition-colors duration-300`}>QUEST STATS</h3>
                    </div>
                    <div className={`p-4 grid grid-cols-2 gap-3 text-xs ${theme === 'dark' ? 'bg-black' : 'bg-gray-50'} transition-colors duration-300`}>
                      <div>
                        <p className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} mb-1 transition-colors duration-300`}>Success Rate</p>
                        <p className={`font-bold ${result.successRate >= 85 ? 'text-green-500' : result.successRate >= 75 ? theme === 'dark' ? 'text-yellow-500' : 'text-yellow-600' : 'text-orange-500'} transition-colors duration-300`}>
                          {result.successRate}%
                        </p>
                      </div>
                      <div>
                        <p className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} mb-1 transition-colors duration-300`}>Attack Modifier</p>
                        <p className={`font-bold ${result.attackModifier > 0 ? 'text-green-500' : result.attackModifier < 0 ? 'text-red-500' : theme === 'dark' ? 'text-gray-500' : 'text-gray-600'} transition-colors duration-300`}>
                          {result.attackModifier > 0 ? '+' : ''}{result.attackModifier}%
                        </p>
                      </div>
                    </div>
                  </div>
                )}
              </div>
            ) : (
              <div className={`${theme === 'dark' ? 'bg-black' : 'bg-white'} border-4 ${theme === 'dark' ? 'border-yellow-500' : 'border-yellow-500'} transition-colors duration-300`}>
                <div className="bg-yellow-500 border-b-4 border-yellow-600 px-3 py-2">
                  <h3 className="text-black font-bold text-sm font-sans">QUEST RESULT</h3>
                </div>
                <div className={`p-8 text-center ${theme === 'dark' ? 'text-gray-600' : 'text-gray-500'} text-sm transition-colors duration-300`}>
                  Begin a quest to see results here...
                </div>
              </div>
            )}
          </div>
        </div>

        {/* Quest Log Section */}
        <div className="mt-6">
          <button
            onClick={() => setShowLog(!showLog)}
            className={`w-full ${theme === 'dark' ? 'bg-black border-yellow-500 hover:border-yellow-400' : 'bg-white border-yellow-500 hover:border-yellow-600'} border-4 transition-colors duration-300`}
          >
            <div className="bg-yellow-500 border-b-4 border-yellow-600 px-3 py-2 flex justify-between items-center">
              <h3 className="text-black font-bold text-sm font-sans">QUEST LOG & STATISTICS</h3>
              <span className="text-black font-bold">{showLog ? '▼' : '▶'}</span>
            </div>
          </button>

          {showLog && (
            <div className="grid grid-cols-1 lg:grid-cols-3 gap-4 mt-4">
              {/* Stats Summary */}
              <div className={`${theme === 'dark' ? 'bg-black' : 'bg-white'} border-4 ${theme === 'dark' ? 'border-yellow-500' : 'border-yellow-500'} transition-colors duration-300`}>
                <div className="bg-yellow-500 border-b-4 border-yellow-600 px-3 py-2">
                  <h3 className="text-black font-bold text-sm font-sans">OVERALL STATS</h3>
                </div>
                <div className={`p-4 space-y-3 text-xs ${theme === 'dark' ? 'bg-black' : 'bg-gray-50'} transition-colors duration-300`}>
                  {questStats ? (
                    <>
                      <div className="flex justify-between">
                        <span className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>Success Rate:</span>
                        <span className={`font-bold ${questStats.success_rate >= 80 ? 'text-green-500' : questStats.success_rate >= 70 ? theme === 'dark' ? 'text-yellow-500' : 'text-yellow-600' : 'text-orange-500'} transition-colors duration-300`}>
                          {questStats.success_rate}%
                        </span>
                      </div>
                      <div className="flex justify-between">
                        <span className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>Total Quests:</span>
                        <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold transition-colors duration-300`}>{questStats.total_quests}</span>
                      </div>
                      <div className="flex justify-between">
                        <span className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>Successful:</span>
                        <span className="text-green-500 font-bold">{questStats.successful_quests}</span>
                      </div>
                      <div className="flex justify-between">
                        <span className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>Failed:</span>
                        <span className="text-red-500 font-bold">{questStats.failed_quests}</span>
                      </div>
                      <div className={`border-t ${theme === 'dark' ? 'border-gray-800' : 'border-gray-300'} pt-2 mt-2 transition-colors duration-300`}>
                        <div className="flex justify-between">
                          <span className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>Total XP:</span>
                          <span className="text-blue-400 font-bold">{questStats.total_xp_gained.toLocaleString()}</span>
                        </div>
                        <div className="flex justify-between mt-1">
                          <span className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>Total Gold:</span>
                          <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold transition-colors duration-300`}>{questStats.total_gold_gained.toLocaleString()}</span>
                        </div>
                      </div>
                    </>
                  ) : (
                    <p className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-500'} text-center transition-colors duration-300`}>No quest data yet</p>
                  )}
                </div>
              </div>

              {/* Recent Quest Log */}
              <div className={`lg:col-span-2 ${theme === 'dark' ? 'bg-black' : 'bg-white'} border-4 ${theme === 'dark' ? 'border-yellow-500' : 'border-yellow-500'} transition-colors duration-300`}>
                <div className="bg-yellow-500 border-b-4 border-yellow-600 px-3 py-2">
                  <h3 className="text-black font-bold text-sm font-sans">RECENT QUESTS (Last 20)</h3>
                </div>
                <div className={`p-4 max-h-96 overflow-y-auto space-y-2 ${theme === 'dark' ? 'bg-black' : 'bg-gray-50'} transition-colors duration-300`}>
                  {questLog && questLog.length > 0 ? (
                    questLog.map((entry) => (
                      <div
                        key={entry.id}
                        className={`border-2 ${entry.success ? theme === 'dark' ? 'border-green-800 bg-green-900/10' : 'border-green-500 bg-green-100' : theme === 'dark' ? 'border-red-800 bg-red-900/10' : 'border-red-500 bg-red-100'} p-3 transition-colors duration-300`}
                      >
                        <div className="flex justify-between items-start mb-2">
                          <div className="flex-1">
                            <p className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold text-xs transition-colors duration-300`}>{entry.quest_info}</p>
                            <p className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-600'} text-xs mt-1 transition-colors duration-300`}>
                              {new Date(entry.created_at).toLocaleString()}
                            </p>
                          </div>
                          <span className={`px-2 py-1 text-xs font-bold ${entry.success ? 'bg-green-800 text-green-300' : 'bg-red-800 text-red-300'}`}>
                            {entry.success ? 'SUCCESS' : 'FAILED'}
                          </span>
                        </div>
                        <p className={`${theme === 'dark' ? 'text-gray-400' : 'text-gray-600'} text-xs mb-2 line-clamp-2 transition-colors duration-300`}>{entry.result_text}</p>
                        <div className="flex gap-4 text-xs">
                          {entry.xp_gained > 0 && (
                            <span className="text-blue-400">+{entry.xp_gained} XP</span>
                          )}
                          {entry.gold_gained > 0 && (
                            <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`}>+{entry.gold_gained} Gold</span>
                          )}
                          <span className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-600'} transition-colors duration-300`}>{entry.turns_spent} turns</span>
                        </div>
                      </div>
                    ))
                  ) : (
                    <p className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-500'} text-center text-sm py-8 transition-colors duration-300`}>
                      No quest history yet. Complete your first quest to see it here!
                    </p>
                  )}
                </div>
              </div>
            </div>
          )}
        </div>
      </div>
    </div>
  );
}
