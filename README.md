# Realm of Gods - Browser-Based Text RPG

A full-stack turn-based text RPG inspired by early 2000s browser games. Built with React, TypeScript, Tailwind CSS, and Supabase.

## Features

- **Turn-Based Gameplay**: Turns regenerate at +1 every 5 minutes (capped at 100)
- **Multiple Actions**: Work, Gather Resources, Train Stats, Complete Quests, PvP Combat
- **Faction System**: Choose from 4 patron gods (Zeus, Hades, Poseidon, Athena)
- **Player Progression**: Level up, gain XP, increase stats
- **PvP Combat**: Attack other players with deterministic combat resolution
- **Resource Management**: Gold, Food, Wood, Stone
- **Leaderboard**: Compete with other players

## Tech Stack

- **Frontend**: React 18, TypeScript, Tailwind CSS, Vite
- **Backend**: Supabase (PostgreSQL + Row Level Security + Edge Functions)
- **Authentication**: Supabase Auth (email/password)
- **Security**: Server-side action validation, RLS policies, anti-cheat measures

## Setup Instructions

### 1. Supabase Configuration

The database migrations and edge functions have already been deployed. You need to configure your environment variables:

1. Copy `.env.example` to `.env`:
   ```bash
   cp .env.example .env
   ```

2. Fill in your Supabase credentials in `.env`:
   ```
   VITE_SUPABASE_URL=your_supabase_project_url
   VITE_SUPABASE_ANON_KEY=your_supabase_anon_key
   ```

   You can find these values in your Supabase project dashboard under Settings > API.

### 2. Database Setup

The following has been automatically deployed:

- **Tables**: `players`, `quests`, `battle_logs`
- **RLS Policies**: Secure row-level security for all tables
- **Seed Data**: 15 quests with varying difficulties
- **Indexes**: Optimized for leaderboard and battle log queries

### 3. Game Actions (PostgreSQL RPC Functions)

All game actions are implemented as PostgreSQL RPC functions for maximum performance and consistency:

**action_work(player_uuid)** - Earn gold:
- Calls `apply_turn_regen` first
- Requires 1 turn
- Returns gold based on level + randomization
- Logs to `action_logs` table

**action_gather(player_uuid, resource_type)** - Gather resources:
- Calls `apply_turn_regen` first
- Requires 1 turn
- Gathers food/wood/stone
- Amount scales with level

**action_train(player_uuid, stat_type)** - Train stats:
- Calls `apply_turn_regen` first
- Requires 1 turn + food (cost increases with stat)
- Trains attack or defense
- Diminishing returns (success chance decreases)

**action_quest(player_uuid)** - Complete quest:
- Calls `apply_turn_regen` first
- Requires 2 turns
- Weighted random quest selection
- 70% success chance
- XP/gold rewards, handles level-ups

**action_pvp_attack(player_uuid, target_uuid)** - PvP combat:
- Calls `apply_turn_regen` first
- Requires 3 turns
- Deterministic combat with stored RNG seed
- Winner steals 10% gold, 5% resources
- Logs to both `action_logs` and `battle_logs`

### 4. Action Logging

The `action_logs` table records every action:
- Action type, result text, rewards, costs
- Success/failure status
- Real-time updates via Supabase Realtime
- Displayed in old-school text log format

### 5. Edge Functions

**debug-turns** - Debug/test endpoint for turn regeneration:
- `?action=check` - Simulate turn regen without applying changes
- `?action=apply` - Apply turn regen and show before/after
- `?action=info` - Get current turn status and timing

### 6. Server-Side Turn Regeneration

Turn regeneration is handled entirely server-side using PostgreSQL functions:

**apply_turn_regen(player_uuid)** - Core regeneration function:
- Calculates elapsed time since `last_turn_at`
- Determines full 5-minute intervals passed
- Adds turns (capped at 100)
- Updates `last_turn_at` by exact intervals
- Returns updated player state

**check_turn_regen(player_uuid)** - Debug function:
- Simulates regeneration without updating
- Returns calculation details as JSON
- Useful for testing and verification

The `game-action` Edge Function calls `apply_turn_regen` before every action to ensure players always have the most current turn count. This prevents:
- Client-side time manipulation
- Race conditions in concurrent requests
- Inconsistent turn calculations
- Timezone-related bugs

### 7. Running the Application

Install dependencies and start the dev server:

```bash
npm install
npm run dev
```

The application will be available at `http://localhost:5173`

### 8. Testing Turn Regeneration

You can test the server-side turn regeneration using the debug endpoint:

```bash
# Get current turn status and timing info
curl "${SUPABASE_URL}/functions/v1/debug-turns?action=info" \
  -H "Authorization: Bearer ${USER_TOKEN}"

# Check what would happen without applying changes
curl "${SUPABASE_URL}/functions/v1/debug-turns?action=check" \
  -H "Authorization: Bearer ${USER_TOKEN}"

# Apply turn regeneration and see before/after
curl "${SUPABASE_URL}/functions/v1/debug-turns?action=apply" \
  -H "Authorization: Bearer ${USER_TOKEN}"
```

Or test directly in PostgreSQL:

```sql
-- Check turn regeneration (read-only)
SELECT check_turn_regen('your-player-uuid');

-- Apply turn regeneration
SELECT * FROM apply_turn_regen('your-player-uuid');
```

**Test Scenarios:**

1. **Fresh player** - Should have 100 turns
2. **After spending turns** - Spend some turns, wait 5+ minutes, verify regeneration
3. **At max capacity** - Verify turns don't exceed 100
4. **Multiple intervals** - Wait 15 minutes, verify 3 turns regenerated
5. **Partial intervals** - Wait 7 minutes, verify only 1 turn regenerated (not 1.4)

## Game Mechanics

### Turn Regeneration
- Players start with 100 turns
- Turns regenerate at +1 every 5 minutes
- Maximum capacity: 100 turns

### Actions & Costs
- **Work**: 1 turn - Gain 10-30 gold based on level
- **Gather**: 1 turn - Collect 8-15 of chosen resource (food/wood/stone)
- **Train**: 1 turn + 5+ food - Increase attack or defense (diminishing returns)
- **Quest**: 2 turns - Random encounter with XP and gold rewards
- **PvP Attack**: 3 turns - Combat with another player

### Leveling System
- Gain XP from quests
- XP required for next level: `100 × level^1.5`
- Each level grants: +10 max health, +1 attack, +1 defense

### PvP Combat
- Attacker Power = attack + level + random(0-10)
- Defender Power = defense + level + random(0-10)
- Winner steals: 10% gold, 5% food, 5% wood, 5% stone
- All battles logged with deterministic RNG seed

### Quest Difficulties
- **Easy**: Levels 1+, small rewards
- **Medium**: Levels 2-4+, moderate rewards
- **Hard**: Levels 5-7+, large rewards
- **Epic**: Levels 8-10+, massive rewards

## Security Features

- All game actions executed server-side via Edge Functions
- Row Level Security (RLS) prevents unauthorized data access
- Players can only modify their own data
- Deterministic combat with stored RNG seeds for replay/verification
- No client-side state manipulation possible

## Project Structure

```
src/
├── components/
│   └── Layout.tsx          # Main layout with navigation
├── contexts/
│   └── AuthContext.tsx     # Authentication state management
├── lib/
│   └── supabase.ts         # Supabase client & types
├── pages/
│   ├── Auth.tsx            # Login/Signup page
│   ├── Dashboard.tsx       # Main game dashboard
│   ├── Quest.tsx           # Quest system
│   ├── PvP.tsx             # Player vs Player combat
│   ├── BattleLog.tsx       # Battle history
│   ├── Profile.tsx         # Player profile
│   └── Leaderboard.tsx     # Rankings
├── App.tsx                 # Main app component
└── main.tsx                # Entry point

supabase/
└── functions/
    └── game-action/        # Edge Function for game logic
        └── index.ts
```

## Database Schema

### Players Table
- Core stats: level, xp, gold, attack, defense, health
- Resources: food, wood, stone, favor
- Game state: turns, last_turn_at
- Faction: Zeus, Hades, Poseidon, or Athena

### Quests Table
- 15 pre-seeded quests
- Weighted random selection
- Variable rewards based on difficulty

### Battle Logs Table
- Complete PvP combat history
- Attacker/defender stats
- Resources stolen
- Deterministic RNG seed storage

## Anti-Cheat Measures

1. All state changes validated server-side
2. Turn regeneration calculated on server
3. Combat resolution uses server timestamp for RNG seed
4. Resource costs verified before action execution
5. RLS policies prevent direct database manipulation

## Development

Build for production:
```bash
npm run build
```

Run linter:
```bash
npm run lint
```

Type check:
```bash
npm run typecheck
```

## Gameplay Tips

- Keep your turns near max capacity by playing regularly
- Train consistently to improve combat effectiveness
- Complete quests for the fastest XP gain
- Choose your PvP targets wisely based on their defense
- Manage resources carefully - food is needed for training

## Credits

Built as an MVP demonstration of full-stack browser RPG mechanics with modern web technologies and secure backend architecture.
