import DonorEmblem from './DonorEmblem';

interface UsernameDisplayProps {
  username: string;
  donorTier?: 'NONE' | 'GREEN' | 'ORANGE' | 'RED' | 'PURPLE';
  className?: string;
  emblemSize?: 'small' | 'large';
  playerId?: string;
  clickable?: boolean;
}

export default function UsernameDisplay({
  username,
  donorTier = 'NONE',
  className = '',
  emblemSize = 'small',
  playerId,
  clickable = true
}: UsernameDisplayProps) {
  const handleClick = () => {
    if (clickable && playerId) {
      window.dispatchEvent(new CustomEvent('navigate', {
        detail: { page: 'profile', params: { playerId } }
      }));
    }
  };

  return (
    <span
      className={`inline-flex items-center gap-1.5 ${className} ${clickable && playerId ? 'cursor-pointer hover:text-yellow-400 transition-colors' : ''}`}
      onClick={handleClick}
    >
      <DonorEmblem tier={donorTier} size={emblemSize} />
      <span>{username}</span>
    </span>
  );
}
