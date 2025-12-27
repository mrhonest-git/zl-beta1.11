import { createContext, useContext, useEffect, useState, ReactNode } from 'react';
import { User } from '@supabase/supabase-js';
import { supabase, Player } from '../lib/supabase';

interface AuthContextType {
  user: User | null;
  player: Player | null;
  loading: boolean;
  signUp: (email: string, password: string, username: string, faction: string) => Promise<{ error?: string }>;
  signIn: (email: string, password: string) => Promise<{ error?: string }>;
  signOut: () => Promise<void>;
  resetPassword: (email: string) => Promise<{ error?: string }>;
  refreshPlayer: () => Promise<void>;
}

const AuthContext = createContext<AuthContextType | undefined>(undefined);

export function AuthProvider({ children }: { children: ReactNode }) {
  const [user, setUser] = useState<User | null>(null);
  const [player, setPlayer] = useState<Player | null>(null);
  const [loading, setLoading] = useState(true);

  const fetchPlayer = async (userId: string) => {
    // Apply turn regeneration before fetching player data
    const { data } = await supabase.rpc('apply_turn_regen', {
      player_uuid: userId
    });

    if (data) {
      setPlayer(data);
    }
  };

  const refreshPlayer = async () => {
    if (user) {
      await fetchPlayer(user.id);
    }
  };

  useEffect(() => {
    supabase.auth.getSession().then(({ data: { session } }) => {
      setUser(session?.user ?? null);
      if (session?.user) {
        fetchPlayer(session.user.id);
      }
      setLoading(false);
    });

    const { data: { subscription } } = supabase.auth.onAuthStateChange((_event, session) => {
      (async () => {
        setUser(session?.user ?? null);
        if (session?.user) {
          await fetchPlayer(session.user.id);
        } else {
          setPlayer(null);
        }
        setLoading(false);
      })();
    });

    return () => subscription.unsubscribe();
  }, []);

  const signUp = async (email: string, password: string, username: string, faction: string) => {
    const { data: existingPlayer } = await supabase
      .from('players')
      .select('username')
      .eq('username', username)
      .maybeSingle();

    if (existingPlayer) {
      return { error: 'Username already taken' };
    }

    const { data, error } = await supabase.auth.signUp({
      email,
      password,
    });

    if (error) return { error: error.message };
    if (!data.user) return { error: 'Failed to create user' };

    const { error: playerError } = await supabase
      .from('players')
      .insert({
        id: data.user.id,
        username,
        faction,
      });

    if (playerError) {
      return { error: playerError.message };
    }

    await fetchPlayer(data.user.id);
    return {};
  };

  const signIn = async (email: string, password: string) => {
    const { error } = await supabase.auth.signInWithPassword({
      email,
      password,
    });

    if (error) return { error: error.message };
    return {};
  };

  const signOut = async () => {
    await supabase.auth.signOut();
    setPlayer(null);
  };

  const resetPassword = async (email: string) => {
    const { error } = await supabase.auth.resetPasswordForEmail(email, {
      redirectTo: `${window.location.origin}/reset-password`,
    });

    if (error) return { error: error.message };
    return {};
  };

  return (
    <AuthContext.Provider value={{ user, player, loading, signUp, signIn, signOut, resetPassword, refreshPlayer }}>
      {children}
    </AuthContext.Provider>
  );
}

export function useAuth() {
  const context = useContext(AuthContext);
  if (context === undefined) {
    throw new Error('useAuth must be used within an AuthProvider');
  }
  return context;
}
