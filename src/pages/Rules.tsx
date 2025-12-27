import { useState, useEffect } from 'react';
import { useTheme } from '../contexts/ThemeContext';
import { supabase } from '../lib/supabase';
import { Shield } from 'lucide-react';

interface RulesData {
  content: string;
  updated_at: string;
  has_accepted: boolean;
}

export default function Rules() {
  const { theme } = useTheme();
  const [rules, setRules] = useState<RulesData | null>(null);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    loadRules();
  }, []);

  const loadRules = async () => {
    try {
      const { data, error } = await supabase.rpc('get_game_rules');

      if (error) throw error;

      if (data && data.success) {
        setRules({
          content: data.content,
          updated_at: data.updated_at,
          has_accepted: data.has_accepted,
        });
      }
    } catch (error) {
      console.error('Error loading rules:', error);
    } finally {
      setLoading(false);
    }
  };

  const formatDate = (timestamp: string) => {
    const date = new Date(timestamp);
    return date.toLocaleDateString('en-US', {
      year: 'numeric',
      month: 'long',
      day: 'numeric',
    });
  };

  if (loading) {
    return (
      <div className={`min-h-screen flex items-center justify-center transition-colors duration-300 ${
        theme === 'dark' ? 'bg-zinc-950' : 'bg-gray-50'
      }`}>
        <div className={`transition-colors duration-300 ${
          theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'
        }`}>
          Loading...
        </div>
      </div>
    );
  }

  if (!rules) {
    return (
      <div className={`min-h-screen flex items-center justify-center transition-colors duration-300 ${
        theme === 'dark' ? 'bg-zinc-950' : 'bg-gray-50'
      }`}>
        <div className="text-red-500">Failed to load rules</div>
      </div>
    );
  }

  return (
    <div className={`min-h-screen py-8 transition-colors duration-300 ${
      theme === 'dark' ? 'bg-zinc-950' : 'bg-gray-50'
    }`}>
      <div className="max-w-3xl mx-auto px-4">
        <div className={`border-2 shadow-lg transition-colors duration-300 ${
          theme === 'dark'
            ? 'bg-zinc-950 border-yellow-600/30 shadow-black/50'
            : 'bg-white border-yellow-500/40 shadow-gray-300/50'
        }`}>
          <div className={`border-b-2 px-4 py-3 transition-colors duration-300 ${
            theme === 'dark'
              ? 'bg-gradient-to-r from-yellow-600 to-yellow-500 border-yellow-600'
              : 'bg-gradient-to-r from-yellow-600 to-yellow-500 border-yellow-600'
          }`}>
            <div className="flex items-center gap-3">
              <Shield className="text-black" size={24} />
              <h1 className="text-black font-bold text-xl font-sans">RULES & EXPECTATIONS</h1>
            </div>
          </div>

          <div className={`p-6 transition-colors duration-300 ${
            theme === 'dark' ? 'bg-zinc-900/50' : 'bg-gray-50'
          }`}>
            <div className="mb-6">
              <pre className={`text-sm leading-relaxed whitespace-pre-wrap font-mono transition-colors duration-300 ${
                theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'
              }`}>
{rules.content}
              </pre>
            </div>

            <div className={`border-t-2 pt-4 mt-6 transition-colors duration-300 ${
              theme === 'dark' ? 'border-yellow-900/30' : 'border-yellow-500/30'
            }`}>
              <div className={`text-xs space-y-1 transition-colors duration-300 ${
                theme === 'dark' ? 'text-gray-600' : 'text-gray-700'
              }`}>
                <p>Last Updated: {formatDate(rules.updated_at)}</p>
                {rules.has_accepted && (
                  <p className="text-green-600">You have accepted the current rules.</p>
                )}
              </div>
            </div>
          </div>
        </div>

        <div className={`mt-6 text-center text-xs transition-colors duration-300 ${
          theme === 'dark' ? 'text-gray-600' : 'text-gray-700'
        }`}>
          <p>By playing this game, you agree to follow these rules.</p>
          <p>Violations may result in penalties, resets, or bans at admin discretion.</p>
        </div>
      </div>
    </div>
  );
}
