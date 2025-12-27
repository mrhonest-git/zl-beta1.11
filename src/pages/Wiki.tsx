import { useState } from 'react';
import { useTheme } from '../contexts/ThemeContext';
import { Book, Swords, Users, Castle, Scroll, Trophy, Heart, Zap, Shield, Coins } from 'lucide-react';

export default function Wiki() {
  const { theme } = useTheme();
  const [activeSection, setActiveSection] = useState('overview');

  const sections = [
    { id: 'overview', label: 'Game Overview', icon: Book },
    { id: 'getting-started', label: 'Getting Started', icon: Zap },
    { id: 'resources', label: 'Resources & Economy', icon: Coins },
    { id: 'questing', label: 'Questing', icon: Scroll },
    { id: 'pvp', label: 'PvP Combat', icon: Swords },
    { id: 'clans', label: 'Clans', icon: Users },
    { id: 'clan-wars', label: 'Clan Wars', icon: Swords },
    { id: 'sanctuary', label: 'Sanctuary', icon: Castle },
    { id: 'progression', label: 'Character Progression', icon: Trophy },
    { id: 'factions', label: 'God Factions', icon: Shield },
    { id: 'health', label: 'Health & Recovery', icon: Heart },
  ];

  const renderContent = () => {
    switch (activeSection) {
      case 'overview':
        return (
          <div className="space-y-4">
            <h2 className={`text-2xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} border-b-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} pb-2`}>
              Game Overview
            </h2>
            <p className="text-gray-300">
              Zeus' Legacy is a turn-based fantasy strategy game where players compete to become the most powerful warrior in the realm. Build your character, join a clan, quest for glory, and engage in strategic PvP combat.
            </p>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Core Gameplay Loop</h3>
            <ul className="list-disc list-inside text-gray-300 space-y-2">
              <li>Earn and spend turns to perform actions (quest, train, fight)</li>
              <li>Gather resources (gold, food, wood, stone) to upgrade your sanctuary</li>
              <li>Level up your character by earning XP through questing and PvP</li>
              <li>Join or create a clan to gain powerful bonuses</li>
              <li>Compete on leaderboards for fame and recognition</li>
            </ul>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Game Philosophy</h3>
            <p className="text-gray-300">
              The game rewards strategic thinking, patience, and smart resource management. Higher levels unlock greater opportunities but also greater risks. Success comes from balancing progression, resource gathering, and combat.
            </p>
          </div>
        );

      case 'getting-started':
        return (
          <div className="space-y-4">
            <h2 className={`text-2xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} border-b-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} pb-2`}>
              Getting Started
            </h2>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>New Player Protection</h3>
            <p className="text-gray-300">
              New players are protected from PvP attacks for 72 hours from account creation. During this time, you cannot attack others and cannot be attacked. This protection expires after 72 hours, regardless of your level.
            </p>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>First Steps</h3>
            <ol className="list-decimal list-inside text-gray-300 space-y-2">
              <li>Complete easy quests to earn gold, XP, and resources</li>
              <li>Train your attack and defense stats when you have spare turns</li>
              <li>Upgrade your sanctuary halls to increase max health</li>
              <li>Join or create a clan for strategic bonuses</li>
              <li>After 72 hours, you can engage in PvP combat</li>
            </ol>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Turn Management</h3>
            <p className="text-gray-300">
              Turns are your most valuable resource. Turns regenerate at 1 turn every 12 minutes (5 turns per hour) and you can hold up to 80 turns (90 for Hermes faction). Every action costs turns, so spend them wisely!
            </p>
          </div>
        );

      case 'resources':
        return (
          <div className="space-y-4">
            <h2 className={`text-2xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} border-b-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} pb-2`}>
              Resources & Economy
            </h2>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Resource Types</h3>
            <div className="grid grid-cols-1 md:grid-cols-2 gap-4 mt-4">
              <div className={`${theme === 'dark' ? 'bg-zinc-800/50' : 'bg-gray-100'} transition-colors duration-300 border-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} p-4`}>
                <h4 className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold mb-2`}>Gold</h4>
                <p className="text-gray-300 text-sm">
                  Primary currency. Used for training, upkeep, and upgrades. Earned through quests and PvP.
                </p>
              </div>
              <div className={`${theme === 'dark' ? 'bg-zinc-800/50' : 'bg-gray-100'} transition-colors duration-300 border-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} p-4`}>
                <h4 className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold mb-2`}>Food</h4>
                <p className="text-gray-300 text-sm">
                  Required for PvP attacks. Earned through quests and gathering.
                </p>
              </div>
              <div className={`${theme === 'dark' ? 'bg-zinc-800/50' : 'bg-gray-100'} transition-colors duration-300 border-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} p-4`}>
                <h4 className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold mb-2`}>Wood</h4>
                <p className="text-gray-300 text-sm">
                  Building material for sanctuary upgrades. Earned through quests.
                </p>
              </div>
              <div className={`${theme === 'dark' ? 'bg-zinc-800/50' : 'bg-gray-100'} transition-colors duration-300 border-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} p-4`}>
                <h4 className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold mb-2`}>Stone</h4>
                <p className="text-gray-300 text-sm">
                  Premium building material. Higher value, used for advanced upgrades.
                </p>
              </div>
            </div>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Earning Resources</h3>
            <ul className="list-disc list-inside text-gray-300 space-y-2">
              <li><strong>Work:</strong> Earn 20-35 gold for 4 turns (affected by faction bonuses)</li>
              <li><strong>Questing:</strong> Earns gold, resources, and XP</li>
              <li><strong>PvP Victory:</strong> Steal 10-30% of opponent's resources based on your level</li>
              <li><strong>Clan Donations:</strong> Contribute to clan treasury, receive shared benefits</li>
            </ul>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Gold Transfers</h3>
            <p className="text-gray-300 mb-2">
              Players can transfer gold to each other for trading or gifting:
            </p>
            <ul className="list-disc list-inside text-gray-300 space-y-2">
              <li><strong>Minimum:</strong> 100 gold</li>
              <li><strong>Fee:</strong> 3% transfer fee (deducted from amount)</li>
              <li><strong>Process:</strong> Enter target username and amount to send</li>
              <li><strong>Security:</strong> All transfers are logged and trackable</li>
            </ul>
            <div className={`${theme === 'dark' ? 'bg-zinc-800/50' : 'bg-gray-100'} transition-colors duration-300 border-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} p-4 mt-4`}>
              <p className="text-gray-300 text-sm">
                <strong>Example:</strong> Sending 1,000 gold charges a 30 gold fee, so the recipient receives 970 gold.
              </p>
            </div>
          </div>
        );

      case 'questing':
        return (
          <div className="space-y-4">
            <h2 className={`text-2xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} border-b-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} pb-2`}>
              Questing System
            </h2>
            <p className="text-gray-300">
              Quests are the primary way to earn XP, gold, and resources. Each quest costs 5 turns and offers a high success rate.
            </p>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Quest Mechanics</h3>
            <div className={`${theme === 'dark' ? 'bg-zinc-800/50' : 'bg-gray-100'} transition-colors duration-300 border-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} p-4 mt-4`}>
              <ul className="list-disc list-inside text-gray-300 space-y-2">
                <li><strong>Cost:</strong> 5 turns per quest</li>
                <li><strong>Success Rate:</strong> 75-85% base (improves with attack stat)</li>
                <li><strong>Rewards:</strong> XP, gold, and various resources</li>
                <li><strong>Failure:</strong> Minor health damage (1-2 HP)</li>
              </ul>
            </div>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Quest Difficulty</h3>
            <div className="bg-gray-800/50 border border-gray-700 p-4 mt-4">
              <ul className="list-disc list-inside text-gray-300 space-y-2 text-sm">
                <li>Quests scale with your level automatically</li>
                <li>Higher level quests offer better rewards</li>
                <li>Success rate depends on your attack stat and level</li>
                <li>Failed quests consume turns and may cause minor health damage</li>
              </ul>
            </div>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Success Factors</h3>
            <ul className="list-disc list-inside text-gray-300 space-y-2">
              <li>Your level affects quest success rates</li>
              <li>Higher attack stat improves your chances significantly</li>
              <li>God faction bonuses apply (Zeus adds variance, Athena reduces losses, Ares increases gains)</li>
              <li>Failed quests still consume turns and may cause minor health damage</li>
            </ul>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Strategy Tips</h3>
            <ul className="list-disc list-inside text-gray-300 space-y-2">
              <li>Keep your attack stat high for better success rates</li>
              <li>Quest regularly to build up resources and XP</li>
              <li>Failed quests happen - don't let them discourage you</li>
              <li>Higher level means access to more challenging and rewarding quests</li>
            </ul>
          </div>
        );

      case 'pvp':
        return (
          <div className="space-y-4">
            <h2 className={`text-2xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} border-b-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} pb-2`}>
              PvP Combat System
            </h2>
            <p className="text-gray-300">
              PvP is the ultimate test of your character's power. Attack other players to steal their resources and earn XP.
            </p>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Attack Costs</h3>
            <ul className="list-disc list-inside text-gray-300 space-y-2">
              <li>6 turns per attack</li>
              <li>4 food per attack</li>
            </ul>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Level-Based Loot Scaling</h3>
            <p className="text-gray-300 mb-2">
              The amount you can steal increases with YOUR level, not your opponent's:
            </p>
            <ul className="list-disc list-inside text-gray-300 space-y-2">
              <li><strong>Gold:</strong> 10% base + 0.5% per your level (caps at 30% at level 40)</li>
              <li><strong>Resources:</strong> 5% base + 0.25% per your level (caps at 15%)</li>
              <li>Higher level = bigger heists and greater impact on the game world</li>
            </ul>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Target Level Multipliers</h3>
            <div className={`${theme === 'dark' ? 'bg-zinc-800/50' : 'bg-gray-100'} transition-colors duration-300 border-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} p-4 mt-4`}>
              <p className="text-gray-300 mb-2">Your rewards are modified based on target's level:</p>
              <ul className="list-disc list-inside text-gray-300 space-y-1 text-sm">
                <li><strong className="text-red-500">5+ levels below:</strong> 0.2x rewards (80% reduced - not worth it)</li>
                <li><strong className="text-orange-500">3-4 levels below:</strong> 0.4x rewards (60% reduced)</li>
                <li><strong className="text-yellow-500">1-2 levels below:</strong> 0.7x rewards (30% reduced)</li>
                <li><strong className="text-green-500">Equal level:</strong> 1.0x rewards (full)</li>
                <li><strong className="text-cyan-500">1-2 levels above:</strong> 1.3x rewards (30% bonus)</li>
                <li><strong className="text-blue-500">3-4 levels above:</strong> 1.6x rewards (60% bonus + Legendary)</li>
                <li><strong className="text-purple-500">5+ levels above:</strong> 2.0x rewards (100% bonus + Legendary)</li>
              </ul>
            </div>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Combat Mechanics</h3>
            <ul className="list-disc list-inside text-gray-300 space-y-2">
              <li>Combat power = Attack/Defense + (Level × 0.5) + Random(0-20)</li>
              <li>Higher power wins, but RNG can swing battles</li>
              <li>Victory = steal resources and gain XP</li>
              <li>Defeat = lose 1-6 health depending on risk level</li>
            </ul>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Retaliation System</h3>
            <p className="text-gray-300">
              If you attack someone who attacked you within the last 2 hours, you gain +10% combat power. This is called a revenge attack and gives you an edge!
            </p>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Strategy Tips</h3>
            <ul className="list-disc list-inside text-gray-300 space-y-2">
              <li>Attack players at or above your level for better rewards</li>
              <li>Avoid attacking players 5+ levels below you (terrible returns)</li>
              <li>Keep your attack and defense stats high to win consistently</li>
              <li>Manage your food supply for sustained PvP campaigns</li>
              <li>Watch for revenge opportunities to maximize your power</li>
            </ul>
          </div>
        );

      case 'clans':
        return (
          <div className="space-y-4">
            <h2 className={`text-2xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} border-b-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} pb-2`}>
              Clan System
            </h2>
            <p className="text-gray-300">
              Clans are groups of players working together for mutual benefit. Join a clan to receive strategic bonuses based on your clan type.
            </p>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Clan Types & Bonuses</h3>
            <div className="space-y-3 mt-4">
              <div className="bg-zinc-800/50 border-2 border-red-600/30 p-4">
                <h4 className="text-red-400 font-bold mb-2">WAR Clan</h4>
                <p className="text-gray-300 text-sm">+5% PvP gains, +5% PvP losses</p>
                <p className="text-gray-500 text-xs mt-1">High-risk, high-reward playstyle for aggressive players</p>
              </div>
              <div className="bg-zinc-800/50 border-2 border-blue-600/30 p-4">
                <h4 className="text-blue-400 font-bold mb-2">DEFENSE Clan</h4>
                <p className="text-gray-300 text-sm">-8% losses taken in PvP</p>
                <p className="text-gray-500 text-xs mt-1">Protective bonus for defensive players</p>
              </div>
              <div className="bg-zinc-800/50 border-2 border-green-600/30 p-4">
                <h4 className="text-green-400 font-bold mb-2">PROSPERITY Clan</h4>
                <p className="text-gray-300 text-sm">+5% gold from Work & Quests</p>
                <p className="text-gray-500 text-xs mt-1">Economic bonus for resource-focused players</p>
              </div>
            </div>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Creating a Clan</h3>
            <ul className="list-disc list-inside text-gray-300 space-y-2">
              <li><strong>Cost:</strong> 250 gold</li>
              <li><strong>Requirements:</strong> Level 10+</li>
              <li>Choose a unique clan name and description</li>
              <li>Select a clan type (WAR, DEFENSE, or PROSPERITY) - this is permanent!</li>
              <li>Creator becomes the clan leader</li>
              <li>Maximum 20 members per clan</li>
            </ul>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Joining a Clan</h3>
            <ul className="list-disc list-inside text-gray-300 space-y-2">
              <li>You must be invited by a clan leader or officer</li>
              <li>Invitations appear on your Clan page</li>
              <li>Accept or decline invitations as you see fit</li>
              <li>You can only be in one clan at a time</li>
              <li>Leaving a clan applies a 24-hour cooldown before joining another</li>
            </ul>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Clan Features</h3>
            <ul className="list-disc list-inside text-gray-300 space-y-2">
              <li><strong>Rally:</strong> Leaders/Officers grant +6 turns to all members (24h cooldown)</li>
              <li><strong>Treasury:</strong> Members can donate gold to the clan treasury</li>
              <li><strong>Withdraw Gold:</strong> Leaders can withdraw gold from the clan treasury</li>
              <li><strong>Clan Chat:</strong> Private chat channel for clan members only</li>
              <li><strong>MOTD:</strong> Leaders can set a Message of the Day</li>
              <li><strong>Clan Log:</strong> Track all clan activities and member actions</li>
              <li><strong>Member Management:</strong> Leaders/Officers can invite and kick members</li>
            </ul>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Clan Upkeep</h3>
            <div className={`${theme === 'dark' ? 'bg-zinc-800/50' : 'bg-gray-100'} transition-colors duration-300 border-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} p-4 mt-4`}>
              <p className="text-gray-300 mb-2">Clans require maintenance to stay active:</p>
              <ul className="list-disc list-inside text-gray-300 space-y-2 text-sm">
                <li><strong>Cost:</strong> 10 gold every 24 hours</li>
                <li><strong>Payment:</strong> Any member can pay upkeep from their personal gold</li>
                <li><strong>Effect:</strong> Payment resets the 24-hour timer and adds 10 gold to clan treasury</li>
                <li><strong>Purpose:</strong> Keeps the clan treasury funded and active</li>
              </ul>
            </div>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Reputation & Prestige</h3>
            <p className="text-gray-300 mb-2">
              Clans have two separate scoring systems:
            </p>
            <div className="space-y-3 mt-4">
              <div className={`${theme === 'dark' ? 'bg-zinc-800/50' : 'bg-gray-100'} transition-colors duration-300 border-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} p-4`}>
                <h4 className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold mb-2`}>Reputation (Leaderboard)</h4>
                <p className="text-gray-300 text-sm mb-2">
                  Calculated as: <span className="text-yellow-400 font-mono">Treasury Gold + (Member Count × 500)</span>
                </p>
                <p className="text-gray-500 text-xs">
                  This measures your clan's overall wealth and size. Used for leaderboard rankings.
                </p>
              </div>
              <div className="bg-zinc-800/50 border-2 border-red-600/30 p-4">
                <h4 className="text-red-400 font-bold mb-2">PvP Prestige (Combat Glory)</h4>
                <p className="text-gray-300 text-sm mb-2">
                  Earned through PvP victories against other clans:
                </p>
                <ul className="list-disc list-inside text-gray-300 space-y-1 text-sm">
                  <li>+10 base reputation per victory</li>
                  <li>+2 per level if target is higher level</li>
                  <li>Decays by 1% daily</li>
                </ul>
                <p className="text-gray-500 text-xs mt-2">
                  This measures your clan's combat prowess and PvP dominance.
                </p>
              </div>
            </div>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Strategy Tips</h3>
            <ul className="list-disc list-inside text-gray-300 space-y-2">
              <li>Choose a clan type that matches your playstyle</li>
              <li>Active clans with regular rallies provide extra turns</li>
              <li>Contributing to the treasury strengthens your clan</li>
              <li>Leaders should recruit members with similar goals</li>
              <li>Communication is key - use the MOTD and chat features</li>
            </ul>
          </div>
        );

      case 'clan-wars':
        return (
          <div className="space-y-4">
            <h2 className={`text-2xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} border-b-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} pb-2`}>
              Clan Wars
            </h2>
            <p className="text-gray-300">
              Clan Wars allow organized large-scale PvP battles between entire clans. These epic conflicts test clan coordination, strategy, and member strength over a 7-day period.
            </p>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>War Declaration</h3>
            <ul className="list-disc list-inside text-gray-300 space-y-2">
              <li><strong>Cost:</strong> 1,000 gold from clan treasury</li>
              <li><strong>Requirements:</strong> Both clans must be level 2+ with 3+ members</li>
              <li><strong>Who Can Declare:</strong> Clan leaders only</li>
              <li><strong>Limit:</strong> Each clan can only have ONE active or pending war at a time</li>
              <li><strong>Response Time:</strong> Defender has 24 hours to accept or decline (auto-declines after)</li>
            </ul>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>War Mechanics</h3>
            <div className={`${theme === 'dark' ? 'bg-zinc-800/50' : 'bg-gray-100'} transition-colors duration-300 border-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} p-4 mt-4`}>
              <ul className="list-disc list-inside text-gray-300 space-y-2">
                <li><strong>Duration:</strong> 7 days or until surrender</li>
                <li><strong>PvP Bonuses:</strong> Attacks between warring clans grant 25% bonus rewards</li>
                <li><strong>Scoring:</strong> Kills + gold stolen + damage dealt = war score</li>
                <li><strong>Victory:</strong> Highest score at war's end wins</li>
                <li><strong>Surrender:</strong> Leaders can surrender early to minimize losses</li>
              </ul>
            </div>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>War Rewards & Penalties</h3>
            <p className="text-gray-300 mb-2">
              Victory and defeat have significant consequences:
            </p>
            <div className="space-y-3 mt-4">
              <div className="bg-green-900/20 border-2 border-green-600/30 p-4">
                <h4 className="text-green-400 font-bold mb-2">Victory Rewards</h4>
                <ul className="list-disc list-inside text-gray-300 space-y-1 text-sm">
                  <li>Massive reputation boost for the clan</li>
                  <li>Portion of losing clan's treasury gold</li>
                  <li>World event announcing the victory</li>
                  <li>Bragging rights and increased prestige</li>
                </ul>
              </div>
              <div className="bg-red-900/20 border-2 border-red-600/30 p-4">
                <h4 className="text-red-400 font-bold mb-2">Defeat Consequences</h4>
                <ul className="list-disc list-inside text-gray-300 space-y-1 text-sm">
                  <li>Loss of treasury gold to victors</li>
                  <li>Reputation damage</li>
                  <li>Morale impact on clan members</li>
                  <li>World event announcing the defeat</li>
                </ul>
              </div>
            </div>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>War Log & Tracking</h3>
            <p className="text-gray-300">
              All battles during clan wars are tracked in a dedicated war log. See who's contributing, who's fallen, and how the score stands in real-time. Leaders can use this intel to coordinate strikes and identify weak targets.
            </p>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Strategy Tips</h3>
            <ul className="list-disc list-inside text-gray-300 space-y-2">
              <li>Coordinate attacks on Discord or clan chat for maximum impact</li>
              <li>Focus fire on weaker members to rack up kills quickly</li>
              <li>Defend your low-level members from enemy attacks</li>
              <li>Treasury funding is crucial - ensure you can afford the war cost</li>
              <li>Don't declare war unless your clan is prepared and organized</li>
              <li>Consider surrendering early if the war is clearly lost to save resources</li>
            </ul>
            <div className="bg-yellow-900/20 border-2 border-yellow-600/50 p-4 mt-6">
              <p className="text-yellow-500 text-sm">
                <strong>Note:</strong> Clan wars are high-stakes events that require strong leadership and active participation. Make sure your clan is ready before declaring!
              </p>
            </div>
          </div>
        );

      case 'sanctuary':
        return (
          <div className="space-y-4">
            <h2 className={`text-2xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} border-b-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} pb-2`}>
              Sanctuary Upgrades
            </h2>
            <p className="text-gray-300">
              Your sanctuary is your home base. Upgrade your halls to increase your maximum health, making you more resilient in combat.
            </p>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Halls Upgrades (Max Health)</h3>
            <p className="text-gray-300 mb-2">
              Each halls upgrade increases your maximum health by +5:
            </p>
            <ul className="list-disc list-inside text-gray-300 space-y-2">
              <li><strong>Base:</strong> 10 max health (starting value)</li>
              <li><strong>Level 1 Halls:</strong> 15 max health (+5)</li>
              <li><strong>Level 2 Halls:</strong> 20 max health (+10 total)</li>
              <li><strong>Level 3 Halls:</strong> 25 max health (+15 total)</li>
              <li><strong>Higher Levels:</strong> +5 max health per level</li>
            </ul>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Upgrade Costs</h3>
            <p className="text-gray-300 mb-2">
              Each halls upgrade requires:
            </p>
            <div className="bg-zinc-800/50 border-2 border-yellow-600/30 p-4">
              <ul className="list-disc list-inside text-gray-300 space-y-2 text-sm">
                <li><strong>Fixed Cost:</strong> 4 turns per upgrade</li>
                <li><strong>Wood Cost:</strong> 20 × (target level) wood</li>
                <li><strong>Gold Cost:</strong> 30 × (target level) gold</li>
              </ul>
              <p className="text-gray-500 text-xs mt-3">Example: Level 1→2 costs 4 turns + 40 wood + 60 gold</p>
            </div>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Turn Regeneration</h3>
            <p className="text-gray-300">
              All players regenerate turns at a fixed rate: <strong>1 turn every 12 minutes</strong> (5 turns per hour), capped at 80 turns maximum (90 for Hermes faction). This does not increase with sanctuary upgrades.
            </p>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Why Upgrade?</h3>
            <p className="text-gray-300">
              Higher max health lets you survive more battles before needing to heal. This is essential for sustained PvP campaigns and risky quest attempts. Players with higher max health can take more risks and engage in more consecutive battles.
            </p>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Important Notes</h3>
            <ul className="list-disc list-inside text-gray-300 space-y-2">
              <li>Max health also increases by +1 for every level you gain</li>
              <li>Halls upgrades preserve your current health and level</li>
              <li>Turn storage cap is 80 turns (90 for Hermes faction)</li>
              <li>Invest in halls early for better survivability</li>
            </ul>
          </div>
        );

      case 'progression':
        return (
          <div className="space-y-4">
            <h2 className={`text-2xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} border-b-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} pb-2`}>
              Character Progression
            </h2>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Experience & Leveling</h3>
            <p className="text-gray-300">
              Gain XP through questing and PvP to level up. Each level requires more XP than the last.
            </p>
            <div className={`${theme === 'dark' ? 'bg-zinc-800/50' : 'bg-gray-100'} transition-colors duration-300 border-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} p-4 mt-4`}>
              <p className="text-gray-300 text-sm">
                <strong>XP Formula:</strong> Level × 1.5 × 100 (rounded)
              </p>
              <ul className="list-disc list-inside text-gray-300 space-y-1 text-sm mt-2">
                <li>Level 2: 200 XP</li>
                <li>Level 5: 559 XP</li>
                <li>Level 10: 1,581 XP</li>
                <li>Level 20: 4,472 XP</li>
              </ul>
            </div>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Training Stats</h3>
            <p className="text-gray-300 mb-2">
              Train your attack and defense to increase combat power:
            </p>
            <ul className="list-disc list-inside text-gray-300 space-y-2">
              <li><strong>Cost:</strong> 3 turns + 1 food + gold (scales with level AND stat value)</li>
              <li><strong>Gold Formula:</strong> 25 + (5 × level) + (2 × current stat value)</li>
              <li><strong>Gain:</strong> +1 Attack or +1 Defense (your choice)</li>
              <li>Training becomes progressively more expensive as your stats grow</li>
              <li>Higher stats improve quest success and PvP win rates</li>
              <li>Balance is key - don't neglect either stat</li>
            </ul>
            <div className={`${theme === 'dark' ? 'bg-zinc-800/50' : 'bg-gray-100'} transition-colors duration-300 border-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} p-4 mt-4`}>
              <p className="text-gray-300 text-sm mb-2"><strong>Cost Examples:</strong></p>
              <ul className="list-disc list-inside text-gray-300 space-y-1 text-sm">
                <li>Attack 10 at Level 10: 25 + 50 + 20 = 95 gold</li>
                <li>Attack 50 at Level 20: 25 + 100 + 100 = 225 gold</li>
                <li>Attack 100 at Level 30: 25 + 150 + 200 = 375 gold</li>
              </ul>
              <p className="text-gray-500 text-xs mt-3">
                Cost scales indefinitely - no hard cap, but extreme min-maxing becomes very expensive!
              </p>
            </div>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Leveling Benefits</h3>
            <ul className="list-disc list-inside text-gray-300 space-y-2">
              <li><strong>Combat Power:</strong> +0.5 per level in PvP calculations</li>
              <li><strong>Loot Scaling:</strong> Steal more resources from PvP victims</li>
              <li><strong>World Impact:</strong> High-level battles generate world events</li>
              <li><strong>Prestige:</strong> Appear higher on leaderboards</li>
            </ul>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Efficient Progression</h3>
            <ol className="list-decimal list-inside text-gray-300 space-y-2">
              <li>Focus on easy/medium quests early for consistent XP</li>
              <li>Train stats regularly to improve success rates</li>
              <li>Upgrade sanctuary halls for more max health and survivability</li>
              <li>Join a clan for strategic bonuses (PvP, defense, or economy)</li>
              <li>Engage in PvP once protection expires (72 hours) for big XP gains</li>
            </ol>
          </div>
        );

      case 'factions':
        return (
          <div className="space-y-4">
            <h2 className={`text-2xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} border-b-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} pb-2`}>
              God Factions
            </h2>
            <p className="text-gray-300">
              Choose your patron deity during character creation. Each faction grants unique bonuses and playstyles.
            </p>
            <div className="grid grid-cols-1 md:grid-cols-2 gap-4 mt-6">
              <div className="bg-gradient-to-br from-blue-900/30 to-cyan-900/30 border-2 border-cyan-600/50 p-4">
                <h3 className="text-cyan-400 font-bold text-xl mb-3">Zeus</h3>
                <p className="text-gray-300 text-sm mb-3">God of the Sky and Thunder</p>
                <h4 className="text-cyan-300 font-bold text-sm mb-2">Bonuses:</h4>
                <ul className="list-disc list-inside text-gray-300 space-y-1 text-sm">
                  <li>+10% gold from Work and Quests</li>
                  <li>Increased PvP variance (0-15 vs 0-10)</li>
                  <li>Risk/reward playstyle</li>
                </ul>
                <p className="text-gray-400 text-xs mt-3 italic">
                  "Fortune favors the bold. Zeus grants wealth but brings chaos to battle."
                </p>
              </div>
              <div className="bg-gradient-to-br from-amber-900/30 to-yellow-900/30 border-2 border-amber-600/50 p-4">
                <h3 className="text-amber-400 font-bold text-xl mb-3">Athena</h3>
                <p className="text-gray-300 text-sm mb-3">Goddess of Wisdom and Strategy</p>
                <h4 className="text-amber-300 font-bold text-sm mb-2">Bonuses:</h4>
                <ul className="list-disc list-inside text-gray-300 space-y-1 text-sm">
                  <li>+15% defense in combat</li>
                  <li>-25% resource losses when defeated</li>
                  <li>Defensive, stable playstyle</li>
                </ul>
                <p className="text-gray-400 text-xs mt-3 italic">
                  "Wisdom protects what strength cannot. Athena's followers minimize their losses."
                </p>
              </div>
              <div className="bg-gradient-to-br from-red-900/30 to-orange-900/30 border-2 border-red-600/50 p-4">
                <h3 className="text-red-400 font-bold text-xl mb-3">Ares</h3>
                <p className="text-gray-300 text-sm mb-3">God of War and Conquest</p>
                <h4 className="text-red-300 font-bold text-sm mb-2">Bonuses:</h4>
                <ul className="list-disc list-inside text-gray-300 space-y-1 text-sm">
                  <li>+20% attack power</li>
                  <li>+10% resource losses when defeated</li>
                  <li>Glass cannon playstyle</li>
                </ul>
                <p className="text-gray-400 text-xs mt-3 italic">
                  "Strike hard, fall harder. Ares' warriors dominate offense but suffer brutal defeats."
                </p>
              </div>
              <div className="bg-gradient-to-br from-purple-900/30 to-indigo-900/30 border-2 border-purple-600/50 p-4">
                <h3 className="text-purple-400 font-bold text-xl mb-3">Hermes</h3>
                <p className="text-gray-300 text-sm mb-3">God of Speed and Recovery</p>
                <h4 className="text-purple-300 font-bold text-sm mb-2">Bonuses:</h4>
                <ul className="list-disc list-inside text-gray-300 space-y-1 text-sm">
                  <li>90 turn cap (instead of 80)</li>
                  <li>+50% health regeneration (1.5 HP/hour)</li>
                  <li>Sustained action playstyle</li>
                </ul>
                <p className="text-gray-400 text-xs mt-3 italic">
                  "Speed is survival. Hermes' blessed recover faster and act more often."
                </p>
              </div>
            </div>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Choosing Your Faction</h3>
            <ul className="list-disc list-inside text-gray-300 space-y-2">
              <li><strong>Zeus:</strong> Best for economy-focused players who enjoy RNG swings</li>
              <li><strong>Athena:</strong> Best for defensive players who minimize risks</li>
              <li><strong>Ares:</strong> Best for pure combat specialists with high attack</li>
              <li><strong>Hermes:</strong> Best for active players who value consistency</li>
            </ul>
            <div className="bg-yellow-900/20 border-2 border-yellow-600/50 p-4 mt-6">
              <p className="text-yellow-500 text-sm">
                <strong>Note:</strong> Your faction choice is permanent and cannot be changed. Choose wisely!
              </p>
            </div>
          </div>
        );

      case 'health':
        return (
          <div className="space-y-4">
            <h2 className={`text-2xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} border-b-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} pb-2`}>
              Health & Recovery
            </h2>
            <p className="text-gray-300">
              Health represents your character's vitality. Lose all your health and you'll be incapacitated, unable to take actions until you recover.
            </p>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Health Loss</h3>
            <ul className="list-disc list-inside text-gray-300 space-y-2">
              <li><strong>PvP Defeat:</strong> Lose 10-20% of max health (scales with level difference)</li>
              <li><strong>Failed Quests:</strong> May lose 1-2 health on failures</li>
              <li><strong>Incapacitation:</strong> At 0 health, you cannot perform actions for 2 hours</li>
            </ul>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Incapacitation System</h3>
            <div className="bg-red-900/20 border-2 border-red-600/50 p-4 mt-4">
              <p className="text-gray-300 mb-2">When your health reaches 0:</p>
              <ul className="list-disc list-inside text-gray-300 space-y-2 text-sm">
                <li><strong>Cooldown:</strong> 2-hour incapacitation period</li>
                <li><strong>Restrictions:</strong> Cannot perform any actions (work, quest, train, PvP, heal)</li>
                <li><strong>Vulnerability:</strong> Can still be attacked while incapacitated</li>
                <li><strong>Recovery:</strong> After 2 hours, you can resume actions</li>
                <li><strong>Auto-heal:</strong> Natural health regeneration continues during incapacitation</li>
              </ul>
            </div>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Health Regeneration</h3>
            <div className="bg-zinc-800/50 border-2 border-green-600/30 p-4 mt-4">
              <p className="text-gray-300 mb-2">Health regenerates automatically over time:</p>
              <ul className="list-disc list-inside text-gray-300 space-y-2">
                <li><strong>Rate:</strong> 1 health per 60 minutes (passive)</li>
                <li><strong>Max Health:</strong> 10 base + upgrades (increases with level and halls)</li>
                <li><strong>Always Active:</strong> Regenerates even while offline</li>
              </ul>
            </div>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Healing Actions</h3>
            <p className="text-gray-300 mb-2">
              You can manually heal to recover faster:
            </p>
            <ul className="list-disc list-inside text-gray-300 space-y-2">
              <li><strong>Cost:</strong> 2 turns + 6 food per heal</li>
              <li><strong>Recovery:</strong> Restores 8-14 HP + level bonus (1 HP per level)</li>
              <li><strong>Scaling:</strong> Higher level = more HP restored per heal</li>
              <li><strong>When to Use:</strong> After heavy losses or before important battles</li>
              <li><strong>Efficiency:</strong> Much faster than waiting for passive regen</li>
            </ul>
            <div className="bg-zinc-800/50 border-2 border-green-600/30 p-4 mt-4">
              <p className="text-gray-300 text-sm mb-2"><strong>Healing Examples:</strong></p>
              <ul className="list-disc list-inside text-gray-300 space-y-1 text-sm">
                <li>Level 1: Heals 8-14 HP</li>
                <li>Level 10: Heals 18-24 HP</li>
                <li>Level 20: Heals 28-34 HP</li>
                <li>Level 50: Heals 58-64 HP</li>
              </ul>
              <p className="text-gray-500 text-xs mt-3">
                Higher level players heal much more efficiently!
              </p>
            </div>
            <h3 className={`text-xl font-bold ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} mt-6`}>Strategic Health Management</h3>
            <ul className="list-disc list-inside text-gray-300 space-y-2">
              <li>Keep health above 10-15% to survive multiple engagements</li>
              <li>Heal before attacking stronger opponents or engaging in wars</li>
              <li>Let passive regen work when you have time</li>
              <li>Save active healing for emergencies and critical moments</li>
              <li>Avoid reaching 0 health to prevent 2-hour incapacitation</li>
            </ul>
            <div className="bg-red-900/20 border-2 border-red-600/50 p-4 mt-6">
              <p className="text-red-400 text-sm">
                <strong>Warning:</strong> Being incapacitated locks you out for 2 hours and makes you vulnerable to further attacks! Manage your health carefully during PvP and wars.
              </p>
            </div>
          </div>
        );

      default:
        return null;
    }
  };

  return (
    <div className="min-h-screen py-8">
      <div className="max-w-7xl mx-auto px-4">
        <div className={`${theme === 'dark' ? 'bg-black' : 'bg-white'} transition-colors duration-300 border-4 border-yellow-500`}>
          <div className="bg-yellow-500 border-b-4 border-yellow-600 px-6 py-4">
            <div className="flex items-center gap-3">
              <Book className="text-black" size={28} />
              <h1 className="text-black font-bold text-2xl font-sans">GAME WIKI</h1>
            </div>
            <p className="text-black text-sm mt-1">Complete guide to Zeus' Legacy</p>
          </div>

          <div className="grid grid-cols-1 lg:grid-cols-4 gap-0">
            <div className={`lg:col-span-1 ${theme === 'dark' ? 'bg-zinc-900' : 'bg-gray-50'} transition-colors duration-300 border-r-0 lg:border-r-4 border-b-4 lg:border-b-0 ${theme === 'dark' ? 'border-yellow-600/50' : 'border-yellow-500/50'}`}>
              <div className="p-4 space-y-1">
                {sections.map((section) => {
                  const Icon = section.icon;
                  return (
                    <button
                      key={section.id}
                      onClick={() => setActiveSection(section.id)}
                      className={`w-full px-4 py-3 flex items-center space-x-3 transition-all border-2 text-left ${
                        activeSection === section.id
                          ? 'bg-yellow-500/90 text-black border-yellow-600 font-bold shadow-lg'
                          : `${theme === 'dark' ? 'text-yellow-500/80' : 'text-yellow-600/80'} border-transparent hover:border-yellow-500/50 hover:text-yellow-400 hover:bg-yellow-900/10`
                      }`}
                    >
                      <Icon size={18} />
                      <span className="text-sm">{section.label}</span>
                    </button>
                  );
                })}
              </div>
            </div>

            <div className={`lg:col-span-3 ${theme === 'dark' ? 'bg-zinc-900/50' : 'bg-gray-50'} transition-colors duration-300 p-6`}>
              <div className="prose prose-invert max-w-none">
                {renderContent()}
              </div>
            </div>
          </div>
        </div>

        <div className={`mt-6 text-center text-xs ${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'}`}>
          <p>This wiki is maintained by the game community. Have suggestions? Contact an admin!</p>
        </div>
      </div>
    </div>
  );
}
