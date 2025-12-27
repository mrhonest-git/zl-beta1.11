import { createClient } from '@supabase/supabase-js';

const supabaseUrl = import.meta.env.VITE_SUPABASE_URL;
const supabaseAnonKey = import.meta.env.VITE_SUPABASE_ANON_KEY;

if (!supabaseUrl || !supabaseAnonKey) {
  throw new Error('Missing Supabase environment variables');
}

export const supabase = createClient(supabaseUrl, supabaseAnonKey);

export interface Player {
  id: string;
  player_id: string;
  username: string;
  faction: string;
  level: number;
  xp: number;
  gold: number;
  food: number;
  wood: number;
  stone: number;
  favor: number;
  attack: number;
  defense: number;
  health: number;
  max_health: number;
  turns: number;
  donor_tier?: string;
  last_turn_at: string;
  last_attacked_by: string | null;
  last_attacked_at: string | null;
  last_health_regen_at: string;
  created_at: string;
  updated_at: string;
}

export interface BattleLog {
  id: string;
  attacker_id: string;
  defender_id: string;
  attacker_username: string;
  defender_username: string;
  winner_id: string;
  attacker_power: number;
  defender_power: number;
  gold_stolen: number;
  food_stolen: number;
  wood_stolen: number;
  stone_stolen: number;
  battle_seed: string;
  battle_text: string;
  created_at: string;
}
