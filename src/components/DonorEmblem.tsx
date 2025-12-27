interface DonorEmblemProps {
  tier: 'NONE' | 'GREEN' | 'ORANGE' | 'RED' | 'PURPLE';
  size?: 'small' | 'large';
}

const TIER_COLORS = {
  NONE: { outer: '#374151', inner: '#1f2937', highlight: '#4b5563' },
  GREEN: { outer: '#10b981', inner: '#059669', highlight: '#34d399' },
  ORANGE: { outer: '#f97316', inner: '#ea580c', highlight: '#fb923c' },
  RED: { outer: '#ef4444', inner: '#dc2626', highlight: '#f87171' },
  PURPLE: { outer: '#a855f7', inner: '#9333ea', highlight: '#c084fc' }
};

const TIER_LABELS = {
  NONE: 'No Donor Status',
  GREEN: 'Green Donor ($5+)',
  ORANGE: 'Orange Donor ($25+)',
  RED: 'Red Donor ($50+)',
  PURPLE: 'Purple Donor ($100+)'
};

export default function DonorEmblem({ tier, size = 'small' }: DonorEmblemProps) {
  if (tier === 'NONE') return null;

  const colors = TIER_COLORS[tier];
  const dimensions = size === 'small' ? 16 : 48;
  const ringWidth = size === 'small' ? 2 : 4;
  const highlightSize = size === 'small' ? 4 : 12;
  const highlightOffset = size === 'small' ? 3 : 10;

  return (
    <div
      className="inline-flex items-center justify-center flex-shrink-0"
      style={{
        width: dimensions,
        height: dimensions,
        borderRadius: '50%',
        backgroundColor: colors.outer,
        boxShadow: `inset 0 ${ringWidth}px ${ringWidth * 2}px rgba(0,0,0,0.3), 0 2px 4px rgba(0,0,0,0.2)`,
        position: 'relative'
      }}
      aria-label={TIER_LABELS[tier]}
      title={TIER_LABELS[tier]}
    >
      <div
        style={{
          width: dimensions - ringWidth * 2,
          height: dimensions - ringWidth * 2,
          borderRadius: '50%',
          backgroundColor: colors.inner,
          position: 'relative',
          overflow: 'hidden'
        }}
      >
        <div
          style={{
            position: 'absolute',
            top: highlightOffset,
            left: highlightOffset,
            width: highlightSize,
            height: highlightSize,
            borderRadius: '50%',
            backgroundColor: colors.highlight,
            opacity: 0.6,
            filter: 'blur(1px)'
          }}
        />
      </div>
    </div>
  );
}
