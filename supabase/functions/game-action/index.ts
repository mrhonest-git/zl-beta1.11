import 'jsr:@supabase/functions-js/edge-runtime.d.ts';
import { createClient } from 'jsr:@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, POST, PUT, DELETE, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type, Authorization, X-Client-Info, Apikey',
};

interface Player {
  id: string;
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
  last_turn_at: string;
}

interface Quest {
  id: string;
  name: string;
  description: string;
  difficulty: string;
  min_level: number;
  xp_reward_min: number;
  xp_reward_max: number;
  gold_reward_min: number;
  gold_reward_max: number;
  weight: number;
  success_text: string;
  failure_text: string;
}

function seededRandom(seed: string): number {
  let hash = 0;
  for (let i = 0; i < seed.length; i++) {
    const char = seed.charCodeAt(i);
    hash = ((hash << 5) - hash) + char;
    hash = hash & hash;
  }
  const x = Math.sin(hash) * 10000;
  return x - Math.floor(x);
}

function calculateLevelUp(xp: number, currentLevel: number): { level: number; xp: number } {
  let level = currentLevel;
  let remainingXp = xp;
  
  while (true) {
    const xpNeeded = Math.floor(100 * Math.pow(level, 1.5));
    if (remainingXp >= xpNeeded) {
      remainingXp -= xpNeeded;
      level++;
    } else {
      break;
    }
  }
  
  return { level, xp: remainingXp };
}

async function applyTurnRegeneration(supabase: any, userId: string): Promise<Player | null> {
  const { data, error } = await supabase
    .rpc('apply_turn_regen', { player_uuid: userId })
    .single();
  
  if (error) {
    console.error('Turn regeneration error:', error);
    return null;
  }
  
  return data;
}

async function handleWork(supabase: any, userId: string, player: Player) {
  if (player.turns < 1) {
    return { error: 'Not enough turns' };
  }
  
  const baseGold = 10 + (player.level * 2);
  const randomFactor = 0.8 + (Math.random() * 0.4);
  const goldGained = Math.floor(baseGold * randomFactor);
  
  const newGold = player.gold + goldGained;
  const newTurns = player.turns - 1;
  
  const { data, error } = await supabase
    .from('players')
    .update({
      gold: newGold,
      turns: newTurns,
      updated_at: new Date().toISOString(),
    })
    .eq('id', userId)
    .select()
    .single();
  
  if (error) return { error: error.message };
  
  return {
    success: true,
    message: `You worked hard and earned ${goldGained} gold.`,
    player: data,
    rewards: { gold: goldGained },
  };
}

async function handleGather(supabase: any, userId: string, player: Player, resourceType: string) {
  if (player.turns < 1) {
    return { error: 'Not enough turns' };
  }
  
  if (!['food', 'wood', 'stone'].includes(resourceType)) {
    return { error: 'Invalid resource type' };
  }
  
  const baseAmount = 8 + (player.level * 1.5);
  const randomFactor = 0.8 + (Math.random() * 0.4);
  const amountGained = Math.floor(baseAmount * randomFactor);
  
  const updates: any = {
    turns: player.turns - 1,
    updated_at: new Date().toISOString(),
  };
  
  if (resourceType === 'food') updates.food = player.food + amountGained;
  if (resourceType === 'wood') updates.wood = player.wood + amountGained;
  if (resourceType === 'stone') updates.stone = player.stone + amountGained;
  
  const { data, error } = await supabase
    .from('players')
    .update(updates)
    .eq('id', userId)
    .select()
    .single();
  
  if (error) return { error: error.message };
  
  return {
    success: true,
    message: `You gathered ${amountGained} ${resourceType}.`,
    player: data,
    rewards: { [resourceType]: amountGained },
  };
}

async function handleTrain(supabase: any, userId: string, player: Player, statType: string) {
  if (player.turns < 1) {
    return { error: 'Not enough turns' };
  }
  
  if (!['attack', 'defense'].includes(statType)) {
    return { error: 'Invalid stat type' };
  }
  
  const currentStat = statType === 'attack' ? player.attack : player.defense;
  const costMultiplier = 1 + (currentStat / 50);
  const foodCost = Math.floor(5 * costMultiplier);
  
  if (player.food < foodCost) {
    return { error: `Not enough food. Need ${foodCost} food.` };
  }
  
  const gainChance = Math.max(0.5, 1 - (currentStat / 100));
  const statGain = Math.random() < gainChance ? 1 : 0;
  
  const updates: any = {
    food: player.food - foodCost,
    turns: player.turns - 1,
    updated_at: new Date().toISOString(),
  };
  
  if (statType === 'attack') updates.attack = player.attack + statGain;
  if (statType === 'defense') updates.defense = player.defense + statGain;
  
  const { data, error } = await supabase
    .from('players')
    .update(updates)
    .eq('id', userId)
    .select()
    .single();
  
  if (error) return { error: error.message };
  
  const message = statGain > 0
    ? `Training successful! Your ${statType} increased by ${statGain}.`
    : `You trained hard but didn't improve this time. Keep trying!`;
  
  return {
    success: true,
    message,
    player: data,
    rewards: { [statType]: statGain, foodCost },
  };
}

async function handleQuest(supabase: any, userId: string, player: Player) {
  if (player.turns < 2) {
    return { error: 'Not enough turns. Quests require 2 turns.' };
  }
  
  const { data: quests, error: questError } = await supabase
    .from('quests')
    .select('*')
    .lte('min_level', player.level);
  
  if (questError || !quests || quests.length === 0) {
    return { error: 'No available quests' };
  }
  
  const totalWeight = quests.reduce((sum: number, q: Quest) => sum + q.weight, 0);
  let random = Math.random() * totalWeight;
  let selectedQuest: Quest | null = null;
  
  for (const quest of quests) {
    random -= quest.weight;
    if (random <= 0) {
      selectedQuest = quest;
      break;
    }
  }
  
  if (!selectedQuest) selectedQuest = quests[0];
  
  const successChance = 0.7;
  const isSuccess = Math.random() < successChance;
  
  let xpGained = 0;
  let goldGained = 0;
  let resultText = '';
  
  if (isSuccess) {
    xpGained = Math.floor(
      selectedQuest.xp_reward_min +
      Math.random() * (selectedQuest.xp_reward_max - selectedQuest.xp_reward_min)
    );
    goldGained = Math.floor(
      selectedQuest.gold_reward_min +
      Math.random() * (selectedQuest.gold_reward_max - selectedQuest.gold_reward_min)
    );
    resultText = selectedQuest.success_text;
  } else {
    resultText = selectedQuest.failure_text;
  }
  
  const newXp = player.xp + xpGained;
  const { level: newLevel, xp: remainingXp } = calculateLevelUp(newXp, player.level);
  const levelsGained = newLevel - player.level;
  
  const updates: any = {
    xp: remainingXp,
    level: newLevel,
    gold: player.gold + goldGained,
    turns: player.turns - 2,
    updated_at: new Date().toISOString(),
  };
  
  if (levelsGained > 0) {
    updates.max_health = player.max_health + (levelsGained * 10);
    updates.health = Math.min(player.health + (levelsGained * 10), updates.max_health);
    updates.attack = player.attack + levelsGained;
    updates.defense = player.defense + levelsGained;
  }
  
  const { data, error } = await supabase
    .from('players')
    .update(updates)
    .eq('id', userId)
    .select()
    .single();
  
  if (error) return { error: error.message };
  
  let message = `**${selectedQuest.name}**\n\n${selectedQuest.description}\n\n${resultText}`;
  if (isSuccess) {
    message += `\n\nRewards: ${xpGained} XP, ${goldGained} Gold`;
  }
  if (levelsGained > 0) {
    message += `\n\nLevel Up! You are now level ${newLevel}!`;
  }
  
  return {
    success: true,
    message,
    player: data,
    quest: {
      name: selectedQuest.name,
      success: isSuccess,
      xp: xpGained,
      gold: goldGained,
      levelUp: levelsGained > 0,
      newLevel,
    },
  };
}

async function handlePvpAttack(supabase: any, userId: string, player: Player, targetId: string) {
  if (player.turns < 3) {
    return { error: 'Not enough turns. PvP attacks require 3 turns.' };
  }
  
  if (userId === targetId) {
    return { error: 'You cannot attack yourself' };
  }
  
  const { data: target, error: targetError } = await supabase
    .from('players')
    .select('*')
    .eq('id', targetId)
    .single();
  
  if (targetError || !target) {
    return { error: 'Target player not found' };
  }
  
  const battleSeed = `${userId}-${targetId}-${Date.now()}`;
  const rng = seededRandom(battleSeed);
  
  const attackerPower = player.attack + player.level + Math.floor(rng * 10);
  const defenderPower = target.defense + target.level + Math.floor(seededRandom(battleSeed + 'def') * 10);
  
  const isVictory = attackerPower > defenderPower;
  const winnerId = isVictory ? userId : targetId;
  
  let goldStolen = 0;
  let foodStolen = 0;
  let woodStolen = 0;
  let stoneStolen = 0;
  let battleText = '';
  
  if (isVictory) {
    goldStolen = Math.floor(target.gold * 0.1);
    foodStolen = Math.floor(target.food * 0.05);
    woodStolen = Math.floor(target.wood * 0.05);
    stoneStolen = Math.floor(target.stone * 0.05);
    
    battleText = `${player.username} launched a surprise attack on ${target.username}! With ${attackerPower} attack power against ${defenderPower} defense, ${player.username} emerged victorious! Plundered: ${goldStolen} gold, ${foodStolen} food, ${woodStolen} wood, ${stoneStolen} stone.`;
    
    await supabase
      .from('players')
      .update({
        gold: player.gold + goldStolen,
        food: player.food + foodStolen,
        wood: player.wood + woodStolen,
        stone: player.stone + stoneStolen,
        turns: player.turns - 3,
        updated_at: new Date().toISOString(),
      })
      .eq('id', userId);
    
    await supabase
      .from('players')
      .update({
        gold: Math.max(0, target.gold - goldStolen),
        food: Math.max(0, target.food - foodStolen),
        wood: Math.max(0, target.wood - woodStolen),
        stone: Math.max(0, target.stone - stoneStolen),
      })
      .eq('id', targetId);
  } else {
    battleText = `${player.username} attacked ${target.username}, but ${target.username}'s defenses held strong! With only ${attackerPower} attack power against ${defenderPower} defense, the assault was repelled. ${player.username} retreated empty-handed.`;
    
    await supabase
      .from('players')
      .update({
        turns: player.turns - 3,
        updated_at: new Date().toISOString(),
      })
      .eq('id', userId);
  }
  
  await supabase
    .from('battle_logs')
    .insert({
      attacker_id: userId,
      defender_id: targetId,
      attacker_username: player.username,
      defender_username: target.username,
      winner_id: winnerId,
      attacker_power: attackerPower,
      defender_power: defenderPower,
      gold_stolen: goldStolen,
      food_stolen: foodStolen,
      wood_stolen: woodStolen,
      stone_stolen: stoneStolen,
      battle_seed: battleSeed,
      battle_text: battleText,
    });
  
  const { data: updatedPlayer } = await supabase
    .from('players')
    .select('*')
    .eq('id', userId)
    .single();
  
  return {
    success: true,
    message: battleText,
    player: updatedPlayer,
    battle: {
      victory: isVictory,
      attackerPower,
      defenderPower,
      spoils: {
        gold: goldStolen,
        food: foodStolen,
        wood: woodStolen,
        stone: stoneStolen,
      },
    },
  };
}

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response(null, {
      status: 200,
      headers: corsHeaders,
    });
  }
  
  try {
    const supabaseUrl = Deno.env.get('SUPABASE_URL')!;
    const supabaseKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
    const authHeader = req.headers.get('Authorization')!;
    
    const supabase = createClient(supabaseUrl, supabaseKey, {
      global: {
        headers: { Authorization: authHeader },
      },
    });
    
    const { data: { user }, error: userError } = await supabase.auth.getUser();
    
    if (userError || !user) {
      return new Response(
        JSON.stringify({ error: 'Unauthorized' }),
        {
          status: 401,
          headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        }
      );
    }
    
    const { action, resourceType, statType, targetId } = await req.json();
    
    const player = await applyTurnRegeneration(supabase, user.id);
    
    if (!player) {
      return new Response(
        JSON.stringify({ error: 'Player not found or turn regeneration failed' }),
        {
          status: 404,
          headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        }
      );
    }
    
    let result;
    
    switch (action) {
      case 'work':
        result = await handleWork(supabase, user.id, player);
        break;
      case 'gather':
        result = await handleGather(supabase, user.id, player, resourceType);
        break;
      case 'train':
        result = await handleTrain(supabase, user.id, player, statType);
        break;
      case 'quest':
        result = await handleQuest(supabase, user.id, player);
        break;
      case 'pvp_attack':
        result = await handlePvpAttack(supabase, user.id, player, targetId);
        break;
      default:
        result = { error: 'Invalid action' };
    }
    
    if (result.error) {
      return new Response(
        JSON.stringify({ error: result.error }),
        {
          status: 400,
          headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        }
      );
    }
    
    return new Response(
      JSON.stringify(result),
      {
        status: 200,
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      }
    );
  } catch (error) {
    return new Response(
      JSON.stringify({ error: error.message }),
      {
        status: 500,
        headers: { ...corsHeaders, 'Content-Type': 'application/json' },
      }
    );
  }
});