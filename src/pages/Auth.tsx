import { useState } from 'react';
import { useAuth } from '../contexts/AuthContext';
import { useTheme } from '../contexts/ThemeContext';
import { Zap, Swords, Users, Trophy, Shield, Flame, X, ChevronLeft, ChevronRight } from 'lucide-react';

const FACTIONS = [
  {
    id: 'Zeus',
    name: 'Zeus - God of the Sky',
    description: 'God of the Sky and Thunder',
    benefits: ['+10% gold from work and quests', 'Higher combat variance for bigger risks and rewards']
  },
  {
    id: 'Athena',
    name: 'Athena - Goddess of Wisdom',
    description: 'Goddess of Wisdom and War',
    benefits: ['+15% defense in combat', '-25% resource losses when defeated']
  },
  {
    id: 'Ares',
    name: 'Ares - God of War',
    description: 'God of War and Conquest',
    benefits: ['+20% attack power in combat', '+10% resource losses when defeated']
  },
  {
    id: 'Hermes',
    name: 'Hermes - God of Speed',
    description: 'God of Speed and Travel',
    benefits: ['+10 turn capacity (90 vs 80)', '+50% health regeneration rate']
  },
];

const FEATURES = [
  { icon: Swords, title: 'Epic Quests', description: 'Embark on dangerous missions' },
  { icon: Users, title: 'Form Clans', description: 'Unite with fellow warriors' },
  { icon: Trophy, title: 'Compete', description: 'Rise through the leaderboards' },
  { icon: Shield, title: 'Build Your Sanctuary', description: 'Upgrade your stronghold' },
];

const SCREENSHOTS = [
  { src: '/dashboard.png', alt: 'Game Dashboard' },
  { src: '/questing.png', alt: 'Quest System' },
  { src: '/characterprofile.png', alt: 'Character Profile' },
  { src: '/characterprofile2.png', alt: 'Character Stats' },
];

export default function Auth() {
  const { theme } = useTheme();
  const [isSignUp, setIsSignUp] = useState(false);
  const [isForgotPassword, setIsForgotPassword] = useState(false);
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [username, setUsername] = useState('');
  const [faction, setFaction] = useState('Zeus');
  const [error, setError] = useState('');
  const [success, setSuccess] = useState('');
  const [loading, setLoading] = useState(false);
  const [lightboxOpen, setLightboxOpen] = useState(false);
  const [lightboxIndex, setLightboxIndex] = useState(0);
  const { signIn, signUp, resetPassword } = useAuth();

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setError('');
    setSuccess('');
    setLoading(true);

    if (isForgotPassword) {
      const { error } = await resetPassword(email);
      if (error) {
        setError(error);
      } else {
        setSuccess('Password reset email sent! Check your inbox.');
      }
    } else if (isSignUp) {
      if (!username || username.length < 3) {
        setError('Username must be at least 3 characters');
        setLoading(false);
        return;
      }
      const { error } = await signUp(email, password, username, faction);
      if (error) setError(error);
    } else {
      const { error } = await signIn(email, password);
      if (error) setError(error);
    }

    setLoading(false);
  };

  const openLightbox = (index: number) => {
    setLightboxIndex(index);
    setLightboxOpen(true);
  };

  const closeLightbox = () => {
    setLightboxOpen(false);
  };

  const nextImage = () => {
    setLightboxIndex((prev) => (prev + 1) % SCREENSHOTS.length);
  };

  const prevImage = () => {
    setLightboxIndex((prev) => (prev - 1 + SCREENSHOTS.length) % SCREENSHOTS.length);
  };

  return (
    <div className={`min-h-screen ${theme === 'dark' ? 'bg-gradient-to-b from-gray-900 via-black to-gray-900' : 'bg-gradient-to-b from-gray-50 via-white to-gray-50'} flex items-center justify-center p-4 font-mono transition-colors duration-300`}>
      <div className="max-w-6xl w-full grid lg:grid-cols-2 gap-8 items-center">
        <div className="text-center lg:text-left space-y-6 order-2 lg:order-1">
          <div className="flex items-center justify-center lg:justify-start gap-3 mb-4">
            <div className="relative">
              <Zap className={`w-16 h-16 ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} fill-${theme === 'dark' ? 'yellow-500' : 'yellow-600'} animate-pulse transition-colors duration-300`} strokeWidth={1} />
              <div className={`absolute inset-0 blur-xl ${theme === 'dark' ? 'bg-yellow-500/30' : 'bg-yellow-600/30'} animate-pulse transition-colors duration-300`}></div>
            </div>
            <h1 className={`text-5xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-cinzel tracking-wider transition-colors duration-300`}>
              ZEUS' LEGACY
            </h1>
          </div>

          <p className={`text-xl ${theme === 'dark' ? 'text-gray-300' : 'text-gray-700'} leading-relaxed transition-colors duration-300`}>
            Enter a world where ancient gods grant power to mortals. Will you rise as a legendary hero or fall into obscurity?
          </p>

          <div className={`${theme === 'dark' ? 'bg-black/40 border-yellow-500/30' : 'bg-white border-yellow-500/40'} border-2 p-4 transition-colors duration-300`}>
            <div className="flex items-center justify-center gap-2">
              <Shield className={`w-5 h-5 ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`} />
              <span className={`${theme === 'dark' ? 'text-gray-300' : 'text-gray-700'} text-sm transition-colors duration-300`}>
                100% Free to Play - Classic browser RPG with no pay-to-win
              </span>
            </div>
          </div>

          <div className="grid grid-cols-2 gap-4 pt-4">
            {FEATURES.map((feature) => (
              <div key={feature.title} className={`${theme === 'dark' ? 'bg-black/40 border-yellow-500/30 hover:border-yellow-500' : 'bg-white border-yellow-500/40 hover:border-yellow-600'} border-2 p-4 transition-all duration-300`}>
                <feature.icon className={`w-8 h-8 ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mb-2 transition-colors duration-300`} />
                <h3 className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-semibold text-sm mb-1 transition-colors duration-300`}>{feature.title}</h3>
                <p className={`${theme === 'dark' ? 'text-gray-400' : 'text-gray-600'} text-xs transition-colors duration-300`}>{feature.description}</p>
              </div>
            ))}
          </div>

          <div className="pt-6">
            <h3 className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-semibold text-lg mb-3 text-center lg:text-left transition-colors duration-300`}>Game Screenshots</h3>
            <div className="grid grid-cols-2 gap-3">
              {SCREENSHOTS.map((screenshot, index) => (
                <button
                  key={index}
                  onClick={() => openLightbox(index)}
                  className={`relative group overflow-hidden border-2 ${theme === 'dark' ? 'border-yellow-500/30 hover:border-yellow-500 bg-black' : 'border-yellow-500/40 hover:border-yellow-600 bg-gray-50'} transition-all duration-300 aspect-video`}
                >
                  <img
                    src={screenshot.src}
                    alt={screenshot.alt}
                    className="w-full h-full object-cover opacity-80 group-hover:opacity-100 group-hover:scale-105 transition-all duration-300"
                  />
                  <div className={`absolute inset-0 ${theme === 'dark' ? 'bg-gradient-to-t from-black/60 to-transparent' : 'bg-gradient-to-t from-white/60 to-transparent'} opacity-0 group-hover:opacity-100 transition-opacity duration-300 flex items-end justify-center pb-2`}>
                    <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} text-xs font-semibold transition-colors duration-300`}>{screenshot.alt}</span>
                  </div>
                </button>
              ))}
            </div>
          </div>

          <div className={`flex items-center gap-4 pt-4 text-sm ${theme === 'dark' ? 'text-gray-500' : 'text-gray-600'} transition-colors duration-300`}>
            <div className="flex items-center gap-2">
              <Flame className="w-4 h-4 text-orange-500 transition-colors duration-300" />
              <span>Turn-based gameplay</span>
            </div>
            <div className="flex items-center gap-2">
              <Zap className={`w-4 h-4 ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`} />
              <span>Real-time competition</span>
            </div>
          </div>
        </div>

        <div className="order-1 lg:order-2">
          <div className={`${theme === 'dark' ? 'bg-black border-yellow-500' : 'bg-white border-yellow-600'} border-4 p-8 shadow-2xl ${theme === 'dark' ? 'shadow-yellow-500/20' : 'shadow-yellow-600/20'} transition-colors duration-300`}>
            <div className="text-center mb-8">
              <h2 className={`text-3xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mb-2 font-cinzel tracking-wider transition-colors duration-300`}>
                {isForgotPassword ? 'RESET PASSWORD' : isSignUp ? 'BEGIN YOUR JOURNEY' : 'RETURN TO BATTLE'}
              </h2>
              <p className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-600'} transition-colors duration-300`}>
                {isForgotPassword ? 'Enter your email to receive a reset link' : isSignUp ? 'Choose your patron god and forge your destiny' : 'The gods await your return'}
              </p>
            </div>

          <form onSubmit={handleSubmit} className="space-y-4">
            {isSignUp && !isForgotPassword && (
              <>
                <div>
                  <label className={`block text-sm font-medium ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mb-2 transition-colors duration-300`}>
                    Username
                  </label>
                  <input
                    type="text"
                    value={username}
                    onChange={(e) => setUsername(e.target.value)}
                    className={`w-full px-4 py-2 ${theme === 'dark' ? 'bg-black border-yellow-500 text-yellow-500 focus:border-yellow-400' : 'bg-white border-yellow-600 text-gray-900 focus:border-yellow-500'} border-2 focus:outline-none transition-colors duration-300`}
                    required
                    minLength={3}
                  />
                </div>

                <div>
                  <label className={`block text-sm font-medium ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mb-2 transition-colors duration-300`}>
                    Choose Your Patron God
                  </label>
                  <select
                    value={faction}
                    onChange={(e) => setFaction(e.target.value)}
                    className={`w-full px-4 py-2 ${theme === 'dark' ? 'bg-black border-yellow-500 text-yellow-500 focus:border-yellow-400' : 'bg-white border-yellow-600 text-gray-900 focus:border-yellow-500'} border-2 focus:outline-none transition-colors duration-300`}
                  >
                    {FACTIONS.map((f) => (
                      <option key={f.id} value={f.id}>
                        {f.name}
                      </option>
                    ))}
                  </select>
                  <div className={`mt-2 ${theme === 'dark' ? 'bg-black/40 border-yellow-500/30' : 'bg-gray-50 border-yellow-500/40'} border p-3 transition-colors duration-300`}>
                    <p className={`text-xs ${theme === 'dark' ? 'text-gray-400' : 'text-gray-600'} mb-2 transition-colors duration-300`}>{FACTIONS.find(f => f.id === faction)?.description}</p>
                    <div className="space-y-1">
                      {FACTIONS.find(f => f.id === faction)?.benefits.map((benefit, idx) => (
                        <div key={idx} className="flex items-start gap-2 text-xs">
                          <Zap className={`w-3 h-3 ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} flex-shrink-0 mt-0.5 transition-colors duration-300`} />
                          <span className={`${theme === 'dark' ? 'text-gray-300' : 'text-gray-700'} transition-colors duration-300`}>{benefit}</span>
                        </div>
                      ))}
                    </div>
                  </div>
                </div>
              </>
            )}

            <div>
              <label className={`block text-sm font-medium ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mb-2 transition-colors duration-300`}>
                Email
              </label>
              <input
                type="email"
                value={email}
                onChange={(e) => setEmail(e.target.value)}
                className={`w-full px-4 py-2 ${theme === 'dark' ? 'bg-black border-yellow-500 text-yellow-500 focus:border-yellow-400' : 'bg-white border-yellow-600 text-gray-900 focus:border-yellow-500'} border-2 focus:outline-none transition-colors duration-300`}
                required
              />
            </div>

            {!isForgotPassword && (
              <div>
                <label className={`block text-sm font-medium ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mb-2 transition-colors duration-300`}>
                  Password
                </label>
                <input
                  type="password"
                  value={password}
                  onChange={(e) => setPassword(e.target.value)}
                  className={`w-full px-4 py-2 ${theme === 'dark' ? 'bg-black border-yellow-500 text-yellow-500 focus:border-yellow-400' : 'bg-white border-yellow-600 text-gray-900 focus:border-yellow-500'} border-2 focus:outline-none transition-colors duration-300`}
                  required
                  minLength={6}
                />
              </div>
            )}

            {error && (
              <div className={`${theme === 'dark' ? 'bg-red-900/20' : 'bg-red-50'} border-2 border-red-500 text-red-500 px-4 py-2 text-sm transition-colors duration-300`}>
                {error}
              </div>
            )}

            {success && (
              <div className={`${theme === 'dark' ? 'bg-green-900/20' : 'bg-green-50'} border-2 border-green-500 text-green-500 px-4 py-2 text-sm transition-colors duration-300`}>
                {success}
              </div>
            )}

            <button
              type="submit"
              disabled={loading}
              className={`w-full ${theme === 'dark' ? 'bg-yellow-500 hover:bg-yellow-600 border-yellow-600' : 'bg-yellow-600 hover:bg-yellow-700 border-yellow-700'} text-black font-bold py-3 border-2 transition-colors duration-300 disabled:opacity-50 disabled:cursor-not-allowed`}
            >
              {loading ? 'Processing...' : isForgotPassword ? 'Send Reset Link' : isSignUp ? 'Create Account' : 'Sign In'}
            </button>
          </form>

          <div className="mt-6 text-center space-y-2">
            {!isForgotPassword && !isSignUp && (
              <button
                onClick={() => {
                  setIsForgotPassword(true);
                  setError('');
                  setSuccess('');
                }}
                className={`${theme === 'dark' ? 'text-yellow-500 hover:text-yellow-400' : 'text-gray-900 hover:text-gray-700'} text-sm font-medium block w-full transition-colors duration-300`}
              >
                Forgot your password?
              </button>
            )}
            <button
              onClick={() => {
                if (isForgotPassword) {
                  setIsForgotPassword(false);
                  setIsSignUp(false);
                } else {
                  setIsSignUp(!isSignUp);
                }
                setError('');
                setSuccess('');
              }}
              className={`${theme === 'dark' ? 'text-yellow-500 hover:text-yellow-400' : 'text-gray-900 hover:text-gray-700'} text-sm font-medium transition-colors duration-300`}
            >
              {isForgotPassword ? 'Back to sign in' : isSignUp ? 'Already have an account? Sign in' : "Don't have an account? Sign up"}
            </button>
          </div>
          </div>
        </div>
      </div>

      {lightboxOpen && (
        <div
          className={`fixed inset-0 z-50 ${theme === 'dark' ? 'bg-black/95' : 'bg-white/95'} flex items-center justify-center p-4 transition-colors duration-300`}
          onClick={closeLightbox}
        >
          <button
            onClick={closeLightbox}
            className={`absolute top-4 right-4 ${theme === 'dark' ? 'text-yellow-500 hover:text-yellow-400' : 'text-gray-900 hover:text-gray-700'} transition-colors duration-300`}
          >
            <X className="w-8 h-8" />
          </button>

          <button
            onClick={(e) => {
              e.stopPropagation();
              prevImage();
            }}
            className={`absolute left-4 ${theme === 'dark' ? 'text-yellow-500 hover:text-yellow-400' : 'text-gray-900 hover:text-gray-700'} transition-colors duration-300`}
          >
            <ChevronLeft className="w-12 h-12" />
          </button>

          <button
            onClick={(e) => {
              e.stopPropagation();
              nextImage();
            }}
            className={`absolute right-4 ${theme === 'dark' ? 'text-yellow-500 hover:text-yellow-400' : 'text-gray-900 hover:text-gray-700'} transition-colors duration-300`}
          >
            <ChevronRight className="w-12 h-12" />
          </button>

          <div
            className="max-w-6xl w-full"
            onClick={(e) => e.stopPropagation()}
          >
            <img
              src={SCREENSHOTS[lightboxIndex].src}
              alt={SCREENSHOTS[lightboxIndex].alt}
              className={`w-full h-auto border-4 ${theme === 'dark' ? 'border-yellow-500' : 'border-yellow-600'} transition-colors duration-300`}
            />
            <div className="text-center mt-4">
              <p className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-semibold transition-colors duration-300`}>{SCREENSHOTS[lightboxIndex].alt}</p>
              <p className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-600'} text-sm mt-1 transition-colors duration-300`}>
                {lightboxIndex + 1} / {SCREENSHOTS.length}
              </p>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
