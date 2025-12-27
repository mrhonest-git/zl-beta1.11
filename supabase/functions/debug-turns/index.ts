import 'jsr:@supabase/functions-js/edge-runtime.d.ts';
import { createClient } from 'jsr:@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type, Authorization, X-Client-Info, Apikey',
};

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
    
    const url = new URL(req.url);
    const action = url.searchParams.get('action') || 'check';
    
    if (action === 'check') {
      const { data: checkResult, error: checkError } = await supabase
        .rpc('check_turn_regen', { player_uuid: user.id });
      
      if (checkError) {
        return new Response(
          JSON.stringify({ error: checkError.message }),
          {
            status: 500,
            headers: { ...corsHeaders, 'Content-Type': 'application/json' },
          }
        );
      }
      
      return new Response(
        JSON.stringify({
          action: 'check',
          description: 'Simulated turn regeneration (no changes made)',
          result: checkResult,
        }),
        {
          status: 200,
          headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        }
      );
    } else if (action === 'apply') {
      const { data: beforePlayer, error: beforeError } = await supabase
        .from('players')
        .select('turns, last_turn_at')
        .eq('id', user.id)
        .single();
      
      if (beforeError) {
        return new Response(
          JSON.stringify({ error: beforeError.message }),
          {
            status: 500,
            headers: { ...corsHeaders, 'Content-Type': 'application/json' },
          }
        );
      }
      
      const { data: updatedPlayer, error: applyError } = await supabase
        .rpc('apply_turn_regen', { player_uuid: user.id })
        .single();
      
      if (applyError) {
        return new Response(
          JSON.stringify({ error: applyError.message }),
          {
            status: 500,
            headers: { ...corsHeaders, 'Content-Type': 'application/json' },
          }
        );
      }
      
      return new Response(
        JSON.stringify({
          action: 'apply',
          description: 'Turn regeneration applied',
          before: beforePlayer,
          after: {
            turns: updatedPlayer.turns,
            last_turn_at: updatedPlayer.last_turn_at,
          },
          changes: {
            turns_added: updatedPlayer.turns - beforePlayer.turns,
            time_advanced: new Date(updatedPlayer.last_turn_at).getTime() - new Date(beforePlayer.last_turn_at).getTime(),
          },
        }),
        {
          status: 200,
          headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        }
      );
    } else if (action === 'info') {
      const { data: player, error: playerError } = await supabase
        .from('players')
        .select('*')
        .eq('id', user.id)
        .single();
      
      if (playerError) {
        return new Response(
          JSON.stringify({ error: playerError.message }),
          {
            status: 500,
            headers: { ...corsHeaders, 'Content-Type': 'application/json' },
          }
        );
      }
      
      const now = new Date();
      const lastTurn = new Date(player.last_turn_at);
      const elapsedMs = now.getTime() - lastTurn.getTime();
      const elapsedMinutes = elapsedMs / (1000 * 60);
      const intervalsPassed = Math.floor(elapsedMinutes / 5);
      const minutesUntilNext = 5 - (elapsedMinutes % 5);
      
      return new Response(
        JSON.stringify({
          action: 'info',
          description: 'Current player turn information',
          player: {
            id: player.id,
            username: player.username,
            current_turns: player.turns,
            max_turns: 100,
            last_turn_at: player.last_turn_at,
          },
          timing: {
            server_time: now.toISOString(),
            last_turn_time: lastTurn.toISOString(),
            elapsed_minutes: Math.floor(elapsedMinutes * 100) / 100,
            intervals_passed: intervalsPassed,
            minutes_until_next_turn: Math.floor(minutesUntilNext * 100) / 100,
            seconds_until_next_turn: Math.floor((minutesUntilNext * 60) % 60),
          },
          calculations: {
            potential_turns_to_add: Math.min(intervalsPassed, 100 - player.turns),
            would_reach_max: player.turns + intervalsPassed >= 100,
          },
        }),
        {
          status: 200,
          headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        }
      );
    } else {
      return new Response(
        JSON.stringify({ 
          error: 'Invalid action. Use ?action=check, ?action=apply, or ?action=info',
          available_actions: [
            { action: 'check', description: 'Simulate turn regeneration without applying changes' },
            { action: 'apply', description: 'Apply turn regeneration and show before/after' },
            { action: 'info', description: 'Get current turn status and timing information' },
          ],
        }),
        {
          status: 400,
          headers: { ...corsHeaders, 'Content-Type': 'application/json' },
        }
      );
    }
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