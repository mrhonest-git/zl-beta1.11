import { useState, useEffect } from 'react';
import { useAuth } from '../contexts/AuthContext';
import { useTheme } from '../contexts/ThemeContext';
import { supabase } from '../lib/supabase';
import UsernameDisplay from '../components/UsernameDisplay';

interface ClanInfo {
  id: string;
  name: string;
  description: string;
  motd: string;
  clan_type: string;
  gold: number;
  member_count: number;
  reputation: number;
  pvp_prestige: number;
  last_rally_at: string | null;
  last_upkeep_check: string;
  last_reputation_decay: string;
  bonuses_disabled_until: string | null;
  created_at: string;
}

interface ClanMember {
  id: string;
  role: string;
  joined_at: string;
  player: {
    id: string;
    username: string;
    level: number;
    donor_tier?: string;
  };
}

interface ClanInvite {
  id: string;
  clan_id: string;
  created_at: string;
  clan: {
    name: string;
    clan_type: string;
    member_count: number;
  };
  inviter: {
    username: string;
  };
}

interface ClanLog {
  id: string;
  log_type: string;
  message: string;
  created_at: string;
}

interface AllClanInfo {
  id: string;
  name: string;
  description: string;
  clan_type: string;
  member_count: number;
  gold: number;
  reputation: number;
  pvp_prestige: number;
  leader: {
    username: string;
    donor_tier: string;
  };
}

interface ClanWar {
  id: string;
  status: 'pending' | 'active' | 'ended';
  attacker_clan: {
    id: string;
    name: string;
    tag: string;
    kills: number;
    score: number;
  };
  defender_clan: {
    id: string;
    name: string;
    tag: string;
    kills: number;
    score: number;
  };
  declared_at: string;
  started_at: string | null;
  war_message: string;
}

export default function Clan() {
  const { player, refreshPlayer } = useAuth();
  const { theme } = useTheme();
  const [loading, setLoading] = useState(false);
  const [clanInfo, setClanInfo] = useState<ClanInfo | null>(null);
  const [members, setMembers] = useState<ClanMember[]>([]);
  const [logs, setLogs] = useState<ClanLog[]>([]);
  const [invites, setInvites] = useState<ClanInvite[]>([]);
  const [resultText, setResultText] = useState('');
  const [activeTab, setActiveTab] = useState<'my-clan' | 'all-clans'>('all-clans');
  const [allClans, setAllClans] = useState<AllClanInfo[]>([]);

  const [showCreateModal, setShowCreateModal] = useState(false);
  const [clanName, setClanName] = useState('');
  const [clanDescription, setClanDescription] = useState('');
  const [clanType, setClanType] = useState<'WAR' | 'DEFENSE' | 'PROSPERITY'>('WAR');

  const [showInviteModal, setShowInviteModal] = useState(false);
  const [invitePlayerName, setInvitePlayerName] = useState('');
  const [inviteUsernameSuggestions, setInviteUsernameSuggestions] = useState<string[]>([]);
  const [showInviteSuggestions, setShowInviteSuggestions] = useState(false);

  const [showDonateModal, setShowDonateModal] = useState(false);
  const [donateAmount, setDonateAmount] = useState('');

  const [showWithdrawModal, setShowWithdrawModal] = useState(false);
  const [withdrawAmount, setWithdrawAmount] = useState('');

  const [showMotdModal, setShowMotdModal] = useState(false);
  const [newMotd, setNewMotd] = useState('');

  const [activeWar, setActiveWar] = useState<ClanWar | null>(null);
  const [showDeclareWarModal, setShowDeclareWarModal] = useState(false);
  const [warTargetClanId, setWarTargetClanId] = useState('');
  const [warMessage, setWarMessage] = useState('We declare war!');

  useEffect(() => {
    if (player) {
      loadClanData();
      loadInvites();
      loadAllClans();
    }
  }, [player?.id]);

  useEffect(() => {
    if (clanInfo) {
      setActiveTab('my-clan');
    }
  }, [clanInfo]);

  const loadClanData = async () => {
    if (!player) return;

    const { data: memberData } = await supabase
      .from('clan_members')
      .select('clan_id, role')
      .eq('player_id', player.id)
      .maybeSingle();

    if (memberData?.clan_id) {
      const { data: clan } = await supabase
        .from('clans')
        .select('*')
        .eq('id', memberData.clan_id)
        .single();

      if (clan) {
        setClanInfo(clan);
        await loadMembers(clan.id);
        await loadLogs(clan.id);
        await loadActiveWar(clan.id);
      }
    } else {
      setClanInfo(null);
      setMembers([]);
      setLogs([]);
      setActiveWar(null);
    }
  };

  const loadActiveWar = async (clanId: string) => {
    try {
      const { data, error } = await supabase.rpc('get_clan_active_war', {
        p_clan_id: clanId
      });

      if (error) throw error;
      setActiveWar(data);
    } catch (error) {
      console.error('Failed to load active war:', error);
      setActiveWar(null);
    }
  };

  const loadMembers = async (clanId: string) => {
    const { data } = await supabase
      .from('clan_members')
      .select(`
        id,
        role,
        joined_at,
        player:players(id, username, level, donor_tier)
      `)
      .eq('clan_id', clanId)
      .order('role', { ascending: true })
      .order('joined_at', { ascending: true });

    if (data) {
      setMembers(data as any);
    }
  };

  const loadLogs = async (clanId: string) => {
    const { data } = await supabase
      .from('clan_logs')
      .select('*')
      .eq('clan_id', clanId)
      .order('created_at', { ascending: false })
      .limit(20);

    if (data) {
      setLogs(data);
    }
  };

  const loadInvites = async () => {
    if (!player) return;

    const { data } = await supabase
      .from('clan_invites')
      .select(`
        id,
        clan_id,
        created_at,
        clan:clans(name, clan_type, member_count),
        inviter:players!clan_invites_invited_by_fkey(username)
      `)
      .eq('player_id', player.id);

    if (data) {
      setInvites(data as any);
    }
  };

  const loadAllClans = async () => {
    const { data } = await supabase
      .from('clans')
      .select(`
        id,
        name,
        description,
        clan_type,
        member_count,
        gold,
        reputation,
        pvp_prestige,
        leader:players!clans_leader_id_fkey(username, donor_tier)
      `)
      .order('member_count', { ascending: false });

    if (data) {
      setAllClans(data as any);
    }
  };

  const callClanRPC = async (rpcFunction: string, params: Record<string, any> = {}) => {
    if (!player) return;

    setLoading(true);
    setResultText('');

    try {
      const { data, error } = await supabase.rpc(rpcFunction, {
        p_player_id: player.id,
        ...params,
      });

      if (error) throw error;

      if (data && typeof data === 'object') {
        if (data.success) {
          setResultText(`> ${data.message}`);
          await refreshPlayer();
          await loadClanData();
          await loadInvites();
          await loadAllClans();
        } else {
          setResultText(`> ERROR: ${data.message}`);
        }
      }
    } catch (error: any) {
      setResultText(`> ERROR: ${error.message}`);
    } finally {
      setLoading(false);
    }
  };

  const handleCreateClan = async () => {
    if (!clanName.trim()) {
      setResultText('> ERROR: Clan name is required');
      return;
    }

    await callClanRPC('clan_create', {
      p_name: clanName,
      p_description: clanDescription,
      p_clan_type: clanType,
    });

    setShowCreateModal(false);
    setClanName('');
    setClanDescription('');
  };

  const handleAcceptInvite = async (clanId: string) => {
    await callClanRPC('clan_accept_invite', { p_clan_id: clanId });
  };

  const handleDeclineInvite = async (clanId: string) => {
    await callClanRPC('clan_decline_invite', { p_clan_id: clanId });
  };

  const searchInviteUsernames = async (query: string) => {
    if (query.trim().length < 2) {
      setInviteUsernameSuggestions([]);
      setShowInviteSuggestions(false);
      return;
    }

    try {
      const { data, error } = await supabase.rpc('search_usernames', {
        search_query: query.trim()
      });

      if (error) throw error;
      const usernames = data ? data.map((row: any) => row.username) : [];
      setInviteUsernameSuggestions(usernames);
      setShowInviteSuggestions(usernames.length > 0);
    } catch (error) {
      console.error('Failed to search usernames:', error);
      setInviteUsernameSuggestions([]);
      setShowInviteSuggestions(false);
    }
  };

  const handleInviteUsernameChange = (value: string) => {
    setInvitePlayerName(value);
    searchInviteUsernames(value);
  };

  const selectInviteUsername = (username: string) => {
    setInvitePlayerName(username);
    setShowInviteSuggestions(false);
    setInviteUsernameSuggestions([]);
  };

  const handleInvitePlayer = async () => {
    if (!invitePlayerName.trim()) return;

    await callClanRPC('clan_invite_player', {
      p_target_player_name: invitePlayerName,
    });

    setShowInviteModal(false);
    setInvitePlayerName('');
    setShowInviteSuggestions(false);
    setInviteUsernameSuggestions([]);
  };

  const handleRally = async () => {
    await callClanRPC('clan_rally');
  };

  const handlePayUpkeep = async () => {
    await callClanRPC('clan_pay_upkeep_advance');
  };

  const handleDonate = async () => {
    const amount = parseInt(donateAmount);
    if (isNaN(amount) || amount <= 0) {
      setResultText('> ERROR: Invalid amount');
      return;
    }

    await callClanRPC('clan_donate_gold', { p_amount: amount });
    setShowDonateModal(false);
    setDonateAmount('');
  };

  const handleWithdraw = async () => {
    const amount = parseInt(withdrawAmount);
    if (isNaN(amount) || amount <= 0) {
      setResultText('> ERROR: Invalid amount');
      return;
    }

    await callClanRPC('clan_withdraw_gold', { p_amount: amount });
    setShowWithdrawModal(false);
    setWithdrawAmount('');
  };

  const handleLeaveClan = async () => {
    if (!confirm('Are you sure you want to leave your clan? You cannot join another clan for 24 hours.')) {
      return;
    }
    await callClanRPC('clan_leave');
  };

  const handleKickMember = async (memberName: string) => {
    if (!confirm(`Are you sure you want to kick ${memberName}?`)) {
      return;
    }
    await callClanRPC('clan_kick_member', {
      p_target_player_name: memberName,
    });
  };

  const handlePromoteMember = async (memberName: string) => {
    if (!confirm(`Promote ${memberName} to Officer? Officers can invite members, kick members, rally the clan, and withdraw gold from the treasury.`)) {
      return;
    }
    await callClanRPC('clan_promote_member', {
      p_target_player_name: memberName,
    });
  };

  const handleDemoteMember = async (memberName: string) => {
    if (!confirm(`Demote ${memberName} to Member?`)) {
      return;
    }
    await callClanRPC('clan_demote_member', {
      p_target_player_name: memberName,
    });
  };

  const handleUpdateMotd = async () => {
    await callClanRPC('clan_update_motd', { p_motd: newMotd });
    setShowMotdModal(false);
    setNewMotd('');
  };

  const handleDeclareWar = async () => {
    if (!warTargetClanId) {
      setResultText('> ERROR: Please select a clan to declare war on');
      return;
    }

    await callClanRPC('clan_declare_war', {
      p_target_clan_id: warTargetClanId,
      p_message: warMessage,
    });

    setShowDeclareWarModal(false);
    setWarTargetClanId('');
    setWarMessage('We declare war!');
  };

  const handleRespondToWar = async (accept: boolean) => {
    if (!activeWar) return;

    await callClanRPC('clan_respond_to_war', {
      p_war_id: activeWar.id,
      p_accept: accept,
    });
  };

  const handleSurrenderWar = async () => {
    if (!confirm('Are you sure you want to surrender? Your clan will lose gold and reputation!')) {
      return;
    }

    await callClanRPC('clan_surrender_war');
  };

  const formatTime = (timestamp: string) => {
    const date = new Date(timestamp);
    return date.toLocaleString();
  };

  const myMember = members.find(m => m.player.id === player?.id);
  const canManage = myMember?.role === 'Leader' || myMember?.role === 'Officer';
  const isLeader = myMember?.role === 'Leader';

  const getBonusesText = (type: string) => {
    switch (type) {
      case 'WAR':
        return '+5% PvP gains, +5% PvP losses';
      case 'DEFENSE':
        return '-8% losses taken in PvP';
      case 'PROSPERITY':
        return '+5% gold from Work & Quests';
      default:
        return '';
    }
  };

  const calculateUpkeep = () => {
    return 10;
  };

  const getNextUpkeepTime = (lastCheck: string) => {
    const lastCheckDate = new Date(lastCheck);
    const nextCheck = new Date(lastCheckDate.getTime() + 24 * 60 * 60 * 1000);
    return nextCheck;
  };

  const formatTimeRemaining = (nextCheck: Date) => {
    const now = new Date();
    const diff = nextCheck.getTime() - now.getTime();

    if (diff < 0) return 'Due now';

    const hours = Math.floor(diff / (1000 * 60 * 60));
    const minutes = Math.floor((diff % (1000 * 60 * 60)) / (1000 * 60));

    return `${hours}h ${minutes}m`;
  };

  const canRally = clanInfo && clanInfo.last_rally_at
    ? new Date(clanInfo.last_rally_at).getTime() + 24 * 60 * 60 * 1000 < Date.now()
    : true;

  if (!player) return null;

  return (
    <div className="min-h-screen transition-colors duration-300">
      <div className="max-w-7xl mx-auto px-4 py-4">
        {/* Tab Navigation */}
        <div className={`${theme === 'dark' ? 'bg-zinc-950' : 'bg-white'} border-2 ${theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40'} mb-4 transition-colors duration-300`}>
          <div className="flex">
            <button
              onClick={() => setActiveTab('my-clan')}
              className={`flex-1 px-6 py-3 text-sm font-bold transition-all transition-colors duration-300 ${
                activeTab === 'my-clan'
                  ? 'bg-yellow-500 text-black'
                  : `${theme === 'dark' ? 'bg-zinc-900 text-gray-500 hover:bg-zinc-800' : 'bg-gray-50 text-gray-700 hover:bg-gray-100'}`
              }`}
            >
              {clanInfo ? 'MY CLAN' : 'CREATE/JOIN CLAN'}
            </button>
            <button
              onClick={() => setActiveTab('all-clans')}
              className={`flex-1 px-6 py-3 text-sm font-bold transition-all transition-colors duration-300 ${
                activeTab === 'all-clans'
                  ? 'bg-yellow-500 text-black'
                  : `${theme === 'dark' ? 'bg-zinc-900 text-gray-500 hover:bg-zinc-800' : 'bg-gray-50 text-gray-700 hover:bg-gray-100'}`
              }`}
            >
              ALL CLANS ({allClans.length})
            </button>
          </div>
        </div>

        {activeTab === 'all-clans' ? (
          <div className="space-y-4">
            {allClans.length === 0 ? (
              <div className={`${theme === 'dark' ? 'bg-zinc-950 border-yellow-600/30' : 'bg-white border-yellow-500/40'} border-2 p-8 text-center transition-colors duration-300`}>
                <div className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>No clans exist yet. Be the first to create one!</div>
              </div>
            ) : (
              <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
                {allClans.map((clan) => {
                  const isPlayerClan = clanInfo?.id === clan.id;
                  const reputation = clan.gold + (clan.member_count * 500);
                  return (
                    <div
                      key={clan.id}
                      className={`${theme === 'dark' ? 'bg-zinc-950' : 'bg-white'} border-2 ${
                        isPlayerClan ? 'border-yellow-500 shadow-lg shadow-yellow-500/20' : (theme === 'dark' ? 'border-yellow-600/30' : 'border-yellow-500/40')
                      } transition-colors duration-300`}
                    >
                      <div
                        className={`px-4 py-3 border-b-2 transition-colors duration-300 ${
                          isPlayerClan
                            ? 'bg-gradient-to-r from-yellow-600 to-yellow-500 border-yellow-600'
                            : `${theme === 'dark' ? 'bg-zinc-900 border-yellow-900/30' : 'bg-gray-50 border-yellow-500/30'}`
                        }`}
                      >
                        <div className="flex items-center justify-between">
                          <h3 className={`font-bold text-lg ${isPlayerClan ? 'text-black' : (theme === 'dark' ? 'text-yellow-500' : 'text-yellow-600')} transition-colors duration-300`}>
                            {clan.name}
                            {isPlayerClan && <span className="ml-2 text-xs">[YOUR CLAN]</span>}
                          </h3>
                          <span className={`text-xs px-2 py-1 rounded ${isPlayerClan ? 'bg-black text-yellow-500' : 'bg-yellow-900/30 text-yellow-600'} transition-colors duration-300`}>
                            {clan.clan_type}
                          </span>
                        </div>
                      </div>
                      <div className="p-4 space-y-3">
                        {clan.description && (
                          <p className={`${theme === 'dark' ? 'text-gray-400' : 'text-gray-600'} text-sm italic transition-colors duration-300`}>{clan.description}</p>
                        )}
                        <div className="grid grid-cols-2 gap-3 text-sm">
                          <div className="flex justify-between">
                            <span className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>Leader:</span>
                            <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`}>{clan.leader.username}</span>
                          </div>
                          <div className="flex justify-between">
                            <span className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>Members:</span>
                            <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold transition-colors duration-300`}>{clan.member_count}/20</span>
                          </div>
                          <div className="flex justify-between">
                            <span className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>Treasury:</span>
                            <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`}>{clan.gold}</span>
                          </div>
                          <div className="flex justify-between">
                            <span className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>Reputation:</span>
                            <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold transition-colors duration-300`}>{reputation}</span>
                          </div>
                          <div className="col-span-2 flex justify-between">
                            <span className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>PvP Prestige:</span>
                            <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold transition-colors duration-300`}>{clan.pvp_prestige}</span>
                          </div>
                        </div>
                        <div className={`text-xs ${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} pt-2 border-t border-yellow-900/30 transition-colors duration-300`}>
                          {getBonusesText(clan.clan_type)}
                        </div>
                      </div>
                    </div>
                  );
                })}
              </div>
            )}
          </div>
        ) : (
          <div className="grid grid-cols-1 lg:grid-cols-3 gap-4">
            {!clanInfo ? (
            <div className="lg:col-span-3 space-y-4">
              {invites.length > 0 && (
                <div className={`${theme === 'dark' ? 'bg-zinc-950 border-yellow-600/30' : 'bg-white border-yellow-500/40'} border-2 transition-colors duration-300`}>
                  <div className="bg-gradient-to-r from-yellow-600 to-yellow-500 border-b-2 border-yellow-600 px-3 py-2 transition-colors duration-300">
                    <h3 className="text-black font-bold text-sm">CLAN INVITATIONS</h3>
                  </div>
                  <div className="p-4 space-y-2">
                    {invites.map((invite) => (
                      <div key={invite.id} className={`${theme === 'dark' ? 'bg-zinc-900/50 border-yellow-600/30' : 'bg-gray-50 border-yellow-500/40'} border-2 p-3 transition-colors duration-300`}>
                        <div className="flex justify-between items-start mb-2">
                          <div>
                            <div className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold transition-colors duration-300`}>{invite.clan.name}</div>
                            <div className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} text-xs transition-colors duration-300`}>
                              Type: {invite.clan.clan_type} | Members: {invite.clan.member_count}/20
                            </div>
                            <div className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} text-xs transition-colors duration-300`}>Invited by {invite.inviter.username}</div>
                          </div>
                        </div>
                        <div className="flex gap-2">
                          <button
                            onClick={() => handleAcceptInvite(invite.clan_id)}
                            disabled={loading}
                            className={`px-3 py-1 bg-green-900 hover:bg-green-800 ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} border border-green-700 text-xs disabled:opacity-50 transition-colors duration-300`}
                          >
                            Accept
                          </button>
                          <button
                            onClick={() => handleDeclineInvite(invite.clan_id)}
                            disabled={loading}
                            className={`px-3 py-1 bg-red-900 hover:bg-red-800 ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} border border-red-700 text-xs disabled:opacity-50 transition-colors duration-300`}
                          >
                            Decline
                          </button>
                        </div>
                      </div>
                    ))}
                  </div>
                </div>
              )}

              <div className={`${theme === 'dark' ? 'bg-zinc-950 border-yellow-600/30' : 'bg-white border-yellow-500/40'} border-2 transition-colors duration-300`}>
                <div className="bg-gradient-to-r from-yellow-600 to-yellow-500 border-b-2 border-yellow-600 px-3 py-2 transition-colors duration-300">
                  <h3 className="text-black font-bold text-sm">CREATE A CLAN</h3>
                </div>
                <div className="p-4">
                  <p className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} text-sm mb-3 transition-colors duration-300`}>
                    You are not in a clan. Create your own or wait for an invitation.
                  </p>
                  <p className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} text-xs mb-4 transition-colors duration-300`}>
                    Requirements: Level 10+, 250 gold
                  </p>
                  <button
                    onClick={() => setShowCreateModal(true)}
                    disabled={loading || (player.level < 10) || (player.gold < 250)}
                    className={`w-full px-4 py-2 bg-yellow-900 hover:bg-yellow-800 ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} border-2 border-yellow-700 font-bold disabled:opacity-50 transition-colors duration-300`}
                  >
                    Create Clan
                  </button>
                </div>
              </div>

              {resultText && (
                <div className={`${theme === 'dark' ? 'bg-zinc-950 border-yellow-600/30' : 'bg-white border-yellow-500/40'} border-2 transition-colors duration-300`}>
                  <div className="p-4">
                    <pre className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} text-sm whitespace-pre-wrap transition-colors duration-300`}>{resultText.replace(/\\n/g, '\n')}</pre>
                  </div>
                </div>
              )}
            </div>
          ) : (
            <>
              <div className="space-y-4">
                {invites.length > 0 && (
                  <div className={`${theme === 'dark' ? 'bg-zinc-950 border-yellow-600/30' : 'bg-white border-yellow-500/40'} border-2 transition-colors duration-300`}>
                    <div className="bg-gradient-to-r from-yellow-600 to-yellow-500 border-b-2 border-yellow-600 px-3 py-2 transition-colors duration-300">
                      <h3 className="text-black font-bold text-sm">CLAN INVITATIONS ({invites.length})</h3>
                    </div>
                    <div className="p-4 space-y-2">
                      {invites.map((invite) => (
                        <div key={invite.id} className={`${theme === 'dark' ? 'bg-zinc-900/50 border-yellow-600/30' : 'bg-gray-50 border-yellow-500/40'} border-2 p-3 transition-colors duration-300`}>
                          <div className="flex justify-between items-start mb-2">
                            <div>
                              <div className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold transition-colors duration-300`}>{invite.clan.name}</div>
                              <div className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} text-xs transition-colors duration-300`}>
                                Type: {invite.clan.clan_type} | Members: {invite.clan.member_count}/20
                              </div>
                              <div className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} text-xs transition-colors duration-300`}>Invited by {invite.inviter.username}</div>
                            </div>
                          </div>
                          <div className="flex gap-2">
                            <button
                              onClick={() => handleAcceptInvite(invite.clan_id)}
                              disabled={loading}
                              className={`px-3 py-1 bg-green-900 hover:bg-green-800 ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} border border-green-700 text-xs disabled:opacity-50 transition-colors duration-300`}
                            >
                              Accept
                            </button>
                            <button
                              onClick={() => handleDeclineInvite(invite.clan_id)}
                              disabled={loading}
                              className={`px-3 py-1 bg-red-900 hover:bg-red-800 ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} border border-red-700 text-xs disabled:opacity-50 transition-colors duration-300`}
                            >
                              Decline
                            </button>
                          </div>
                        </div>
                      ))}
                    </div>
                  </div>
                )}

                {activeWar && (
                  <div className={`${theme === 'dark' ? 'bg-zinc-950' : 'bg-white'} border-2 ${activeWar.status === 'active' ? 'border-red-500' : 'border-yellow-600/30'} transition-colors duration-300`}>
                    <div className={`${activeWar.status === 'active' ? 'bg-gradient-to-r from-red-600 to-red-500' : 'bg-gradient-to-r from-yellow-600 to-yellow-500'} border-b-2 ${activeWar.status === 'active' ? 'border-red-600' : 'border-yellow-600'} px-3 py-2 transition-colors duration-300`}>
                      <h3 className="text-black font-bold text-sm">
                        {activeWar.status === 'pending' ? '⚠️ PENDING WAR DECLARATION' : '⚔️ ACTIVE CLAN WAR'}
                      </h3>
                    </div>
                    <div className="p-4 space-y-3">
                      {activeWar.status === 'pending' && clanInfo && activeWar.defender_clan.id === clanInfo.id ? (
                        <>
                          <div className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold transition-colors duration-300`}>
                            {activeWar.attacker_clan.name} has declared war on your clan!
                          </div>
                          <div className={`${theme === 'dark' ? 'text-gray-400' : 'text-gray-600'} text-sm italic transition-colors duration-300`}>
                            "{activeWar.war_message}"
                          </div>
                          <div className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} text-xs transition-colors duration-300`}>
                            Declared: {formatTime(activeWar.declared_at)}
                          </div>
                          {isLeader && (
                            <div className="flex gap-2 pt-2">
                              <button
                                onClick={() => handleRespondToWar(true)}
                                disabled={loading}
                                className="flex-1 px-3 py-2 bg-green-900 hover:bg-green-800 text-yellow-500 border border-green-700 text-sm font-bold disabled:opacity-50 transition-colors duration-300"
                              >
                                Accept War
                              </button>
                              <button
                                onClick={() => handleRespondToWar(false)}
                                disabled={loading}
                                className="flex-1 px-3 py-2 bg-red-900 hover:bg-red-800 text-yellow-500 border border-red-700 text-sm font-bold disabled:opacity-50 transition-colors duration-300"
                              >
                                Decline
                              </button>
                            </div>
                          )}
                        </>
                      ) : activeWar.status === 'pending' ? (
                        <>
                          <div className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold transition-colors duration-300`}>
                            Waiting for {activeWar.defender_clan.name} to respond...
                          </div>
                          <div className={`${theme === 'dark' ? 'text-gray-400' : 'text-gray-600'} text-sm italic transition-colors duration-300`}>
                            "{activeWar.war_message}"
                          </div>
                          <div className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} text-xs transition-colors duration-300`}>
                            Declared: {formatTime(activeWar.declared_at)}
                          </div>
                          <div className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} text-xs transition-colors duration-300`}>
                            They have 24 hours to respond.
                          </div>
                        </>
                      ) : (
                        <>
                          <div className="grid grid-cols-2 gap-4">
                            <div className={`${theme === 'dark' ? 'bg-zinc-900/50 border-yellow-600/30' : 'bg-gray-50 border-yellow-500/40'} border-2 p-3 transition-colors duration-300`}>
                              <div className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold text-sm mb-2 transition-colors duration-300`}>
                                {activeWar.attacker_clan.name}
                              </div>
                              <div className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} text-xs space-y-1 transition-colors duration-300`}>
                                <div>Kills: {activeWar.attacker_clan.kills}</div>
                                <div>Score: {activeWar.attacker_clan.score}</div>
                              </div>
                            </div>
                            <div className={`${theme === 'dark' ? 'bg-zinc-900/50 border-yellow-600/30' : 'bg-gray-50 border-yellow-500/40'} border-2 p-3 transition-colors duration-300`}>
                              <div className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold text-sm mb-2 transition-colors duration-300`}>
                                {activeWar.defender_clan.name}
                              </div>
                              <div className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} text-xs space-y-1 transition-colors duration-300`}>
                                <div>Kills: {activeWar.defender_clan.kills}</div>
                                <div>Score: {activeWar.defender_clan.score}</div>
                              </div>
                            </div>
                          </div>
                          <div className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} text-xs transition-colors duration-300`}>
                            Started: {activeWar.started_at ? formatTime(activeWar.started_at) : 'N/A'}
                          </div>
                          <div className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} text-xs transition-colors duration-300`}>
                            Wars last 7 days. Attack enemy clan members in PvP to gain score!
                          </div>
                          {isLeader && (
                            <button
                              onClick={handleSurrenderWar}
                              disabled={loading}
                              className="w-full px-3 py-2 bg-red-900 hover:bg-red-800 text-yellow-500 border border-red-700 text-sm font-bold disabled:opacity-50 transition-colors duration-300"
                            >
                              Surrender War
                            </button>
                          )}
                        </>
                      )}
                    </div>
                  </div>
                )}

                <div className={`${theme === 'dark' ? 'bg-zinc-950 border-yellow-600/30' : 'bg-white border-yellow-500/40'} border-2 transition-colors duration-300`}>
                  <div className="bg-gradient-to-r from-yellow-600 to-yellow-500 border-b-2 border-yellow-600 px-3 py-2 transition-colors duration-300">
                    <h3 className="text-black font-bold text-sm">CLAN INFO</h3>
                  </div>
                  <div className="p-4 space-y-2 text-sm">
                    <div>
                      <div className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold text-lg transition-colors duration-300`}>{clanInfo.name}</div>
                      <div className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} text-xs transition-colors duration-300`}>[{clanInfo.clan_type}]</div>
                    </div>
                    {clanInfo.description && (
                      <div className={`${theme === 'dark' ? 'text-gray-400' : 'text-gray-600'} text-xs transition-colors duration-300`}>{clanInfo.description}</div>
                    )}
                    <hr className="border-yellow-900/30" />
                    <div className="flex justify-between">
                      <span className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>Type:</span>
                      <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`}>{clanInfo.clan_type}</span>
                    </div>
                    <div className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} text-xs transition-colors duration-300`}>{getBonusesText(clanInfo.clan_type)}</div>
                    <div className="flex justify-between">
                      <span className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>Members:</span>
                      <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`}>{clanInfo.member_count}/20</span>
                    </div>
                    <div className="flex justify-between">
                      <span className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>Treasury:</span>
                      <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`}>{clanInfo.gold} gold</span>
                    </div>
                    <div className="flex justify-between group relative">
                      <span className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>Reputation:</span>
                      <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold transition-colors duration-300`}>{clanInfo.gold + (clanInfo.member_count * 500)}</span>
                      <div className={`absolute left-0 bottom-full mb-1 hidden group-hover:block ${theme === 'dark' ? 'bg-black' : 'bg-white'} border border-yellow-600 px-2 py-1 text-xs ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} whitespace-nowrap z-10 transition-colors duration-300`}>
                        Treasury + (Members × 500)
                      </div>
                    </div>
                    <div className="flex justify-between group relative">
                      <span className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>PvP Prestige:</span>
                      <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold transition-colors duration-300`}>{clanInfo.pvp_prestige}</span>
                      <div className={`absolute left-0 bottom-full mb-1 hidden group-hover:block ${theme === 'dark' ? 'bg-black' : 'bg-white'} border border-yellow-600 px-2 py-1 text-xs ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} whitespace-nowrap z-10 transition-colors duration-300`}>
                        Earned from PvP victories
                      </div>
                    </div>
                    <div className={`${theme === 'dark' ? 'bg-zinc-900/50' : 'bg-gray-50'} border border-yellow-900/30 p-2 mt-2 transition-colors duration-300`}>
                      <div className={`${theme === 'dark' ? 'text-gray-400' : 'text-gray-600'} text-xs font-bold mb-1 transition-colors duration-300`}>How to Gain PvP Prestige:</div>
                      <div className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} text-xs space-y-1 transition-colors duration-300`}>
                        <div>• Defeat enemy clan members in PvP (+5 base)</div>
                        <div>• +1 per level advantage over target</div>
                        <div>• +3 bonus for beating higher level players</div>
                        <div>• Prestige never decays!</div>
                      </div>
                    </div>
                    <hr className="border-yellow-900/30" />
                    <div className={`${theme === 'dark' ? 'text-gray-400' : 'text-gray-600'} text-xs font-bold mb-1 transition-colors duration-300`}>Daily Upkeep</div>
                    <div className="flex justify-between">
                      <span className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>Cost:</span>
                      <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`}>{calculateUpkeep()} gold/day</span>
                    </div>
                    <div className="flex justify-between mb-2">
                      <span className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} transition-colors duration-300`}>Next payment:</span>
                      <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} text-xs transition-colors duration-300`}>{formatTimeRemaining(getNextUpkeepTime(clanInfo.last_upkeep_check))}</span>
                    </div>
                    <button
                      onClick={handlePayUpkeep}
                      disabled={loading || !player || player.gold < 10}
                      className="w-full px-2 py-1 bg-yellow-600 hover:bg-yellow-500 text-black border-2 border-yellow-600 text-xs font-bold transition-colors disabled:opacity-50 disabled:cursor-not-allowed duration-300"
                      title={player && player.gold < 10 ? 'You need 10 gold to pay upkeep' : 'Pay 10 gold to extend upkeep timer by 24 hours'}
                    >
                      {loading ? 'Processing...' : 'Pay Upkeep (10 gold)'}
                    </button>
                    {clanInfo.gold < calculateUpkeep() && (
                      <div className="bg-red-900/30 border border-red-700 p-2 mt-2 transition-colors duration-300">
                        <div className="text-red-500 text-xs font-bold mb-2">
                          ⚠️ Clan treasury low! Need {calculateUpkeep() - clanInfo.gold} more gold to cover upkeep.
                        </div>
                        <button
                          onClick={() => setShowDonateModal(true)}
                          className={`w-full px-2 py-1 bg-yellow-900 hover:bg-yellow-800 ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} border border-yellow-700 text-xs font-bold transition-colors duration-300`}
                        >
                          Donate Gold Now
                        </button>
                      </div>
                    )}
                    {clanInfo.bonuses_disabled_until && new Date(clanInfo.bonuses_disabled_until) > new Date() && (
                      <div className="text-red-500 text-xs font-bold mt-1">
                        Bonuses disabled until {formatTime(clanInfo.bonuses_disabled_until)}
                      </div>
                    )}
                  </div>
                </div>

                {clanInfo.motd && (
                  <div className={`${theme === 'dark' ? 'bg-zinc-950 border-yellow-600/30' : 'bg-white border-yellow-500/40'} border-2 transition-colors duration-300`}>
                    <div className="bg-gradient-to-r from-yellow-600 to-yellow-500 border-b-2 border-yellow-600 px-3 py-2 transition-colors duration-300">
                      <h3 className="text-black font-bold text-sm">MESSAGE OF THE DAY</h3>
                    </div>
                    <div className={`p-4 ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} text-sm transition-colors duration-300`}>{clanInfo.motd}</div>
                  </div>
                )}

                <div className={`${theme === 'dark' ? 'bg-zinc-950 border-yellow-600/30' : 'bg-white border-yellow-500/40'} border-2 transition-colors duration-300`}>
                  <div className="bg-gradient-to-r from-yellow-600 to-yellow-500 border-b-2 border-yellow-600 px-3 py-2 transition-colors duration-300">
                    <h3 className="text-black font-bold text-sm">ACTIONS</h3>
                  </div>
                  <div className="p-3 space-y-2">
                    {canManage && (
                      <>
                        <button
                          onClick={handleRally}
                          disabled={loading || !canRally}
                          className={`w-full px-3 py-2 ${theme === 'dark' ? 'bg-zinc-900 hover:bg-yellow-600/10 border-yellow-600/50 hover:border-yellow-500 text-yellow-500' : 'bg-white hover:bg-yellow-50 border-yellow-500/40 hover:border-yellow-500 text-yellow-600'} text-left border-2 text-sm disabled:opacity-50 transition-colors duration-300`}
                        >
                          [Rally] Grant +6 turns to all members (24h cooldown)
                        </button>
                        <button
                          onClick={() => setShowInviteModal(true)}
                          disabled={loading || clanInfo.member_count >= 20}
                          className={`w-full px-3 py-2 ${theme === 'dark' ? 'bg-zinc-900 hover:bg-yellow-600/10 border-yellow-600/50 hover:border-yellow-500 text-yellow-500' : 'bg-white hover:bg-yellow-50 border-yellow-500/40 hover:border-yellow-500 text-yellow-600'} text-left border-2 text-sm disabled:opacity-50 transition-colors duration-300`}
                        >
                          [Invite] Invite a player
                        </button>
                      </>
                    )}
                    {isLeader && (
                      <>
                        <button
                          onClick={() => {
                            setNewMotd(clanInfo.motd);
                            setShowMotdModal(true);
                          }}
                          disabled={loading}
                          className={`w-full px-3 py-2 ${theme === 'dark' ? 'bg-zinc-900 hover:bg-yellow-600/10 border-yellow-600/50 hover:border-yellow-500 text-yellow-500' : 'bg-white hover:bg-yellow-50 border-yellow-500/40 hover:border-yellow-500 text-yellow-600'} text-left border-2 text-sm disabled:opacity-50 transition-colors duration-300`}
                        >
                          [Edit] Update MOTD
                        </button>
                        <button
                          onClick={() => setShowDeclareWarModal(true)}
                          disabled={loading || !!activeWar}
                          className={`w-full px-3 py-2 ${theme === 'dark' ? 'bg-zinc-900 hover:bg-red-600/10 border-red-600/50 hover:border-red-500 text-red-500' : 'bg-white hover:bg-red-50 border-red-500/40 hover:border-red-500 text-red-600'} text-left border-2 text-sm disabled:opacity-50 transition-colors duration-300`}
                        >
                          [War] Declare war on another clan
                        </button>
                      </>
                    )}
                    <button
                      onClick={() => setShowDonateModal(true)}
                      disabled={loading}
                      className={`w-full px-3 py-2 ${theme === 'dark' ? 'bg-zinc-900 hover:bg-yellow-600/10 border-yellow-600/50 hover:border-yellow-500 text-yellow-500' : 'bg-white hover:bg-yellow-50 border-yellow-500/40 hover:border-yellow-500 text-yellow-600'} text-left border-2 text-sm disabled:opacity-50 transition-colors duration-300`}
                    >
                      [Donate] Contribute gold
                    </button>
                    {canManage && (
                      <button
                        onClick={() => setShowWithdrawModal(true)}
                        disabled={loading || !clanInfo || clanInfo.gold <= 0}
                        className={`w-full px-3 py-2 ${theme === 'dark' ? 'bg-zinc-900 hover:bg-yellow-600/10 border-yellow-600/50 hover:border-yellow-500 text-yellow-500' : 'bg-white hover:bg-yellow-50 border-yellow-500/40 hover:border-yellow-500 text-yellow-600'} text-left border-2 text-sm disabled:opacity-50 transition-colors duration-300`}
                        title="Leaders and Officers can withdraw gold"
                      >
                        [Withdraw] Take gold from treasury {isLeader ? '(Leader)' : '(Officer)'}
                      </button>
                    )}
                    {!isLeader && (
                      <button
                        onClick={handleLeaveClan}
                        disabled={loading}
                        className={`w-full px-3 py-2 bg-red-900 hover:bg-red-800 text-left border-2 border-red-700 text-sm ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} disabled:opacity-50 transition-colors duration-300`}
                      >
                        [Leave] Leave clan (24h cooldown)
                      </button>
                    )}
                  </div>
                </div>

                {resultText && (
                  <div className={`${theme === 'dark' ? 'bg-zinc-950 border-yellow-600/30' : 'bg-white border-yellow-500/40'} border-2 transition-colors duration-300`}>
                    <div className="p-4">
                      <pre className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} text-sm whitespace-pre-wrap transition-colors duration-300`}>{resultText.replace(/\\n/g, '\n')}</pre>
                    </div>
                  </div>
                )}
              </div>

              <div className="lg:col-span-2 space-y-4">
                <div className={`${theme === 'dark' ? 'bg-zinc-950 border-yellow-600/30' : 'bg-white border-yellow-500/40'} border-2 transition-colors duration-300`}>
                  <div className="bg-gradient-to-r from-yellow-600 to-yellow-500 border-b-2 border-yellow-600 px-3 py-2 transition-colors duration-300">
                    <h3 className="text-black font-bold text-sm">MEMBERS ({members.length})</h3>
                  </div>
                  <div className="p-3 space-y-2 max-h-96 overflow-y-auto">
                    {members.map((member) => (
                      <div key={member.id} className={`${theme === 'dark' ? 'bg-zinc-900/50 border-yellow-600/30' : 'bg-gray-50 border-yellow-500/40'} border-2 p-2 transition-colors duration-300`}>
                        <div className="flex justify-between items-start">
                          <div>
                            <div className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold text-sm transition-colors duration-300`}>
                              <UsernameDisplay
                                username={member.player.username}
                                donorTier={member.player.donor_tier || 'NONE'}
                              />
                              <span className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} text-xs ml-1 transition-colors duration-300`}>[{member.role}]</span>
                            </div>
                            <div className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} text-xs transition-colors duration-300`}>Level {member.player.level}</div>
                          </div>
                          <div className="flex gap-1">
                            {isLeader && member.player.id !== player.id && member.role === 'Member' && (
                              <button
                                onClick={() => handlePromoteMember(member.player.username)}
                                disabled={loading}
                                className={`px-2 py-1 bg-blue-900 hover:bg-blue-800 ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} border border-blue-700 text-xs disabled:opacity-50 transition-colors duration-300`}
                                title="Promote to Officer"
                              >
                                Promote
                              </button>
                            )}
                            {isLeader && member.player.id !== player.id && member.role === 'Officer' && (
                              <button
                                onClick={() => handleDemoteMember(member.player.username)}
                                disabled={loading}
                                className={`px-2 py-1 bg-gray-700 hover:bg-gray-600 ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} border border-gray-600 text-xs disabled:opacity-50 transition-colors duration-300`}
                                title="Demote to Member"
                              >
                                Demote
                              </button>
                            )}
                            {canManage && member.player.id !== player.id && member.role !== 'Leader' && (
                              <button
                                onClick={() => handleKickMember(member.player.username)}
                                disabled={loading}
                                className={`px-2 py-1 bg-red-900 hover:bg-red-800 ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} border border-red-700 text-xs disabled:opacity-50 transition-colors duration-300`}
                              >
                                Kick
                              </button>
                            )}
                          </div>
                        </div>
                      </div>
                    ))}
                  </div>
                </div>

                <div className={`${theme === 'dark' ? 'bg-zinc-950 border-yellow-600/30' : 'bg-white border-yellow-500/40'} border-2 transition-colors duration-300`}>
                  <div className="bg-gradient-to-r from-yellow-600 to-yellow-500 border-b-2 border-yellow-600 px-3 py-2 transition-colors duration-300">
                    <h3 className="text-black font-bold text-sm">CLAN LOG (Last 20)</h3>
                  </div>
                  <div className="p-3 space-y-2 max-h-96 overflow-y-auto">
                    {logs.length === 0 ? (
                      <div className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} text-sm text-center p-4 transition-colors duration-300`}>No activity yet</div>
                    ) : (
                      logs.map((log) => (
                        <div key={log.id} className={`${theme === 'dark' ? 'bg-zinc-900/50 border-yellow-600/30' : 'bg-gray-50 border-yellow-500/40'} border-2 p-2 text-xs transition-colors duration-300`}>
                          <div className="flex justify-between mb-1">
                            <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} font-bold transition-colors duration-300`}>[{log.log_type.toUpperCase()}]</span>
                            <span className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} transition-colors duration-300`}>{formatTime(log.created_at)}</span>
                          </div>
                          <div className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`}>{log.message}</div>
                        </div>
                      ))
                    )}
                  </div>
                </div>
              </div>
            </>
          )}
          </div>
        )}
      </div>

      {showCreateModal && (
        <div className="fixed inset-0 bg-black/80 flex items-center justify-center z-50 p-4" onClick={() => setShowCreateModal(false)}>
          <div className={`${theme === 'dark' ? 'bg-zinc-950' : 'bg-white'} border-4 border-yellow-600 max-w-md w-full transition-colors duration-300`} onClick={(e) => e.stopPropagation()}>
            <div className="bg-yellow-500 border-b-4 border-yellow-600 px-4 py-3 transition-colors duration-300">
              <h3 className="text-black font-bold text-lg">Create Clan</h3>
            </div>
            <div className="p-6 space-y-4">
              <div>
                <label className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} text-sm block mb-1 transition-colors duration-300`}>Clan Name</label>
                <input
                  type="text"
                  value={clanName}
                  onChange={(e) => setClanName(e.target.value)}
                  className={`w-full px-3 py-2 ${theme === 'dark' ? 'bg-zinc-900 border-yellow-600/50 text-yellow-500' : 'bg-white border-yellow-500/50 text-yellow-600'} border-2 focus:border-yellow-500 outline-none transition-colors duration-300`}
                  maxLength={30}
                />
              </div>
              <div>
                <label className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} text-sm block mb-1 transition-colors duration-300`}>Description (optional)</label>
                <textarea
                  value={clanDescription}
                  onChange={(e) => setClanDescription(e.target.value)}
                  className={`w-full px-3 py-2 ${theme === 'dark' ? 'bg-zinc-900 border-yellow-600/50 text-yellow-500' : 'bg-white border-yellow-500/50 text-yellow-600'} border-2 focus:border-yellow-500 outline-none transition-colors duration-300`}
                  rows={3}
                  maxLength={200}
                />
              </div>
              <div>
                <label className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} text-sm block mb-2 transition-colors duration-300`}>Clan Type (permanent)</label>
                <div className="space-y-2">
                  {['WAR', 'DEFENSE', 'PROSPERITY'].map((type) => (
                    <label key={type} className="flex items-center gap-2 cursor-pointer">
                      <input
                        type="radio"
                        name="clanType"
                        value={type}
                        checked={clanType === type}
                        onChange={(e) => setClanType(e.target.value as any)}
                        className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} transition-colors duration-300`}
                      />
                      <span className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} text-sm transition-colors duration-300`}>
                        {type} - <span className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} text-xs transition-colors duration-300`}>{getBonusesText(type)}</span>
                      </span>
                    </label>
                  ))}
                </div>
              </div>
              <div className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} text-xs transition-colors duration-300`}>
                Cost: 250 gold | Required: Level 10
              </div>
              <div className="flex gap-2">
                <button
                  onClick={handleCreateClan}
                  disabled={loading || !clanName.trim()}
                  className={`flex-1 px-4 py-3 bg-yellow-900 hover:bg-yellow-800 ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} border-2 border-yellow-700 font-bold disabled:opacity-50 transition-colors duration-300`}
                >
                  Create
                </button>
                <button
                  onClick={() => setShowCreateModal(false)}
                  className={`flex-1 px-4 py-2 ${theme === 'dark' ? 'bg-zinc-800 hover:bg-zinc-700 text-gray-400 border-zinc-700' : 'bg-gray-200 hover:bg-gray-300 text-gray-800 border-gray-300'} border-2 font-bold transition-colors duration-300`}
                >
                  Cancel
                </button>
              </div>
            </div>
          </div>
        </div>
      )}

      {showInviteModal && (
        <div className="fixed inset-0 bg-black/80 flex items-center justify-center z-50 p-4" onClick={() => setShowInviteModal(false)}>
          <div className={`${theme === 'dark' ? 'bg-zinc-950' : 'bg-white'} border-4 border-yellow-600 max-w-md w-full transition-colors duration-300`} onClick={(e) => e.stopPropagation()}>
            <div className="bg-yellow-500 border-b-4 border-yellow-600 px-4 py-3 transition-colors duration-300">
              <h3 className="text-black font-bold text-lg">Invite Player</h3>
            </div>
            <div className="p-6 space-y-4">
              <div className="relative">
                <label className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} text-sm block mb-1 transition-colors duration-300`}>Player Name</label>
                <input
                  type="text"
                  value={invitePlayerName}
                  onChange={(e) => handleInviteUsernameChange(e.target.value)}
                  onBlur={() => setTimeout(() => setShowInviteSuggestions(false), 200)}
                  onFocus={() => invitePlayerName.length >= 2 && inviteUsernameSuggestions.length > 0 && setShowInviteSuggestions(true)}
                  placeholder="Start typing username..."
                  className={`w-full px-3 py-2 ${theme === 'dark' ? 'bg-zinc-900 border-yellow-600/50 text-yellow-500 placeholder-gray-600' : 'bg-white border-yellow-500/50 text-yellow-600 placeholder-gray-700'} border-2 focus:border-yellow-500 outline-none transition-colors duration-300`}
                  autoComplete="off"
                />
                {showInviteSuggestions && inviteUsernameSuggestions.length > 0 && (
                  <div className={`absolute z-10 w-full mt-1 ${theme === 'dark' ? 'bg-zinc-900 border-yellow-600/50' : 'bg-white border-yellow-500/50'} border-2 max-h-48 overflow-y-auto transition-colors duration-300`}>
                    {inviteUsernameSuggestions.map((username, index) => (
                      <button
                        key={index}
                        type="button"
                        onClick={() => selectInviteUsername(username)}
                        className={`w-full px-4 py-2 text-left ${theme === 'dark' ? 'text-yellow-500 hover:bg-yellow-500/10' : 'text-yellow-600 hover:bg-yellow-50'} transition-colors border-b border-yellow-600/20 last:border-0 duration-300`}
                      >
                        {username}
                      </button>
                    ))}
                  </div>
                )}
              </div>
              <div className="flex gap-2">
                <button
                  onClick={handleInvitePlayer}
                  disabled={loading || !invitePlayerName.trim()}
                  className={`flex-1 px-4 py-3 bg-yellow-900 hover:bg-yellow-800 ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} border-2 border-yellow-700 font-bold disabled:opacity-50 transition-colors duration-300`}
                >
                  Invite
                </button>
                <button
                  onClick={() => setShowInviteModal(false)}
                  className={`flex-1 px-4 py-2 ${theme === 'dark' ? 'bg-zinc-800 hover:bg-zinc-700 text-gray-400 border-zinc-700' : 'bg-gray-200 hover:bg-gray-300 text-gray-800 border-gray-300'} border-2 font-bold transition-colors duration-300`}
                >
                  Cancel
                </button>
              </div>
            </div>
          </div>
        </div>
      )}

      {showDonateModal && (
        <div className="fixed inset-0 bg-black/80 flex items-center justify-center z-50 p-4" onClick={() => setShowDonateModal(false)}>
          <div className={`${theme === 'dark' ? 'bg-zinc-950' : 'bg-white'} border-4 border-yellow-600 max-w-md w-full transition-colors duration-300`} onClick={(e) => e.stopPropagation()}>
            <div className="bg-yellow-500 border-b-4 border-yellow-600 px-4 py-3 transition-colors duration-300">
              <h3 className="text-black font-bold text-lg">Donate Gold</h3>
            </div>
            <div className="p-6 space-y-4">
              <div>
                <label className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} text-sm block mb-1 transition-colors duration-300`}>Amount</label>
                <input
                  type="number"
                  value={donateAmount}
                  onChange={(e) => setDonateAmount(e.target.value)}
                  className={`w-full px-3 py-2 ${theme === 'dark' ? 'bg-zinc-900 border-yellow-600/50 text-yellow-500' : 'bg-white border-yellow-500/50 text-yellow-600'} border-2 focus:border-yellow-500 outline-none transition-colors duration-300`}
                  min="1"
                />
              </div>
              <div className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} text-xs transition-colors duration-300`}>
                Your gold: {player.gold}
              </div>
              <div className="flex gap-2">
                <button
                  onClick={handleDonate}
                  disabled={loading}
                  className={`flex-1 px-4 py-3 bg-yellow-900 hover:bg-yellow-800 ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} border-2 border-yellow-700 font-bold disabled:opacity-50 transition-colors duration-300`}
                >
                  Donate
                </button>
                <button
                  onClick={() => setShowDonateModal(false)}
                  className={`flex-1 px-4 py-2 ${theme === 'dark' ? 'bg-zinc-800 hover:bg-zinc-700 text-gray-400 border-zinc-700' : 'bg-gray-200 hover:bg-gray-300 text-gray-800 border-gray-300'} border-2 font-bold transition-colors duration-300`}
                >
                  Cancel
                </button>
              </div>
            </div>
          </div>
        </div>
      )}

      {showWithdrawModal && (
        <div className="fixed inset-0 bg-black/80 flex items-center justify-center z-50 p-4" onClick={() => setShowWithdrawModal(false)}>
          <div className={`${theme === 'dark' ? 'bg-zinc-950' : 'bg-white'} border-4 border-yellow-600 max-w-md w-full transition-colors duration-300`} onClick={(e) => e.stopPropagation()}>
            <div className="bg-yellow-500 border-b-4 border-yellow-600 px-4 py-3 transition-colors duration-300">
              <h3 className="text-black font-bold text-lg">Withdraw Gold</h3>
            </div>
            <div className="p-6 space-y-4">
              <div>
                <label className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} text-sm block mb-1 transition-colors duration-300`}>Amount</label>
                <input
                  type="number"
                  value={withdrawAmount}
                  onChange={(e) => setWithdrawAmount(e.target.value)}
                  className={`w-full px-3 py-2 ${theme === 'dark' ? 'bg-zinc-900 border-yellow-600/50 text-yellow-500' : 'bg-white border-yellow-500/50 text-yellow-600'} border-2 focus:border-yellow-500 outline-none transition-colors duration-300`}
                  min="1"
                  max={clanInfo?.gold || 0}
                />
              </div>
              <div className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} text-xs transition-colors duration-300`}>
                Clan treasury: {clanInfo?.gold || 0} gold
              </div>
              <div className="bg-yellow-900/30 border border-yellow-700 p-2 transition-colors duration-300">
                <div className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} text-xs transition-colors duration-300`}>
                  Only Officers and Leaders can withdraw gold from the clan treasury.
                </div>
              </div>
              <div className="flex gap-2">
                <button
                  onClick={handleWithdraw}
                  disabled={loading}
                  className={`flex-1 px-4 py-3 bg-yellow-900 hover:bg-yellow-800 ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} border-2 border-yellow-700 font-bold disabled:opacity-50 transition-colors duration-300`}
                >
                  Withdraw
                </button>
                <button
                  onClick={() => setShowWithdrawModal(false)}
                  className={`flex-1 px-4 py-2 ${theme === 'dark' ? 'bg-zinc-800 hover:bg-zinc-700 text-gray-400 border-zinc-700' : 'bg-gray-200 hover:bg-gray-300 text-gray-800 border-gray-300'} border-2 font-bold transition-colors duration-300`}
                >
                  Cancel
                </button>
              </div>
            </div>
          </div>
        </div>
      )}

      {showMotdModal && (
        <div className="fixed inset-0 bg-black/80 flex items-center justify-center z-50 p-4" onClick={() => setShowMotdModal(false)}>
          <div className={`${theme === 'dark' ? 'bg-zinc-950' : 'bg-white'} border-4 border-yellow-600 max-w-md w-full transition-colors duration-300`} onClick={(e) => e.stopPropagation()}>
            <div className="bg-yellow-500 border-b-4 border-yellow-600 px-4 py-3 transition-colors duration-300">
              <h3 className="text-black font-bold text-lg">Update MOTD</h3>
            </div>
            <div className="p-6 space-y-4">
              <div>
                <label className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} text-sm block mb-1 transition-colors duration-300`}>Message of the Day</label>
                <textarea
                  value={newMotd}
                  onChange={(e) => setNewMotd(e.target.value)}
                  className={`w-full px-3 py-2 ${theme === 'dark' ? 'bg-zinc-900 border-yellow-600/50 text-yellow-500' : 'bg-white border-yellow-500/50 text-yellow-600'} border-2 focus:border-yellow-500 outline-none transition-colors duration-300`}
                  rows={4}
                  maxLength={200}
                />
              </div>
              <div className="flex gap-2">
                <button
                  onClick={handleUpdateMotd}
                  disabled={loading}
                  className={`flex-1 px-4 py-3 bg-yellow-900 hover:bg-yellow-800 ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} border-2 border-yellow-700 font-bold disabled:opacity-50 transition-colors duration-300`}
                >
                  Update
                </button>
                <button
                  onClick={() => setShowMotdModal(false)}
                  className={`flex-1 px-4 py-2 ${theme === 'dark' ? 'bg-zinc-800 hover:bg-zinc-700 text-gray-400 border-zinc-700' : 'bg-gray-200 hover:bg-gray-300 text-gray-800 border-gray-300'} border-2 font-bold transition-colors duration-300`}
                >
                  Cancel
                </button>
              </div>
            </div>
          </div>
        </div>
      )}

      {showDeclareWarModal && (
        <div className="fixed inset-0 bg-black/80 flex items-center justify-center z-50 p-4" onClick={() => setShowDeclareWarModal(false)}>
          <div className={`${theme === 'dark' ? 'bg-zinc-950' : 'bg-white'} border-4 border-red-600 max-w-md w-full transition-colors duration-300`} onClick={(e) => e.stopPropagation()}>
            <div className="bg-red-500 border-b-4 border-red-600 px-4 py-3 transition-colors duration-300">
              <h3 className="text-black font-bold text-lg">Declare War</h3>
            </div>
            <div className="p-6 space-y-4">
              <div className="bg-red-900/30 border border-red-700 p-3 transition-colors duration-300">
                <div className={`${theme === 'dark' ? 'text-red-400' : 'text-red-600'} text-sm font-bold mb-2 transition-colors duration-300`}>
                  War Requirements:
                </div>
                <ul className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} text-xs space-y-1 list-disc list-inside transition-colors duration-300`}>
                  <li>Cost: 1,000 gold from clan treasury</li>
                  <li>Your clan: Level 2+, 3+ members</li>
                  <li>Target clan: Level 2+, 3+ members</li>
                  <li>No active or pending wars</li>
                  <li>Target has 24 hours to accept or decline</li>
                  <li>Wars last 7 days if accepted</li>
                </ul>
              </div>
              <div>
                <label className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} text-sm block mb-1 transition-colors duration-300`}>Target Clan</label>
                <select
                  value={warTargetClanId}
                  onChange={(e) => setWarTargetClanId(e.target.value)}
                  className={`w-full px-3 py-2 ${theme === 'dark' ? 'bg-zinc-900 border-yellow-600/50 text-yellow-500' : 'bg-white border-yellow-500/50 text-yellow-600'} border-2 focus:border-yellow-500 outline-none transition-colors duration-300`}
                >
                  <option value="">Select a clan...</option>
                  {allClans
                    .filter(clan => clan.id !== clanInfo?.id)
                    .map(clan => {
                      const meetsRequirements = clan.member_count >= 3;
                      return (
                        <option
                          key={clan.id}
                          value={clan.id}
                          disabled={!meetsRequirements}
                        >
                          {clan.name} ({clan.member_count} members) {!meetsRequirements ? '- Need 3+ members' : ''}
                        </option>
                      );
                    })}
                </select>
                {allClans.filter(clan => clan.id !== clanInfo?.id && clan.member_count >= 3).length === 0 && (
                  <div className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} text-xs mt-2 transition-colors duration-300`}>
                    No eligible clans available. Target clans must have 3+ members.
                  </div>
                )}
              </div>
              <div>
                <label className={`${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} text-sm block mb-1 transition-colors duration-300`}>War Declaration Message</label>
                <textarea
                  value={warMessage}
                  onChange={(e) => setWarMessage(e.target.value)}
                  className={`w-full px-3 py-2 ${theme === 'dark' ? 'bg-zinc-900 border-yellow-600/50 text-yellow-500' : 'bg-white border-yellow-500/50 text-yellow-600'} border-2 focus:border-yellow-500 outline-none transition-colors duration-300`}
                  rows={3}
                  maxLength={200}
                  placeholder="We declare war!"
                />
              </div>
              <div className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} text-xs space-y-1 transition-colors duration-300`}>
                <div>Clan treasury: {clanInfo?.gold || 0} gold (Need 1,000 gold)</div>
                <div>Your clan members: {clanInfo?.member_count || 0} (Need 3+ members)</div>
              </div>
              <div className="flex gap-2">
                <button
                  onClick={handleDeclareWar}
                  disabled={
                    loading ||
                    !warTargetClanId ||
                    !clanInfo ||
                    clanInfo.gold < 1000 ||
                    clanInfo.member_count < 3 ||
                    !allClans.find(c => c.id === warTargetClanId && c.member_count >= 3)
                  }
                  className={`flex-1 px-4 py-3 bg-red-900 hover:bg-red-800 ${theme === 'dark' ? 'text-yellow-500' : 'text-gray-900'} border-2 border-red-700 font-bold disabled:opacity-50 transition-colors duration-300`}
                >
                  Declare War (1,000 gold)
                </button>
                <button
                  onClick={() => {
                    setShowDeclareWarModal(false);
                    setWarTargetClanId('');
                    setWarMessage('We declare war!');
                  }}
                  className={`flex-1 px-4 py-2 ${theme === 'dark' ? 'bg-zinc-800 hover:bg-zinc-700 text-gray-400 border-zinc-700' : 'bg-gray-200 hover:bg-gray-300 text-gray-800 border-gray-300'} border-2 font-bold transition-colors duration-300`}
                >
                  Cancel
                </button>
              </div>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
