/*
  # Create News System

  1. New Tables
    - `news_posts`
      - `id` (uuid, primary key)
      - `title` (text) - Short title for the news post
      - `content` (text) - Full content of the news post
      - `created_at` (timestamptz) - When the post was created
      - `created_by` (uuid, nullable) - Admin who created the post
      - `is_pinned` (boolean) - Whether the post should stay at the top
      - `expires_at` (timestamptz, nullable) - Optional expiration date

  2. Security
    - Enable RLS on `news_posts` table
    - Add policy for all authenticated users to read news
    - Add policy for admins to create/edit news
*/

CREATE TABLE IF NOT EXISTS news_posts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  title text NOT NULL,
  content text NOT NULL,
  created_at timestamptz DEFAULT now(),
  created_by uuid REFERENCES players(id),
  is_pinned boolean DEFAULT false,
  expires_at timestamptz,
  CHECK (length(title) > 0 AND length(title) <= 200),
  CHECK (length(content) > 0 AND length(content) <= 2000)
);

ALTER TABLE news_posts ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Anyone can read news posts"
  ON news_posts
  FOR SELECT
  TO authenticated
  USING (expires_at IS NULL OR expires_at > now());

CREATE POLICY "Admins can create news posts"
  ON news_posts
  FOR INSERT
  TO authenticated
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM players
      WHERE players.id = auth.uid()
      AND players.is_admin = true
    )
  );

CREATE POLICY "Admins can update news posts"
  ON news_posts
  FOR UPDATE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM players
      WHERE players.id = auth.uid()
      AND players.is_admin = true
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM players
      WHERE players.id = auth.uid()
      AND players.is_admin = true
    )
  );

CREATE POLICY "Admins can delete news posts"
  ON news_posts
  FOR DELETE
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM players
      WHERE players.id = auth.uid()
      AND players.is_admin = true
    )
  );

-- Create index for faster queries
CREATE INDEX IF NOT EXISTS idx_news_posts_created_at ON news_posts(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_news_posts_pinned ON news_posts(is_pinned, created_at DESC);