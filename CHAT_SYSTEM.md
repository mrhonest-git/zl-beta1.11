# Messaging System Documentation

## Overview

The messaging system provides real-time direct messages (DMs) between players and clan chat functionality. It's designed with an early-2000s browser RPG aesthetic, keeping text-first and fast.

## Features

### Channels

1. **Direct Messages (DMs)**: Private one-on-one conversations between players
2. **Clan Chat**: Private channel for clan members only

### Online Presence

- **"Who's Online" tracking**: Shows which players are currently active
- Players are considered online if they've been active within the last 10 minutes
- Presence updates automatically every minute
- Online status displayed on Dashboard with live count
- Online players shown in Chat page sidebar for easy messaging

### Message Features

- **Last 50 messages** loaded on initial view, newest at bottom
- **"Load Older" button** for pagination to view message history
- **Message display** shows:
  - Timestamp (HH:MM format)
  - Username
  - Message text
- **Conversation list**: Shows recent DM conversations with last message preview

### Security & Moderation

- **Rate limiting**: Maximum 1 message per 3 seconds per user (server-enforced)
- **Text constraints**:
  - Maximum 240 characters
  - HTML stripped/escaped automatically
  - Empty messages blocked
  - Whitespace normalized
- **Blocked terms**: Server-side filtering of inappropriate content
- **Message deletion**:
  - Authors can delete their own messages within 5 minutes
  - Clan Leaders/Officers can delete messages in their clan chat
- **Client-side mute**: Users can mute specific players (stored in localStorage)

## Technical Implementation

### Database Schema

**chat_messages**
- `id` (uuid, primary key)
- `created_at` (timestamptz) - Message timestamp
- `user_id` (uuid) - Message author
- `username` (text) - Snapshot of sender name
- `recipient_id` (uuid, nullable) - For DM messages
- `recipient_username` (text, nullable) - Snapshot of recipient name
- `clan_name` (text, nullable) - Snapshot of clan name
- `channel_type` (text) - 'DM' or 'CLAN'
- `clan_id` (uuid, nullable) - For CLAN messages
- `message` (text) - Message content
- `is_deleted` (boolean) - Soft delete flag
- `deleted_by` (uuid, nullable) - Who deleted the message

**player_presence**
- `player_id` (uuid, primary key)
- `last_activity` (timestamptz) - Last activity timestamp
- Players are online if `now() - last_activity < 10 minutes`

**chat_blocked_terms**
- `id` (serial, primary key)
- `term` (text, unique) - Blocked word/phrase
- `created_at` (timestamptz)

### RPC Functions

All chat operations are server-authoritative via RPC functions:

1. **post_chat_message(user_id, channel_type, clan_id, message, recipient_id)**
   - Validates authentication
   - Enforces length limit (≤240 chars)
   - Strips/escapes HTML
   - Checks rate limit (1 msg / 3s)
   - Verifies clan membership for CLAN channel
   - Verifies recipient exists for DM channel
   - Checks for blocked terms
   - Inserts message and returns result

2. **fetch_chat_messages(user_id, channel_type, clan_id, before_timestamp, limit, other_user_id)**
   - Returns messages ordered by created_at (ascending)
   - Supports pagination via before_timestamp
   - For DMs: fetches conversation between two specific users
   - For CLAN: verifies clan membership
   - Maximum 100 messages per request

3. **get_dm_conversations(user_id)**
   - Returns list of users you've messaged with
   - Shows last message and timestamp for each conversation
   - Ordered by most recent activity

4. **delete_chat_message(user_id, message_id)**
   - Verifies deletion permissions
   - Performs soft delete (sets is_deleted=true, message='[deleted]')
   - Records who deleted the message

5. **update_player_presence(player_id)**
   - Updates last_activity timestamp for player
   - Called automatically on page load and every minute
   - Upserts presence record

6. **get_online_players()**
   - Returns all players online within last 10 minutes
   - Includes username, faction, clan name, last activity
   - Ordered by most recent activity

### RLS Policies

- **DMs**: Users can only SELECT messages they sent or received
- **Clan chat**: Only clan members can SELECT their clan's messages
- **Player presence**: All authenticated users can SELECT
- **No direct writes**: All INSERT/UPDATE/DELETE operations must go through RPCs

## Real-time Updates

The system uses **Supabase Realtime subscriptions** for live updates:

- **Chat page**: Subscribes to INSERT events for active DM or clan conversation
- **Dashboard**: Updates online player count every 30 seconds
- Messages appear instantly without page refresh
- Presence updates occur automatically in background

## UI Components

### Chat Page (`/chat`)

Full-featured messaging interface with:
- **Left sidebar**:
  - Tab navigation (DMs / Clan)
  - "Online Now" section showing currently active players
  - "Recent Chats" section showing DM conversation history
- **Right panel**:
  - Message list (scrollable, newest at bottom)
  - Input box with character counter
  - Send button with rate limit indicator
  - "Load Older" pagination button
  - Per-message delete buttons (when authorized)

### Dashboard Preview

Compact "Who's Online" panel showing:
- Live count of online players
- List of online users with:
  - Username
  - Faction
  - Clan name (if applicable)
  - Green online indicator dot
- Click any user to navigate to Chat page
- Updates every 30 seconds

## Usage

### Sending a Direct Message

1. Navigate to Chat page
2. Click on a user from "Online Now" or "Recent Chats"
3. Type message (max 240 characters)
4. Click Send or press Enter
5. Wait 3 seconds before next message

### Viewing Who's Online

1. Check Dashboard's "Who's Online" panel
2. See live count and list of active players
3. Click "[Message]" or any player to start chatting

### Loading Older Messages

1. Open a conversation
2. Click "Load Older" button at top
3. Previous 50 messages load above current messages

### Deleting a Message

**Own messages** (within 5 minutes):
1. Hover over your message
2. Click trash icon
3. Confirm deletion

**Clan messages** (Leaders/Officers):
1. Hover over any clan message
2. Click trash icon
3. Confirm deletion

## Presence System

### How It Works

- Player presence recorded on Dashboard/Chat page load
- Updates automatically every 60 seconds
- Players are "online" if active within last 10 minutes
- Presence expires automatically after 10 minutes of inactivity

### Online Status

- Dashboard shows total online count
- Chat page shows online players in sidebar
- Green dot indicator for online users
- Updates refresh every 30 seconds on Dashboard

## Development Notes

- Messages use monospace font for classic RPG feel
- All timestamps in user's local timezone
- Clan names shown as tags (e.g., `<ClanName>`)
- Soft deletes preserve message history
- Rate limiting prevents spam
- Blocked terms list is expandable via database
- Presence system uses lightweight timestamp tracking

## Performance Considerations

- Online player queries optimized with indexes
- Presence updates batched (60-second intervals)
- DM queries indexed by user pairs
- Realtime subscriptions filtered at database level
- Pagination prevents loading excessive messages

## Future Enhancements

Potential improvements:
- Unread message indicators
- Typing indicators
- Message reactions or emotes
- Notification system for new messages
- Search within conversations
- Block user functionality
- Report abuse functionality
