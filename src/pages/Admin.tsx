import { useState, useEffect } from 'react';
import { supabase } from '../lib/supabase';
import { Shield, Users, MessageSquare, Activity, AlertTriangle, FileText, Award, Newspaper, ChevronDown, ChevronUp, Menu, X, ArrowRightLeft } from 'lucide-react';
import { useAuth } from '../contexts/AuthContext';
import { useTheme } from '../contexts/ThemeContext';

interface DMReport {
  id: string;
  reporter_username: string;
  reported_username: string;
  message_snapshot: {
    content: string;
    created_at: string;
  };
  context_snapshot: Array<{
    sender_username: string;
    content: string;
    created_at: string;
  }>;
  reason: string;
  status: string;
  created_at: string;
}

interface AdminLog {
  id: string;
  admin_username: string;
  target_username: string;
  action_type: string;
  reason: string;
  details: Record<string, unknown>;
  created_at: string;
}

interface NewsPost {
  id: string;
  title: string;
  content: string;
  created_at: string;
  created_by_username: string;
  is_pinned: boolean;
}

interface GoldTransfer {
  id: string;
  from_player: {
    username: string;
    player_id: string;
  };
  to_player: {
    username: string;
    player_id: string;
  };
  amount: number;
  fee: number;
  net_amount: number;
  from_balance_after: number;
  to_balance_after: number;
  created_at: string;
}

export default function Admin() {
  const { player } = useAuth();
  const { theme } = useTheme();
  const [activeTab, setActiveTab] = useState<'reports' | 'logs' | 'actions' | 'rules' | 'donors' | 'news' | 'transfers'>('reports');
  const [reports, setReports] = useState<DMReport[]>([]);
  const [logs, setLogs] = useState<AdminLog[]>([]);
  const [newsPosts, setNewsPosts] = useState<NewsPost[]>([]);
  const [transfers, setTransfers] = useState<GoldTransfer[]>([]);
  const [loading, setLoading] = useState(true);
  const [actionResult, setActionResult] = useState<string>('');

  const [targetUserId, setTargetUserId] = useState('');
  const [reason, setReason] = useState('');
  const [resources, setResources] = useState({ gold: '', food: '', wood: '', stone: '' });
  const [newHealth, setNewHealth] = useState('');

  const [turnUserId, setTurnUserId] = useState('');
  const [newTurns, setNewTurns] = useState('');
  const [turnUserSearch, setTurnUserSearch] = useState('');

  const [rulesContent, setRulesContent] = useState('');
  const [rulesUpdatedAt, setRulesUpdatedAt] = useState<string>('');

  const [donorUserId, setDonorUserId] = useState('');
  const [donorTier, setDonorTier] = useState<'NONE' | 'GREEN' | 'ORANGE' | 'RED' | 'PURPLE'>('GREEN');

  const [newsTitle, setNewsTitle] = useState('');
  const [newsContent, setNewsContent] = useState('');
  const [newsPinned, setNewsPinned] = useState(false);
  const [expandedNewsIds, setExpandedNewsIds] = useState<Set<string>>(new Set());
  const [mobileMenuOpen, setMobileMenuOpen] = useState(false);

  useEffect(() => {
    if (activeTab === 'reports') {
      loadReports();
    } else if (activeTab === 'logs') {
      loadLogs();
    } else if (activeTab === 'rules') {
      loadRules();
    } else if (activeTab === 'news') {
      loadNews();
    } else if (activeTab === 'transfers') {
      loadTransfers();
    }
  }, [activeTab]);

  const loadReports = async () => {
    setLoading(true);
    try {
      const { data, error } = await supabase.rpc('admin_get_dm_reports', { report_limit: 50 });
      if (error) throw error;
      setReports(data || []);
    } catch (error: unknown) {
      console.error('Failed to load reports:', error);
      setActionResult('Failed to load reports');
    } finally {
      setLoading(false);
    }
  };

  const loadLogs = async () => {
    setLoading(true);
    try {
      const { data, error } = await supabase.rpc('admin_get_logs', { log_limit: 100 });
      if (error) throw error;
      setLogs(data || []);
    } catch (error: unknown) {
      console.error('Failed to load logs:', error);
      setActionResult('Failed to load logs');
    } finally {
      setLoading(false);
    }
  };

  const loadTransfers = async () => {
    setLoading(true);
    try {
      const { data, error } = await supabase
        .from('gold_transfers')
        .select(`
          id,
          amount,
          fee,
          net_amount,
          from_balance_after,
          to_balance_after,
          created_at,
          from_player:players!gold_transfers_from_player_id_fkey(username, player_id),
          to_player:players!gold_transfers_to_player_id_fkey(username, player_id)
        `)
        .order('created_at', { ascending: false })
        .limit(100);

      if (error) throw error;
      setTransfers(data || []);
    } catch (error: unknown) {
      console.error('Failed to load transfers:', error);
      setActionResult('Failed to load transfers');
    } finally {
      setLoading(false);
    }
  };

  const loadRules = async () => {
    setLoading(true);
    try {
      const { data, error } = await supabase.rpc('get_game_rules');
      if (error) throw error;
      if (data && data.success) {
        setRulesContent(data.content);
        setRulesUpdatedAt(data.updated_at);
      }
    } catch (error: unknown) {
      console.error('Failed to load rules:', error);
      setActionResult('Failed to load rules');
    } finally {
      setLoading(false);
    }
  };

  const handleUpdateRules = async () => {
    if (!player || !rulesContent.trim()) {
      setActionResult('Rules content cannot be empty');
      return;
    }

    setActionResult('Updating rules...');
    try {
      const { data, error } = await supabase.rpc('update_game_rules', {
        p_admin_id: player.id,
        p_new_content: rulesContent
      });

      if (error) throw error;
      const result = data as { success: boolean; error?: string; message?: string };

      if (result.success) {
        setActionResult('Rules updated successfully! All players will need to re-accept.');
        loadRules();
      } else {
        setActionResult(result.error || 'Failed to update rules');
      }
    } catch (error: unknown) {
      const message = error instanceof Error ? error.message : 'Unknown error';
      setActionResult(`Error: ${message}`);
    }
  };

  const handleAdminAction = async (action: string) => {
    if (!targetUserId || !reason) {
      setActionResult('User ID and reason are required');
      return;
    }

    setActionResult('Processing...');
    try {
      let result;
      switch (action) {
        case 'mute_dms':
          result = await supabase.rpc('admin_mute_user_dms', { target_user_id: targetUserId, reason });
          break;
        case 'mute_chat':
          result = await supabase.rpc('admin_mute_user_chat', { target_user_id: targetUserId, reason });
          break;
        case 'unmute_dms':
          result = await supabase.rpc('admin_unmute_user_dms', { target_user_id: targetUserId, reason });
          break;
        case 'unmute_chat':
          result = await supabase.rpc('admin_unmute_user_chat', { target_user_id: targetUserId, reason });
          break;
        case 'remove_clan':
          result = await supabase.rpc('admin_remove_from_clan', { target_user_id: targetUserId, reason });
          break;
        default:
          throw new Error('Invalid action');
      }

      if (result.error) throw result.error;
      const data = result.data as { success: boolean; error?: string; message?: string };
      setActionResult(data.success ? data.message || 'Success' : data.error || 'Failed');
      setTargetUserId('');
      setReason('');
    } catch (error: unknown) {
      const message = error instanceof Error ? error.message : 'Unknown error';
      setActionResult(`Error: ${message}`);
    }
  };

  const handleAdjustResources = async () => {
    if (!targetUserId || !reason) {
      setActionResult('User ID and reason are required');
      return;
    }

    setActionResult('Processing...');
    try {
      const { data, error } = await supabase.rpc('admin_adjust_resources', {
        target_user_id: targetUserId,
        gold_amount: resources.gold ? parseInt(resources.gold) : null,
        food_amount: resources.food ? parseInt(resources.food) : null,
        wood_amount: resources.wood ? parseInt(resources.wood) : null,
        stone_amount: resources.stone ? parseInt(resources.stone) : null,
        reason
      });

      if (error) throw error;
      const result = data as { success: boolean; error?: string; message?: string };
      setActionResult(result.success ? result.message || 'Success' : result.error || 'Failed');
      setTargetUserId('');
      setReason('');
      setResources({ gold: '', food: '', wood: '', stone: '' });
    } catch (error: unknown) {
      const message = error instanceof Error ? error.message : 'Unknown error';
      setActionResult(`Error: ${message}`);
    }
  };

  const handleSetHealth = async () => {
    if (!targetUserId || !reason || !newHealth) {
      setActionResult('User ID, health value, and reason are required');
      return;
    }

    setActionResult('Processing...');
    try {
      const { data, error } = await supabase.rpc('admin_set_health', {
        target_user_id: targetUserId,
        new_health: parseInt(newHealth),
        reason
      });

      if (error) throw error;
      const result = data as { success: boolean; error?: string; message?: string };
      setActionResult(result.success ? result.message || 'Success' : result.error || 'Failed');
      setTargetUserId('');
      setReason('');
      setNewHealth('');
    } catch (error: unknown) {
      const message = error instanceof Error ? error.message : 'Unknown error';
      setActionResult(`Error: ${message}`);
    }
  };

  const handleSearchUser = async () => {
    if (!turnUserSearch.trim()) {
      setActionResult('Enter a username or player ID to search');
      return;
    }

    setActionResult('Searching...');
    try {
      const { data, error } = await supabase
        .from('players')
        .select('id, username, player_id')
        .or(`username.ilike.%${turnUserSearch}%,player_id.ilike.%${turnUserSearch}%`)
        .limit(1)
        .maybeSingle();

      if (error) throw error;

      if (!data) {
        setActionResult('User not found');
        return;
      }

      setTurnUserId(data.player_id);
      setActionResult(`Found: ${data.username} (${data.player_id})`);
    } catch (error: unknown) {
      const message = error instanceof Error ? error.message : 'Search failed';
      setActionResult(`Error: ${message}`);
    }
  };

  const handleAdjustTurns = async () => {
    if (!turnUserId || !newTurns) {
      setActionResult('User ID and turns value are required');
      return;
    }

    setActionResult('Processing...');
    try {
      const { data, error } = await supabase.rpc('admin_adjust_turns', {
        target_user_id: turnUserId,
        turn_amount: parseInt(newTurns)
      });

      if (error) {
        setActionResult(`Error: ${error.message}`);
        return;
      }

      const result = data as { success: boolean; error?: string; message?: string };
      setActionResult(result.success ? result.message || 'Success' : result.error || 'Failed');

      if (result.success) {
        setTurnUserId('');
        setNewTurns('');
        setTurnUserSearch('');
      }
    } catch (error: unknown) {
      const message = error instanceof Error ? error.message : JSON.stringify(error);
      setActionResult(`Error: ${message}`);
    }
  };

  const formatDate = (timestamp: string) => {
    return new Date(timestamp).toLocaleString();
  };

  const handleSetDonorStatus = async () => {
    if (!donorUserId) {
      setActionResult('User ID is required');
      return;
    }

    setActionResult('Processing...');
    try {
      const { data, error } = await supabase.rpc('admin_set_donor_tier', {
        target_user_id: donorUserId,
        new_tier: donorTier
      });

      if (error) throw error;
      const result = data as { success: boolean; error?: string; message?: string };
      setActionResult(result.success ? result.message || 'Success' : result.error || 'Failed');
      setDonorUserId('');
      setDonorTier('GREEN');
    } catch (error: unknown) {
      const message = error instanceof Error ? error.message : 'Unknown error';
      setActionResult(`Error: ${message}`);
    }
  };

  const loadNews = async () => {
    setLoading(true);
    try {
      const { data, error } = await supabase.rpc('get_latest_news', { p_limit: 50 });
      if (error) throw error;
      setNewsPosts(data || []);
    } catch (error: unknown) {
      console.error('Failed to load news:', error);
      setActionResult('Failed to load news posts');
    } finally {
      setLoading(false);
    }
  };

  const handleCreateNews = async () => {
    if (!player || !newsTitle.trim() || !newsContent.trim()) {
      setActionResult('Title and content are required');
      return;
    }

    setActionResult('Creating news post...');
    try {
      const { data, error } = await supabase.rpc('create_news_post', {
        p_player_id: player.id,
        p_title: newsTitle,
        p_content: newsContent,
        p_is_pinned: newsPinned
      });

      if (error) throw error;
      const result = data as { success: boolean; error?: string; message?: string };

      if (result.success) {
        setActionResult('News post created successfully!');
        setNewsTitle('');
        setNewsContent('');
        setNewsPinned(false);
        loadNews();
      } else {
        setActionResult(result.error || 'Failed to create news post');
      }
    } catch (error: unknown) {
      const message = error instanceof Error ? error.message : 'Unknown error';
      setActionResult(`Error: ${message}`);
    }
  };

  const handleDeleteNews = async (postId: string) => {
    if (!player) return;

    if (!confirm('Are you sure you want to delete this news post?')) return;

    setActionResult('Deleting news post...');
    try {
      const { data, error } = await supabase.rpc('delete_news_post', {
        p_player_id: player.id,
        p_post_id: postId
      });

      if (error) throw error;
      const result = data as { success: boolean; error?: string; message?: string };

      if (result.success) {
        setActionResult('News post deleted successfully!');
        loadNews();
      } else {
        setActionResult(result.error || 'Failed to delete news post');
      }
    } catch (error: unknown) {
      const message = error instanceof Error ? error.message : 'Unknown error';
      setActionResult(`Error: ${message}`);
    }
  };

  const toggleNewsExpanded = (postId: string) => {
    const newExpanded = new Set(expandedNewsIds);
    if (newExpanded.has(postId)) {
      newExpanded.delete(postId);
    } else {
      newExpanded.add(postId);
    }
    setExpandedNewsIds(newExpanded);
  };

  const handleTabChange = (tab: 'reports' | 'logs' | 'actions' | 'rules' | 'donors' | 'news') => {
    setActiveTab(tab);
    setMobileMenuOpen(false);
  };

  return (
    <div className="max-w-7xl mx-auto">
      <div className="flex items-center gap-3 mb-8">
        <Shield className="w-8 h-8 text-red-600" />
        <div>
          <h1 className={`text-3xl font-bold ${theme === 'dark' ? 'text-gray-900' : 'text-gray-100'}`}>Admin Panel</h1>
          <p className={`${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'}`}>Moderation and system administration</p>
        </div>
      </div>

      <div className="mb-6">
        <div className="md:hidden flex justify-end mb-2">
          <button
            onClick={() => setMobileMenuOpen(!mobileMenuOpen)}
            className={`p-2 ${theme === 'dark' ? 'text-gray-600 hover:text-gray-900 hover:bg-gray-100' : 'text-gray-700 hover:text-gray-100 hover:bg-gray-700'} rounded-lg transition-colors`}
          >
            {mobileMenuOpen ? <X className="w-6 h-6" /> : <Menu className="w-6 h-6" />}
          </button>
        </div>

        <div className={`${mobileMenuOpen ? 'flex flex-col' : 'hidden'} md:flex md:flex-row gap-4 border-b ${theme === 'dark' ? 'border-gray-200' : 'border-gray-700'}`}>
          <button
            onClick={() => handleTabChange('reports')}
            className={`w-full md:w-auto pb-3 px-4 font-medium transition-colors ${
              activeTab === 'reports'
                ? 'text-red-600 md:border-b-2 border-red-600 bg-red-50 md:bg-transparent'
                : `${theme === 'dark' ? 'text-gray-500 hover:text-gray-700 hover:bg-gray-50' : 'text-gray-700 hover:text-gray-100 hover:bg-gray-700'}`
            }`}
          >
            <div className="flex items-center gap-2">
              <AlertTriangle className="w-4 h-4" />
              DM Reports
            </div>
          </button>
          <button
            onClick={() => handleTabChange('logs')}
            className={`w-full md:w-auto pb-3 px-4 font-medium transition-colors ${
              activeTab === 'logs'
                ? 'text-red-600 md:border-b-2 border-red-600 bg-red-50 md:bg-transparent'
                : `${theme === 'dark' ? 'text-gray-500 hover:text-gray-700 hover:bg-gray-50' : 'text-gray-700 hover:text-gray-100 hover:bg-gray-700'}`
            }`}
          >
            <div className="flex items-center gap-2">
              <Activity className="w-4 h-4" />
              Admin Logs
            </div>
          </button>
          <button
            onClick={() => handleTabChange('actions')}
            className={`w-full md:w-auto pb-3 px-4 font-medium transition-colors ${
              activeTab === 'actions'
                ? 'text-red-600 md:border-b-2 border-red-600 bg-red-50 md:bg-transparent'
                : `${theme === 'dark' ? 'text-gray-500 hover:text-gray-700 hover:bg-gray-50' : 'text-gray-700 hover:text-gray-100 hover:bg-gray-700'}`
            }`}
          >
            <div className="flex items-center gap-2">
              <Users className="w-4 h-4" />
              Admin Actions
            </div>
          </button>
          <button
            onClick={() => handleTabChange('rules')}
            className={`w-full md:w-auto pb-3 px-4 font-medium transition-colors ${
              activeTab === 'rules'
                ? 'text-red-600 md:border-b-2 border-red-600 bg-red-50 md:bg-transparent'
                : `${theme === 'dark' ? 'text-gray-500 hover:text-gray-700 hover:bg-gray-50' : 'text-gray-700 hover:text-gray-100 hover:bg-gray-700'}`
            }`}
          >
            <div className="flex items-center gap-2">
              <FileText className="w-4 h-4" />
              Rules
            </div>
          </button>
          <button
            onClick={() => handleTabChange('donors')}
            className={`w-full md:w-auto pb-3 px-4 font-medium transition-colors ${
              activeTab === 'donors'
                ? 'text-red-600 md:border-b-2 border-red-600 bg-red-50 md:bg-transparent'
                : `${theme === 'dark' ? 'text-gray-500 hover:text-gray-700 hover:bg-gray-50' : 'text-gray-700 hover:text-gray-100 hover:bg-gray-700'}`
            }`}
          >
            <div className="flex items-center gap-2">
              <Award className="w-4 h-4" />
              Donors
            </div>
          </button>
          <button
            onClick={() => handleTabChange('news')}
            className={`w-full md:w-auto pb-3 px-4 font-medium transition-colors ${
              activeTab === 'news'
                ? 'text-red-600 md:border-b-2 border-red-600 bg-red-50 md:bg-transparent'
                : `${theme === 'dark' ? 'text-gray-500 hover:text-gray-700 hover:bg-gray-50' : 'text-gray-700 hover:text-gray-100 hover:bg-gray-700'}`
            }`}
          >
            <div className="flex items-center gap-2">
              <Newspaper className="w-4 h-4" />
              News
            </div>
          </button>
          <button
            onClick={() => handleTabChange('transfers')}
            className={`w-full md:w-auto pb-3 px-4 font-medium transition-colors ${
              activeTab === 'transfers'
                ? 'text-red-600 md:border-b-2 border-red-600 bg-red-50 md:bg-transparent'
                : `${theme === 'dark' ? 'text-gray-500 hover:text-gray-700 hover:bg-gray-50' : 'text-gray-700 hover:text-gray-100 hover:bg-gray-700'}`
            }`}
          >
            <div className="flex items-center gap-2">
              <ArrowRightLeft className="w-4 h-4" />
              Gold Transfers
            </div>
          </button>
        </div>
      </div>

      {activeTab === 'reports' && (
        <div className="space-y-4">
          <h2 className={`text-xl font-bold ${theme === 'dark' ? 'text-gray-900' : 'text-gray-100'}`}>DM Reports</h2>
          {loading ? (
            <div className={`text-center py-8 ${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'}`}>Loading reports...</div>
          ) : reports.length === 0 ? (
            <div className={`${theme === 'dark' ? 'bg-white' : 'bg-gray-50'} transition-colors duration-300 rounded-lg border ${theme === 'dark' ? 'border-gray-200' : 'border-gray-700'} p-8 text-center ${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'}`}>
              No reports found
            </div>
          ) : (
            reports.map((report) => (
              <div key={report.id} className={`${theme === 'dark' ? 'bg-white' : 'bg-gray-50'} transition-colors duration-300 rounded-lg border ${theme === 'dark' ? 'border-gray-200' : 'border-gray-700'} p-6`}>
                <div className="flex justify-between items-start mb-4">
                  <div>
                    <div className="flex items-center gap-2 mb-1">
                      <span className={`font-medium ${theme === 'dark' ? 'text-gray-900' : 'text-gray-100'}`}>{report.reporter_username}</span>
                      <span className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'}`}>reported</span>
                      <span className="font-medium text-red-600">{report.reported_username}</span>
                    </div>
                    <p className={`text-sm ${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'}`}>{formatDate(report.created_at)}</p>
                  </div>
                  <span className={`px-3 py-1 rounded-full text-xs font-medium ${
                    report.status === 'pending'
                      ? 'bg-yellow-100 text-yellow-800'
                      : report.status === 'resolved'
                      ? 'bg-green-100 text-green-800'
                      : 'bg-gray-100 text-gray-800'
                  }`}>
                    {report.status}
                  </span>
                </div>

                <div className="mb-4">
                  <p className={`text-sm font-medium ${theme === 'dark' ? 'text-gray-700' : 'text-gray-800'} mb-1`}>Reason:</p>
                  <p className={`${theme === 'dark' ? 'text-gray-900' : 'text-gray-100'}`}>{report.reason}</p>
                </div>

                <div className="mb-4 bg-red-50 border border-red-200 rounded p-3">
                  <p className="text-sm font-medium text-red-800 mb-2">Reported Message:</p>
                  <p className={`${theme === 'dark' ? 'text-gray-900' : 'text-gray-100'}`}>{report.message_snapshot.content}</p>
                  <p className={`text-xs ${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} mt-1`}>
                    {formatDate(report.message_snapshot.created_at)}
                  </p>
                </div>

                {report.context_snapshot && report.context_snapshot.length > 0 && (
                  <details className="mt-4">
                    <summary className={`cursor-pointer text-sm font-medium ${theme === 'dark' ? 'text-gray-700 hover:text-gray-900' : 'text-gray-800 hover:text-gray-100'}`}>
                      View Context ({report.context_snapshot.length} messages)
                    </summary>
                    <div className={`mt-3 space-y-2 pl-4 border-l-2 ${theme === 'dark' ? 'border-gray-200' : 'border-gray-700'}`}>
                      {report.context_snapshot.map((msg, idx) => (
                        <div key={idx} className="text-sm">
                          <span className={`font-medium ${theme === 'dark' ? 'text-gray-900' : 'text-gray-100'}`}>{msg.sender_username}:</span>
                          <span className={`${theme === 'dark' ? 'text-gray-700' : 'text-gray-800'} ml-2`}>{msg.content}</span>
                          <span className={`text-xs ${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'} ml-2`}>
                            {formatDate(msg.created_at)}
                          </span>
                        </div>
                      ))}
                    </div>
                  </details>
                )}
              </div>
            ))
          )}
        </div>
      )}

      {activeTab === 'logs' && (
        <div className="space-y-4">
          <h2 className={`text-xl font-bold ${theme === 'dark' ? 'text-gray-900' : 'text-gray-100'}`}>Admin Action Logs</h2>
          {loading ? (
            <div className={`text-center py-8 ${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'}`}>Loading logs...</div>
          ) : logs.length === 0 ? (
            <div className={`${theme === 'dark' ? 'bg-white' : 'bg-gray-50'} transition-colors duration-300 rounded-lg border ${theme === 'dark' ? 'border-gray-200' : 'border-gray-700'} p-8 text-center ${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'}`}>
              No logs found
            </div>
          ) : (
            <div className={`${theme === 'dark' ? 'bg-white' : 'bg-gray-50'} transition-colors duration-300 rounded-lg border ${theme === 'dark' ? 'border-gray-200 divide-gray-200' : 'border-gray-700 divide-gray-700'} divide-y`}>
              {logs.map((log) => (
                <div key={log.id} className="p-4 hover:bg-gray-50">
                  <div className="flex justify-between items-start mb-2">
                    <div className="flex items-center gap-2">
                      <span className={`font-medium ${theme === 'dark' ? 'text-gray-900' : 'text-gray-100'}`}>{log.admin_username}</span>
                      <span className={`${theme === 'dark' ? 'text-gray-500' : 'text-gray-700'}`}>→</span>
                      <span className="font-medium text-gray-700">{log.target_username}</span>
                    </div>
                    <span className="text-xs text-gray-500">{formatDate(log.created_at)}</span>
                  </div>
                  <div className="flex items-center gap-2 mb-1">
                    <span className="px-2 py-1 bg-blue-100 text-blue-800 rounded text-xs font-medium">
                      {log.action_type}
                    </span>
                  </div>
                  <p className="text-sm text-gray-700 mb-1">
                    <span className="font-medium">Reason:</span> {log.reason}
                  </p>
                  {log.details && Object.keys(log.details).length > 0 && (
                    <details className="mt-2">
                      <summary className={`cursor-pointer text-xs ${theme === 'dark' ? 'text-gray-600 hover:text-gray-900' : 'text-gray-700 hover:text-gray-100'}`}>
                        View Details
                      </summary>
                      <pre className="mt-2 text-xs bg-gray-100 p-2 rounded overflow-x-auto">
                        {JSON.stringify(log.details, null, 2)}
                      </pre>
                    </details>
                  )}
                </div>
              ))}
            </div>
          )}
        </div>
      )}

      {activeTab === 'actions' && (
        <div className="space-y-6">
          <h2 className={`text-xl font-bold ${theme === 'dark' ? 'text-gray-900' : 'text-gray-100'}`}>Admin Actions</h2>

          {actionResult && (
            <div className={`p-4 rounded-lg ${
              actionResult.includes('Error') || actionResult.includes('Failed')
                ? 'bg-red-50 text-red-900 border border-red-200'
                : 'bg-green-50 text-green-900 border border-green-200'
            }`}>
              {actionResult}
            </div>
          )}

          <div className={`${theme === 'dark' ? 'bg-white' : 'bg-gray-50'} transition-colors duration-300 rounded-lg border ${theme === 'dark' ? 'border-gray-200' : 'border-gray-700'} p-6`}>
            <h3 className={`font-bold ${theme === 'dark' ? 'text-gray-900' : 'text-gray-100'} mb-4 flex items-center gap-2`}>
              <MessageSquare className="w-5 h-5" />
              Mute Controls
            </h3>
            <div className="space-y-3">
              <input
                type="text"
                placeholder="User ID"
                value={targetUserId}
                onChange={(e) => setTargetUserId(e.target.value)}
                className={`w-full px-4 py-2 border ${theme === 'dark' ? 'border-gray-300' : 'border-gray-700'} rounded-lg focus:ring-2 focus:ring-red-500 focus:border-transparent`}
              />
              <input
                type="text"
                placeholder="Reason"
                value={reason}
                onChange={(e) => setReason(e.target.value)}
                className={`w-full px-4 py-2 border ${theme === 'dark' ? 'border-gray-300' : 'border-gray-700'} rounded-lg focus:ring-2 focus:ring-red-500 focus:border-transparent`}
              />
              <div className="grid grid-cols-2 gap-3">
                <button
                  onClick={() => handleAdminAction('mute_dms')}
                  className="px-4 py-2 bg-red-600 text-white rounded-lg hover:bg-red-700 transition-colors"
                >
                  Mute DMs
                </button>
                <button
                  onClick={() => handleAdminAction('unmute_dms')}
                  className="px-4 py-2 bg-green-600 text-white rounded-lg hover:bg-green-700 transition-colors"
                >
                  Unmute DMs
                </button>
                <button
                  onClick={() => handleAdminAction('mute_chat')}
                  className="px-4 py-2 bg-red-600 text-white rounded-lg hover:bg-red-700 transition-colors"
                >
                  Mute Clan Chat
                </button>
                <button
                  onClick={() => handleAdminAction('unmute_chat')}
                  className="px-4 py-2 bg-green-600 text-white rounded-lg hover:bg-green-700 transition-colors"
                >
                  Unmute Clan Chat
                </button>
              </div>
            </div>
          </div>

          <div className={`${theme === 'dark' ? 'bg-white' : 'bg-gray-50'} transition-colors duration-300 rounded-lg border ${theme === 'dark' ? 'border-gray-200' : 'border-gray-700'} p-6`}>
            <h3 className={`font-bold ${theme === 'dark' ? 'text-gray-900' : 'text-gray-100'} mb-4 flex items-center gap-2`}>
              <Users className="w-5 h-5" />
              Clan Management
            </h3>
            <button
              onClick={() => handleAdminAction('remove_clan')}
              className="w-full px-4 py-2 bg-red-600 text-white rounded-lg hover:bg-red-700 transition-colors"
            >
              Remove from Clan
            </button>
          </div>

          <div className={`${theme === 'dark' ? 'bg-white' : 'bg-gray-50'} transition-colors duration-300 rounded-lg border ${theme === 'dark' ? 'border-gray-200' : 'border-gray-700'} p-6`}>
            <h3 className={`font-bold ${theme === 'dark' ? 'text-gray-900' : 'text-gray-100'} mb-4`}>Resource Adjustment</h3>
            <div className="space-y-3">
              <div className="grid grid-cols-2 gap-3">
                <input
                  type="number"
                  placeholder="Gold"
                  value={resources.gold}
                  onChange={(e) => setResources({ ...resources, gold: e.target.value })}
                  className={`px-4 py-2 border ${theme === 'dark' ? 'border-gray-300' : 'border-gray-700'} rounded-lg focus:ring-2 focus:ring-red-500 focus:border-transparent`}
                />
                <input
                  type="number"
                  placeholder="Food"
                  value={resources.food}
                  onChange={(e) => setResources({ ...resources, food: e.target.value })}
                  className={`px-4 py-2 border ${theme === 'dark' ? 'border-gray-300' : 'border-gray-700'} rounded-lg focus:ring-2 focus:ring-red-500 focus:border-transparent`}
                />
                <input
                  type="number"
                  placeholder="Wood"
                  value={resources.wood}
                  onChange={(e) => setResources({ ...resources, wood: e.target.value })}
                  className={`px-4 py-2 border ${theme === 'dark' ? 'border-gray-300' : 'border-gray-700'} rounded-lg focus:ring-2 focus:ring-red-500 focus:border-transparent`}
                />
                <input
                  type="number"
                  placeholder="Stone"
                  value={resources.stone}
                  onChange={(e) => setResources({ ...resources, stone: e.target.value })}
                  className={`px-4 py-2 border ${theme === 'dark' ? 'border-gray-300' : 'border-gray-700'} rounded-lg focus:ring-2 focus:ring-red-500 focus:border-transparent`}
                />
              </div>
              <button
                onClick={handleAdjustResources}
                className="w-full px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 transition-colors"
              >
                Adjust Resources
              </button>
            </div>
          </div>

          <div className={`${theme === 'dark' ? 'bg-white' : 'bg-gray-50'} transition-colors duration-300 rounded-lg border ${theme === 'dark' ? 'border-gray-200' : 'border-gray-700'} p-6`}>
            <h3 className={`font-bold ${theme === 'dark' ? 'text-gray-900' : 'text-gray-100'} mb-4`}>Health Management</h3>
            <div className="space-y-3">
              <input
                type="number"
                placeholder="New Health Value"
                value={newHealth}
                onChange={(e) => setNewHealth(e.target.value)}
                className={`w-full px-4 py-2 border ${theme === 'dark' ? 'border-gray-300' : 'border-gray-700'} rounded-lg focus:ring-2 focus:ring-red-500 focus:border-transparent`}
              />
              <div className="grid grid-cols-2 gap-3">
                <button
                  onClick={() => {
                    setNewHealth('0');
                    setTimeout(handleSetHealth, 100);
                  }}
                  className="px-4 py-2 bg-red-600 text-white rounded-lg hover:bg-red-700 transition-colors"
                >
                  Incapacitate (0 HP)
                </button>
                <button
                  onClick={handleSetHealth}
                  className="px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 transition-colors"
                >
                  Set Health
                </button>
              </div>
            </div>
          </div>

          <div className={`${theme === 'dark' ? 'bg-white' : 'bg-gray-50'} transition-colors duration-300 rounded-lg border ${theme === 'dark' ? 'border-gray-200' : 'border-gray-700'} p-6`}>
            <h3 className={`font-bold ${theme === 'dark' ? 'text-gray-900' : 'text-gray-100'} mb-4`}>Turn Management</h3>
            <div className="space-y-3">
              <input
                type="text"
                placeholder="User ID"
                value={turnUserId}
                onChange={(e) => setTurnUserId(e.target.value)}
                className={`w-full px-4 py-2 border ${theme === 'dark' ? 'border-gray-300' : 'border-gray-700'} rounded-lg focus:ring-2 focus:ring-red-500 focus:border-transparent`}
              />
              <input
                type="number"
                placeholder="Turn Value"
                value={newTurns}
                onChange={(e) => setNewTurns(e.target.value)}
                className={`w-full px-4 py-2 border ${theme === 'dark' ? 'border-gray-300' : 'border-gray-700'} rounded-lg focus:ring-2 focus:ring-red-500 focus:border-transparent`}
                min="0"
                max="90"
              />
              <button
                onClick={handleAdjustTurns}
                className="w-full px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 transition-colors"
              >
                Set Turns
              </button>
            </div>
          </div>
        </div>
      )}

      {activeTab === 'rules' && (
        <div className="space-y-6">
          <h2 className={`text-xl font-bold ${theme === 'dark' ? 'text-gray-900' : 'text-gray-100'}`}>Manage Game Rules</h2>

          {actionResult && (
            <div className={`p-4 rounded-lg ${
              actionResult.includes('Error') || actionResult.includes('Failed')
                ? 'bg-red-50 text-red-900 border border-red-200'
                : 'bg-green-50 text-green-900 border border-green-200'
            }`}>
              {actionResult}
            </div>
          )}

          {loading ? (
            <div className={`text-center py-8 ${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'}`}>Loading rules...</div>
          ) : (
            <div className={`${theme === 'dark' ? 'bg-white' : 'bg-gray-50'} transition-colors duration-300 rounded-lg border ${theme === 'dark' ? 'border-gray-200' : 'border-gray-700'} p-6`}>
              <div className="mb-4">
                <label className={`block text-sm font-medium ${theme === 'dark' ? 'text-gray-700' : 'text-gray-800'} mb-2`}>
                  Rules Content
                </label>
                <p className={`text-xs ${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'} mb-3`}>
                  Edit the game rules below. When you save, all players will need to re-accept the rules to continue playing.
                </p>
                <textarea
                  value={rulesContent}
                  onChange={(e) => setRulesContent(e.target.value)}
                  rows={20}
                  className={`w-full px-4 py-3 border ${theme === 'dark' ? 'border-gray-300' : 'border-gray-700'} rounded-lg focus:ring-2 focus:ring-red-500 focus:border-transparent font-mono text-sm`}
                  placeholder="Enter game rules here..."
                />
              </div>

              {rulesUpdatedAt && (
                <div className={`mb-4 text-xs ${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'}`}>
                  Last updated: {new Date(rulesUpdatedAt).toLocaleString()}
                </div>
              )}

              <button
                onClick={handleUpdateRules}
                className="w-full px-6 py-3 bg-red-600 text-white font-medium rounded-lg hover:bg-red-700 transition-colors"
              >
                Update Rules
              </button>

              <div className="mt-4 p-3 bg-yellow-50 border border-yellow-200 rounded-lg">
                <p className="text-xs text-yellow-800">
                  <strong>Warning:</strong> Updating rules will require all players to re-accept before they can continue playing.
                </p>
              </div>
            </div>
          )}
        </div>
      )}

      {activeTab === 'donors' && (
        <div className="space-y-6">
          <h2 className={`text-xl font-bold ${theme === 'dark' ? 'text-gray-900' : 'text-gray-100'}`}>Donor Management</h2>

          <div className={`${theme === 'dark' ? 'bg-white' : 'bg-gray-50'} transition-colors duration-300 rounded-lg border ${theme === 'dark' ? 'border-gray-200' : 'border-gray-700'} p-6`}>
            <h3 className={`font-bold ${theme === 'dark' ? 'text-gray-900' : 'text-gray-100'} mb-4`}>Donation Information</h3>
            <div className="space-y-4">
              <div className="bg-blue-50 border border-blue-200 rounded-lg p-4">
                <p className="text-sm font-medium text-blue-900 mb-2">Bitcoin Address:</p>
                <code className="block bg-blue-100 p-3 rounded text-xs font-mono text-blue-900 break-all">
                  bc1qjr8uqx3jfu2lpj0x69jp8rsvuw04zvdau6epf5
                </code>
                <p className="text-xs text-blue-800 mt-2">
                  All donations should be sent to this Bitcoin address.
                </p>
              </div>

              <div className="space-y-2">
                <h4 className={`font-medium ${theme === 'dark' ? 'text-gray-900' : 'text-gray-100'}`}>Donor Tiers:</h4>
                <div className="grid gap-2">
                  <div className="flex items-center gap-3 p-3 bg-green-50 border border-green-200 rounded">
                    <div className="w-4 h-4 rounded-full bg-green-500"></div>
                    <span className={`text-sm font-medium ${theme === 'dark' ? 'text-gray-900' : 'text-gray-100'}`}>Green Donor - $5+</span>
                  </div>
                  <div className="flex items-center gap-3 p-3 bg-orange-50 border border-orange-200 rounded">
                    <div className="w-4 h-4 rounded-full bg-orange-500"></div>
                    <span className={`text-sm font-medium ${theme === 'dark' ? 'text-gray-900' : 'text-gray-100'}`}>Orange Donor - $25+</span>
                  </div>
                  <div className="flex items-center gap-3 p-3 bg-red-50 border border-red-200 rounded">
                    <div className="w-4 h-4 rounded-full bg-red-500"></div>
                    <span className={`text-sm font-medium ${theme === 'dark' ? 'text-gray-900' : 'text-gray-100'}`}>Red Donor - $50+</span>
                  </div>
                  <div className="flex items-center gap-3 p-3 bg-purple-50 border border-purple-200 rounded">
                    <div className="w-4 h-4 rounded-full bg-purple-500"></div>
                    <span className={`text-sm font-medium ${theme === 'dark' ? 'text-gray-900' : 'text-gray-100'}`}>Purple Donor - $100+</span>
                  </div>
                </div>
              </div>
            </div>
          </div>

          {actionResult && (
            <div className={`p-4 rounded-lg ${
              actionResult.includes('Error') || actionResult.includes('Failed')
                ? 'bg-red-50 text-red-900 border border-red-200'
                : 'bg-green-50 text-green-900 border border-green-200'
            }`}>
              {actionResult}
            </div>
          )}

          <div className={`${theme === 'dark' ? 'bg-white' : 'bg-gray-50'} transition-colors duration-300 rounded-lg border ${theme === 'dark' ? 'border-gray-200' : 'border-gray-700'} p-6`}>
            <h3 className={`font-bold ${theme === 'dark' ? 'text-gray-900' : 'text-gray-100'} mb-4 flex items-center gap-2`}>
              <Award className="w-5 h-5" />
              Set Donor Status
            </h3>
            <div className="space-y-3">
              <input
                type="text"
                placeholder="User ID"
                value={donorUserId}
                onChange={(e) => setDonorUserId(e.target.value)}
                className={`w-full px-4 py-2 border ${theme === 'dark' ? 'border-gray-300' : 'border-gray-700'} rounded-lg focus:ring-2 focus:ring-red-500 focus:border-transparent`}
              />
              <select
                value={donorTier}
                onChange={(e) => setDonorTier(e.target.value as 'NONE' | 'GREEN' | 'ORANGE' | 'RED' | 'PURPLE')}
                className={`w-full px-4 py-2 border ${theme === 'dark' ? 'border-gray-300' : 'border-gray-700'} rounded-lg focus:ring-2 focus:ring-red-500 focus:border-transparent`}
              >
                <option value="NONE">Remove Donor Status</option>
                <option value="GREEN">Green ($5+)</option>
                <option value="ORANGE">Orange ($25+)</option>
                <option value="RED">Red ($50+)</option>
                <option value="PURPLE">Purple ($100+)</option>
              </select>
              <button
                onClick={handleSetDonorStatus}
                className="w-full px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 transition-colors"
              >
                Set Donor Tier
              </button>
            </div>
          </div>
        </div>
      )}

      {activeTab === 'news' && (
        <div className="space-y-6">
          <h2 className={`text-xl font-bold ${theme === 'dark' ? 'text-gray-900' : 'text-gray-100'}`}>News Management</h2>

          {actionResult && (
            <div className={`p-4 rounded-lg ${
              actionResult.includes('Error') || actionResult.includes('Failed')
                ? 'bg-red-50 text-red-900 border border-red-200'
                : 'bg-green-50 text-green-900 border border-green-200'
            }`}>
              {actionResult}
            </div>
          )}

          <div className={`${theme === 'dark' ? 'bg-white' : 'bg-gray-50'} transition-colors duration-300 rounded-lg border ${theme === 'dark' ? 'border-gray-200' : 'border-gray-700'} p-6`}>
            <h3 className={`font-bold ${theme === 'dark' ? 'text-gray-900' : 'text-gray-100'} mb-4 flex items-center gap-2`}>
              <Newspaper className="w-5 h-5" />
              Create News Post
            </h3>
            <div className="space-y-3">
              <div>
                <label className="block text-sm font-medium text-gray-700 mb-1">
                  Title
                </label>
                <input
                  type="text"
                  placeholder="News headline (max 200 characters)"
                  value={newsTitle}
                  onChange={(e) => setNewsTitle(e.target.value)}
                  maxLength={200}
                  className={`w-full px-4 py-2 border ${theme === 'dark' ? 'border-gray-300' : 'border-gray-700'} rounded-lg focus:ring-2 focus:ring-red-500 focus:border-transparent`}
                />
                <p className="text-xs text-gray-500 mt-1">{newsTitle.length}/200 characters</p>
              </div>

              <div>
                <label className="block text-sm font-medium text-gray-700 mb-1">
                  Content
                </label>
                <textarea
                  placeholder="News content (max 2000 characters)"
                  value={newsContent}
                  onChange={(e) => setNewsContent(e.target.value)}
                  maxLength={2000}
                  rows={8}
                  className={`w-full px-4 py-2 border ${theme === 'dark' ? 'border-gray-300' : 'border-gray-700'} rounded-lg focus:ring-2 focus:ring-red-500 focus:border-transparent`}
                />
                <p className="text-xs text-gray-500 mt-1">{newsContent.length}/2000 characters</p>
              </div>

              <div className="flex items-center gap-2">
                <input
                  type="checkbox"
                  id="pinNews"
                  checked={newsPinned}
                  onChange={(e) => setNewsPinned(e.target.checked)}
                  className="w-4 h-4 text-red-600 border-gray-300 rounded focus:ring-red-500"
                />
                <label htmlFor="pinNews" className="text-sm text-gray-700">
                  Pin to top
                </label>
              </div>

              <button
                onClick={handleCreateNews}
                className="w-full px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 transition-colors font-medium"
              >
                Publish News Post
              </button>
            </div>
          </div>

          <div className={`${theme === 'dark' ? 'bg-white' : 'bg-gray-50'} transition-colors duration-300 rounded-lg border ${theme === 'dark' ? 'border-gray-200' : 'border-gray-700'} p-6`}>
            <h3 className={`font-bold ${theme === 'dark' ? 'text-gray-900' : 'text-gray-100'} mb-4`}>Recent News Posts</h3>
            {loading ? (
              <div className={`text-center py-8 ${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'}`}>Loading news posts...</div>
            ) : newsPosts.length === 0 ? (
              <div className={`text-center py-8 ${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'}`}>No news posts yet</div>
            ) : (
              <div className="space-y-4">
                {newsPosts.map((post) => {
                  const isExpanded = expandedNewsIds.has(post.id);
                  return (
                    <div key={post.id} className="border border-gray-200 rounded-lg overflow-hidden">
                      <div className="p-4 hover:bg-gray-50">
                        <div className="flex justify-between items-start gap-3">
                          <button
                            onClick={() => toggleNewsExpanded(post.id)}
                            className="flex-1 text-left"
                          >
                            <div className="flex items-center gap-2 mb-1">
                              <h4 className="font-bold text-gray-900">{post.title}</h4>
                              {post.is_pinned && (
                                <span className="px-2 py-1 bg-yellow-100 text-yellow-800 text-xs font-medium rounded">
                                  PINNED
                                </span>
                              )}
                            </div>
                            <p className="text-xs text-gray-500">
                              By {post.created_by_username} • {formatDate(post.created_at)}
                            </p>
                          </button>
                          <div className="flex items-center gap-2">
                            <button
                              onClick={() => toggleNewsExpanded(post.id)}
                              className="p-1 text-gray-500 hover:text-gray-700 transition-colors"
                            >
                              {isExpanded ? (
                                <ChevronUp className="w-5 h-5" />
                              ) : (
                                <ChevronDown className="w-5 h-5" />
                              )}
                            </button>
                            <button
                              onClick={() => handleDeleteNews(post.id)}
                              className="px-3 py-1 bg-red-100 text-red-700 hover:bg-red-200 rounded text-sm font-medium transition-colors"
                            >
                              Delete
                            </button>
                          </div>
                        </div>
                      </div>
                      {isExpanded && (
                        <div className="px-4 pb-4 border-t border-gray-200 bg-gray-50">
                          <p className="text-gray-700 text-sm whitespace-pre-wrap pt-3">{post.content}</p>
                        </div>
                      )}
                    </div>
                  );
                })}
              </div>
            )}
          </div>
        </div>
      )}

      {activeTab === 'transfers' && (
        <div className="space-y-4">
          <h2 className={`text-xl font-bold ${theme === 'dark' ? 'text-gray-900' : 'text-gray-100'}`}>Gold Transfer Logs</h2>
          <p className="text-sm text-gray-600">
            Monitor all gold transfers between players. Each transfer includes a 3% fee (minimum 3 gold) deducted from the sender.
          </p>
          {loading ? (
            <div className={`text-center py-8 ${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'}`}>Loading transfers...</div>
          ) : transfers.length === 0 ? (
            <div className={`${theme === 'dark' ? 'bg-white' : 'bg-gray-50'} transition-colors duration-300 rounded-lg border ${theme === 'dark' ? 'border-gray-200' : 'border-gray-700'} p-8 text-center ${theme === 'dark' ? 'text-gray-600' : 'text-gray-700'}`}>
              No transfers found
            </div>
          ) : (
            <div className={`${theme === 'dark' ? 'bg-white' : 'bg-gray-50'} transition-colors duration-300 rounded-lg border ${theme === 'dark' ? 'border-gray-200 divide-gray-200' : 'border-gray-700 divide-gray-700'} divide-y`}>
              {transfers.map((transfer) => (
                <div key={transfer.id} className="p-4 hover:bg-gray-50">
                  <div className="flex flex-col md:flex-row md:items-center md:justify-between gap-3">
                    <div className="flex-1">
                      <div className="flex items-center gap-2 flex-wrap mb-2">
                        <span className={`font-medium ${theme === 'dark' ? 'text-gray-900' : 'text-gray-100'}`}>
                          {transfer.from_player.username}
                        </span>
                        <span className="text-xs text-gray-500 font-mono">
                          ({transfer.from_player.player_id})
                        </span>
                        <ArrowRightLeft className="w-4 h-4 text-gray-400" />
                        <span className={`font-medium ${theme === 'dark' ? 'text-gray-900' : 'text-gray-100'}`}>
                          {transfer.to_player.username}
                        </span>
                        <span className="text-xs text-gray-500 font-mono">
                          ({transfer.to_player.player_id})
                        </span>
                      </div>
                      <div className="grid grid-cols-2 md:grid-cols-4 gap-2 text-sm">
                        <div>
                          <span className="text-gray-600">Amount:</span>
                          <span className="ml-1 font-medium text-gray-900">{transfer.amount} gold</span>
                        </div>
                        <div>
                          <span className="text-gray-600">Fee:</span>
                          <span className="ml-1 font-medium text-red-600">-{transfer.fee} gold</span>
                        </div>
                        <div>
                          <span className="text-gray-600">Received:</span>
                          <span className="ml-1 font-medium text-green-600">{transfer.net_amount} gold</span>
                        </div>
                        <div>
                          <span className="text-gray-600">Date:</span>
                          <span className="ml-1 text-gray-700">{formatDate(transfer.created_at)}</span>
                        </div>
                      </div>
                      <div className="mt-2 text-xs text-gray-500">
                        <span>Sender balance after: {transfer.from_balance_after}</span>
                        <span className="mx-2">•</span>
                        <span>Recipient balance after: {transfer.to_balance_after}</span>
                      </div>
                    </div>
                  </div>
                </div>
              ))}
            </div>
          )}
        </div>
      )}
    </div>
  );
}
