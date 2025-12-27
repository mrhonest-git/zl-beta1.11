import { useState, useEffect } from 'react';
import { supabase } from '../lib/supabase';
import { useTheme } from '../contexts/ThemeContext';
import { Zap, Shield } from 'lucide-react';

export default function ResetPassword() {
  const { theme } = useTheme();
  const [password, setPassword] = useState('');
  const [confirmPassword, setConfirmPassword] = useState('');
  const [error, setError] = useState('');
  const [success, setSuccess] = useState(false);
  const [loading, setLoading] = useState(false);
  const [validToken, setValidToken] = useState(false);

  useEffect(() => {
    const hashParams = new URLSearchParams(window.location.hash.substring(1));
    const accessToken = hashParams.get('access_token');
    const type = hashParams.get('type');

    if (type === 'recovery' && accessToken) {
      setValidToken(true);
    }
  }, []);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setError('');
    setLoading(true);

    if (password.length < 6) {
      setError('Password must be at least 6 characters');
      setLoading(false);
      return;
    }

    if (password !== confirmPassword) {
      setError('Passwords do not match');
      setLoading(false);
      return;
    }

    const { error } = await supabase.auth.updateUser({
      password: password,
    });

    if (error) {
      setError(error.message);
    } else {
      setSuccess(true);
      setTimeout(() => {
        window.location.href = '/';
      }, 3000);
    }

    setLoading(false);
  };

  if (!validToken) {
    return (
      <div className={`min-h-screen ${theme === 'dark' ? 'bg-gradient-to-b from-gray-900 via-black to-gray-900' : 'bg-gradient-to-b from-gray-50 via-white to-gray-50'} flex items-center justify-center p-4 font-mono transition-colors duration-300`}>
        <div className="max-w-md w-full">
          <div className={`${theme === 'dark' ? 'bg-black' : 'bg-white'} border-4 border-red-500 p-8 shadow-2xl shadow-red-500/20 transition-colors duration-300`}>
            <div className="text-center">
              <h2 className="text-3xl font-bold text-red-500 mb-4 transition-colors duration-300">Invalid Reset Link</h2>
              <p className={`${theme === 'dark' ? 'text-gray-400' : 'text-gray-600'} mb-6 transition-colors duration-300`}>
                This password reset link is invalid or has expired. Please request a new one.
              </p>
              <button
                onClick={() => window.location.href = '/'}
                className={`w-full ${theme === 'dark' ? 'bg-yellow-500 hover:bg-yellow-600 border-yellow-600' : 'bg-yellow-600 hover:bg-yellow-700 border-yellow-700'} text-black font-bold py-3 border-2 transition-colors duration-300`}
              >
                Return to Sign In
              </button>
            </div>
          </div>
        </div>
      </div>
    );
  }

  if (success) {
    return (
      <div className={`min-h-screen ${theme === 'dark' ? 'bg-gradient-to-b from-gray-900 via-black to-gray-900' : 'bg-gradient-to-b from-gray-50 via-white to-gray-50'} flex items-center justify-center p-4 font-mono transition-colors duration-300`}>
        <div className="max-w-md w-full">
          <div className={`${theme === 'dark' ? 'bg-black' : 'bg-white'} border-4 border-green-500 p-8 shadow-2xl shadow-green-500/20 transition-colors duration-300`}>
            <div className="text-center">
              <Shield className="w-16 h-16 text-green-500 mx-auto mb-4 transition-colors duration-300" />
              <h2 className="text-3xl font-bold text-green-500 mb-4 transition-colors duration-300">Password Reset Successful</h2>
              <p className={`${theme === 'dark' ? 'text-gray-400' : 'text-gray-600'} transition-colors duration-300`}>
                Your password has been updated. Redirecting you to sign in...
              </p>
            </div>
          </div>
        </div>
      </div>
    );
  }

  return (
    <div className={`min-h-screen ${theme === 'dark' ? 'bg-gradient-to-b from-gray-900 via-black to-gray-900' : 'bg-gradient-to-b from-gray-50 via-white to-gray-50'} flex items-center justify-center p-4 font-mono transition-colors duration-300`}>
      <div className="max-w-md w-full">
        <div className={`${theme === 'dark' ? 'bg-black border-yellow-500' : 'bg-white border-yellow-600'} border-4 p-8 shadow-2xl ${theme === 'dark' ? 'shadow-yellow-500/20' : 'shadow-yellow-600/20'} transition-colors duration-300`}>
          <div className="text-center mb-8">
            <div className="flex items-center justify-center gap-3 mb-4">
              <Zap className={`w-12 h-12 ${theme === 'dark' ? 'text-yellow-500 fill-yellow-500' : 'text-yellow-600 fill-yellow-600'} transition-colors duration-300`} />
              <h1 className={`text-3xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`}>RESET PASSWORD</h1>
            </div>
            <p className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-600'} transition-colors duration-300`}>Enter your new password below</p>
          </div>

          <form onSubmit={handleSubmit} className="space-y-4">
            <div>
              <label className={`block text-sm font-medium ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mb-2 transition-colors duration-300`}>
                New Password
              </label>
              <input
                type="password"
                value={password}
                onChange={(e) => setPassword(e.target.value)}
                className={`w-full px-4 py-2 ${theme === 'dark' ? 'bg-black border-yellow-500 text-yellow-500 focus:border-yellow-400' : 'bg-white border-yellow-600 text-yellow-600 focus:border-yellow-500'} border-2 focus:outline-none transition-colors duration-300`}
                required
                minLength={6}
              />
            </div>

            <div>
              <label className={`block text-sm font-medium ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mb-2 transition-colors duration-300`}>
                Confirm Password
              </label>
              <input
                type="password"
                value={confirmPassword}
                onChange={(e) => setConfirmPassword(e.target.value)}
                className={`w-full px-4 py-2 ${theme === 'dark' ? 'bg-black border-yellow-500 text-yellow-500 focus:border-yellow-400' : 'bg-white border-yellow-600 text-yellow-600 focus:border-yellow-500'} border-2 focus:outline-none transition-colors duration-300`}
                required
                minLength={6}
              />
            </div>

            {error && (
              <div className={`${theme === 'dark' ? 'bg-red-900/20' : 'bg-red-50'} border-2 border-red-500 text-red-500 px-4 py-2 text-sm transition-colors duration-300`}>
                {error}
              </div>
            )}

            <button
              type="submit"
              disabled={loading}
              className={`w-full ${theme === 'dark' ? 'bg-yellow-500 hover:bg-yellow-600 border-yellow-600' : 'bg-yellow-600 hover:bg-yellow-700 border-yellow-700'} text-black font-bold py-3 border-2 transition-colors duration-300 disabled:opacity-50 disabled:cursor-not-allowed`}
            >
              {loading ? 'Updating...' : 'Update Password'}
            </button>
          </form>

          <div className="mt-6 text-center">
            <button
              onClick={() => window.location.href = '/'}
              className={`${theme === 'dark' ? 'text-yellow-500 hover:text-yellow-400' : 'text-yellow-600 hover:text-yellow-700'} text-sm font-medium transition-colors duration-300`}
            >
              Back to sign in
            </button>
          </div>
        </div>
      </div>
    </div>
  );
}
