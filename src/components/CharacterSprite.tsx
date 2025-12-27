import { useMemo } from 'react';
import { Info } from 'lucide-react';

interface CharacterSpriteProps {
  attack: number;
  defense: number;
  xp: number;
  faction: string;
  health: number;
  maxHealth: number;
  username?: string;
}

export default function CharacterSprite({ attack, defense, xp, faction, health, maxHealth, username }: CharacterSpriteProps) {
  const stage = useMemo(() => {
    const totalPower = attack + defense;

    if (totalPower < 20) return 'novice';
    if (totalPower < 40) return 'warrior';
    if (totalPower < 80) return 'hero';
    if (totalPower < 150) return 'champion';
    return 'legend';
  }, [attack, defense]);

  const isLowHealth = health < maxHealth * 0.3;

  const getStageTitle = () => {
    switch (stage) {
      case 'novice': return 'Novice';
      case 'warrior': return 'Warrior';
      case 'hero': return 'Hero';
      case 'champion': return 'Champion';
      case 'legend': return 'Legend';
      default: return 'Novice';
    }
  };

  const getFactionColor = () => {
    switch (faction) {
      case 'Ares': return '#ef4444'; // red
      case 'Athena': return '#3b82f6'; // blue
      case 'Hermes': return '#10b981'; // green
      case 'Hades': return '#8b5cf6'; // purple
      case 'Zeus': return '#f59e0b'; // yellow/gold
      default: return '#eab308';
    }
  };

  const color = getFactionColor();

  return (
    <div className="flex flex-col items-center gap-2 p-4 bg-zinc-900/30 border-2 border-yellow-600/20">
      {/* Username or Stage Title */}
      <div className="text-xs font-bold text-yellow-500 tracking-wider">
        {username || getStageTitle()}
      </div>

      {/* Sprite Container */}
      <div className="relative">
        <svg
          width="120"
          height="120"
          viewBox="0 0 24 24"
          className={`pixel-art ${isLowHealth ? 'opacity-60' : ''}`}
          style={{ imageRendering: 'pixelated' }}
        >
          {/* Novice - Basic character */}
          {stage === 'novice' && (
            <g>
              {/* Head */}
              <rect x="10" y="6" width="4" height="4" fill="#fbbf24" />
              {/* Eyes */}
              <rect x="10.5" y="7" width="1" height="1" fill="#000" />
              <rect x="12.5" y="7" width="1" height="1" fill="#000" />
              {/* Body */}
              <rect x="9" y="10" width="6" height="6" fill={color} opacity="0.7" />
              {/* Arms */}
              <rect x="8" y="11" width="1" height="3" fill="#fbbf24" />
              <rect x="15" y="11" width="1" height="3" fill="#fbbf24" />
              {/* Legs */}
              <rect x="10" y="16" width="2" height="4" fill="#92400e" />
              <rect x="12" y="16" width="2" height="4" fill="#92400e" />
              {/* Stick weapon */}
              <rect x="7" y="12" width="1" height="5" fill="#78350f" />
            </g>
          )}

          {/* Warrior - Stronger pose, better weapon */}
          {stage === 'warrior' && (
            <g>
              {/* Head */}
              <rect x="10" y="5" width="4" height="4" fill="#fbbf24" />
              {/* Helmet */}
              <rect x="9" y="5" width="6" height="1" fill="#71717a" />
              {/* Eyes */}
              <rect x="10.5" y="6.5" width="1" height="1" fill="#000" />
              <rect x="12.5" y="6.5" width="1" height="1" fill="#000" />
              {/* Body with armor */}
              <rect x="9" y="9" width="6" height="6" fill={color} />
              <rect x="9" y="9" width="6" height="1" fill="#71717a" opacity="0.8" />
              {/* Arms */}
              <rect x="8" y="10" width="1" height="4" fill="#fbbf24" />
              <rect x="15" y="10" width="1" height="4" fill="#fbbf24" />
              {/* Legs */}
              <rect x="10" y="15" width="2" height="5" fill="#92400e" />
              <rect x="12" y="15" width="2" height="5" fill="#92400e" />
              {/* Sword */}
              <rect x="6" y="10" width="2" height="1" fill="#71717a" />
              <rect x="7" y="11" width="1" height="4" fill="#a8a29e" />
            </g>
          )}

          {/* Hero - Heroic stance, cape */}
          {stage === 'hero' && (
            <g>
              {/* Cape */}
              <path d="M 9 9 L 7 11 L 7 16 L 9 15 Z" fill={color} opacity="0.5" />
              <path d="M 15 9 L 17 11 L 17 16 L 15 15 Z" fill={color} opacity="0.5" />
              {/* Head */}
              <rect x="10" y="4" width="4" height="4" fill="#fbbf24" />
              {/* Crown/Helmet */}
              <rect x="9" y="4" width="6" height="1" fill="#eab308" />
              <rect x="10" y="3" width="1" height="1" fill="#eab308" />
              <rect x="13" y="3" width="1" height="1" fill="#eab308" />
              {/* Eyes */}
              <rect x="10.5" y="5.5" width="1" height="1" fill="#000" />
              <rect x="12.5" y="5.5" width="1" height="1" fill="#000" />
              {/* Armored Body */}
              <rect x="9" y="8" width="6" height="7" fill={color} />
              <rect x="10" y="9" width="4" height="1" fill="#eab308" opacity="0.8" />
              <rect x="10" y="11" width="4" height="1" fill="#eab308" opacity="0.8" />
              {/* Arms */}
              <rect x="8" y="9" width="1" height="4" fill="#fbbf24" />
              <rect x="15" y="9" width="1" height="4" fill="#fbbf24" />
              {/* Legs */}
              <rect x="10" y="15" width="2" height="6" fill="#71717a" />
              <rect x="12" y="15" width="2" height="6" fill="#71717a" />
              {/* Sword with glow */}
              <rect x="5" y="9" width="3" height="1" fill="#eab308" />
              <rect x="6" y="10" width="1" height="5" fill="#d4d4d8" />
              <rect x="5.5" y="10" width="0.5" height="5" fill="#fef08a" opacity="0.6" />
            </g>
          )}

          {/* Champion - Larger, more imposing */}
          {stage === 'champion' && (
            <g>
              {/* Flowing Cape */}
              <path d="M 8 8 L 5 10 L 5 17 L 8 15 Z" fill={color} opacity="0.6" />
              <path d="M 16 8 L 19 10 L 19 17 L 16 15 Z" fill={color} opacity="0.6" />
              {/* Head */}
              <rect x="10" y="3" width="4" height="4" fill="#fbbf24" />
              {/* Heroic Helmet */}
              <rect x="9" y="3" width="6" height="2" fill="#eab308" />
              <rect x="11" y="2" width="2" height="1" fill="#eab308" />
              <rect x="9" y="3" width="1" height="3" fill="#eab308" opacity="0.7" />
              <rect x="14" y="3" width="1" height="3" fill="#eab308" opacity="0.7" />
              {/* Eyes glowing */}
              <rect x="10.5" y="4.5" width="1" height="1" fill="#fef08a" />
              <rect x="12.5" y="4.5" width="1" height="1" fill="#fef08a" />
              {/* Heavy Armor Body */}
              <rect x="8" y="7" width="8" height="8" fill={color} />
              <rect x="9" y="8" width="6" height="1" fill="#eab308" />
              <rect x="9" y="10" width="6" height="1" fill="#eab308" />
              <rect x="9" y="12" width="6" height="1" fill="#eab308" />
              {/* Arms */}
              <rect x="7" y="8" width="1" height="5" fill="#fbbf24" />
              <rect x="16" y="8" width="1" height="5" fill="#fbbf24" />
              {/* Legs */}
              <rect x="9" y="15" width="3" height="7" fill="#71717a" />
              <rect x="12" y="15" width="3" height="7" fill="#71717a" />
              {/* Legendary Sword */}
              <rect x="4" y="8" width="4" height="1.5" fill="#fef08a" />
              <rect x="5" y="9.5" width="1.5" height="6" fill="#fef08a" />
              <rect x="4" y="9.5" width="0.5" height="6" fill="#fff" opacity="0.8" />
            </g>
          )}

          {/* Legend - Godlike appearance */}
          {stage === 'legend' && (
            <g>
              {/* Divine Aura */}
              <circle cx="12" cy="12" r="11" fill={color} opacity="0.1" />
              <circle cx="12" cy="12" r="9.5" fill={color} opacity="0.1" />
              {/* Epic Cape */}
              <path d="M 7 7 L 3 9 L 3 18 L 7 16 Z" fill={color} opacity="0.7" />
              <path d="M 17 7 L 21 9 L 21 18 L 17 16 Z" fill={color} opacity="0.7" />
              {/* Head */}
              <rect x="10" y="2" width="4" height="4" fill="#fbbf24" />
              {/* Divine Crown */}
              <rect x="8" y="2" width="8" height="1.5" fill="#fef08a" />
              <rect x="10" y="0.5" width="1" height="1.5" fill="#fef08a" />
              <rect x="13" y="0.5" width="1" height="1.5" fill="#fef08a" />
              <rect x="11.5" y="0" width="1" height="1" fill="#fff" />
              {/* Glowing Eyes */}
              <rect x="10.5" y="3.5" width="1" height="1.5" fill="#fef08a" />
              <rect x="12.5" y="3.5" width="1" height="1.5" fill="#fef08a" />
              <rect x="10" y="3.5" width="0.5" height="1.5" fill="#fff" opacity="0.8" />
              <rect x="13" y="3.5" width="0.5" height="1.5" fill="#fff" opacity="0.8" />
              {/* Legendary Armor */}
              <rect x="7" y="6" width="10" height="9" fill={color} />
              <rect x="8" y="7" width="8" height="1" fill="#fef08a" />
              <rect x="8" y="9" width="8" height="1" fill="#fef08a" />
              <rect x="8" y="11" width="8" height="1" fill="#fef08a" />
              <rect x="8" y="13" width="8" height="1" fill="#fef08a" />
              {/* Arms */}
              <rect x="6" y="7" width="1" height="6" fill="#fbbf24" />
              <rect x="17" y="7" width="1" height="6" fill="#fbbf24" />
              {/* Legs */}
              <rect x="8" y="15" width="4" height="8" fill="#71717a" />
              <rect x="12" y="15" width="4" height="8" fill="#71717a" />
              {/* Divine Weapon */}
              <rect x="2" y="7" width="5" height="2" fill="#fff" opacity="0.9" />
              <rect x="3.5" y="9" width="2" height="7" fill="#fef08a" />
              <rect x="3" y="9" width="1" height="7" fill="#fff" opacity="0.9" />
              {/* Weapon Glow */}
              <circle cx="4.5" cy="8" r="1.5" fill="#fef08a" opacity="0.4" />
              <circle cx="4.5" cy="12.5" r="2" fill="#fef08a" opacity="0.3" />
            </g>
          )}

          {/* Low health overlay */}
          {isLowHealth && (
            <g>
              <circle cx="11" cy="7" r="0.5" fill="#ef4444" opacity="0.8" />
              <circle cx="13" cy="7" r="0.5" fill="#ef4444" opacity="0.8" />
            </g>
          )}
        </svg>

        {/* Status effects */}
        {isLowHealth && (
          <div className="absolute -top-1 -right-1 animate-pulse">
            <div className="w-3 h-3 bg-red-500 rounded-full border border-red-700"></div>
          </div>
        )}
      </div>

      {/* Power Level Indicator */}
      <div className="text-center">
        <div className="flex items-center justify-center gap-1 group relative">
          <div className="text-xs text-gray-600">Power Level</div>
          <Info size={12} className="text-gray-600 cursor-help" />
          <div className="absolute bottom-full mb-2 hidden group-hover:block bg-black border-2 border-yellow-600 px-3 py-2 text-xs text-yellow-500 whitespace-nowrap z-10 rounded">
            Power = Attack + Defense
          </div>
        </div>
        <div className="text-sm font-bold" style={{ color }}>
          {attack + defense}
        </div>
      </div>

      {/* Stage Progress */}
      <div className="w-full">
        <div className="h-1 bg-zinc-800 rounded-full overflow-hidden">
          <div
            className="h-full bg-gradient-to-r from-yellow-600 to-yellow-500 transition-all duration-500"
            style={{
              width: `${Math.min(100, ((attack + defense) % 20) * 5)}%`
            }}
          ></div>
        </div>
        <div className="text-[10px] text-gray-600 text-center mt-1">
          Next evolution at {Math.ceil((attack + defense) / 20) * 20}
        </div>
      </div>
    </div>
  );
}
