import { useState, useEffect } from 'react';
import { Clock } from 'lucide-react';
import { Player } from '../lib/supabase';
import { useTheme } from '../contexts/ThemeContext';

interface TurnTimerProps {
  player: Player;
}

export default function TurnTimer({ player }: TurnTimerProps) {
  const { theme } = useTheme();
  const [nextTurnIn, setNextTurnIn] = useState('');
  const [currentTurns, setCurrentTurns] = useState(player.turns);
  const turnCap = player.faction === 'Hermes' ? 90 : 80;

  useEffect(() => {
    const updateTurnTimer = () => {
      const lastTurn = new Date(player.last_turn_at);
      const now = new Date();
      const minutesSinceLastTurn = (now.getTime() - lastTurn.getTime()) / (1000 * 60);

      const turnsGenerated = Math.floor(minutesSinceLastTurn / 12);
      const calculatedTurns = Math.min(player.turns + turnsGenerated, turnCap);

      setCurrentTurns(calculatedTurns);

      const minutesUntilNextTurn = 12 - (minutesSinceLastTurn % 12);
      const secondsUntilNextTurn = Math.floor((minutesUntilNextTurn % 1) * 60);

      if (calculatedTurns < turnCap) {
        setNextTurnIn(`${Math.floor(minutesUntilNextTurn)}:${secondsUntilNextTurn.toString().padStart(2, '0')}`);
      } else {
        setNextTurnIn('MAX');
      }
    };

    updateTurnTimer();
    const interval = setInterval(updateTurnTimer, 1000);
    return () => clearInterval(interval);
  }, [player.last_turn_at, player.turns, turnCap]);

  return (
    <div className={`flex items-center space-x-1 sm:space-x-2 px-1.5 sm:px-3 py-1 sm:py-2 border-2 rounded shadow-lg transition-colors duration-300 ${
      theme === 'dark'
        ? 'bg-zinc-950 border-yellow-600/50 shadow-yellow-500/10'
        : 'bg-yellow-50 border-yellow-500/40 shadow-yellow-400/10'
    }`}>
      <Clock size={14} className={`sm:w-4 sm:h-4 ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'}`} />
      <div className="flex items-center space-x-0.5 sm:space-x-1">
        <span className={`font-bold text-xs sm:text-sm ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'}`}>{currentTurns}/{turnCap}</span>
        <span className={`text-[10px] sm:text-xs hidden xs:inline ${theme === 'dark' ? 'text-gray-600' : 'text-gray-500'}`}>TURNS</span>
      </div>
      <div className={`border-l-2 pl-1 sm:pl-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/30'}`}>
        <span className={`text-[10px] sm:text-xs font-mono ${theme === 'dark' ? 'text-gray-500' : 'text-gray-600'}`}>{nextTurnIn}</span>
      </div>
    </div>
  );
}
