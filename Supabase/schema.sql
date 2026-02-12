-- Save to KB Database Schema
-- PostgreSQL + pgvector for Supabase

-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- Enable pgvector extension for semantic search
CREATE EXTENSION IF NOT EXISTS vector;

-- Create saved_items table
CREATE TABLE saved_items (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID REFERENCES auth.users NOT NULL,
  timestamp TIMESTAMPTZ DEFAULT NOW(),
  source_url TEXT,
  source_type TEXT CHECK (source_type IN ('url', 'screenshot', 'manual')) NOT NULL,
  raw_text TEXT NOT NULL,
  title TEXT NOT NULL,
  
  -- AI Analysis Fields
  five_ws TEXT,
  so_what TEXT,
  critique TEXT,
  concepts TEXT[], -- Array of concept tags
  explore_next TEXT,
  
  -- Embeddings (1536 dimensions for OpenAI ada-002)
  embedding vector(1536),
  
  -- User Fields
  user_notes TEXT,
  is_starred BOOLEAN DEFAULT FALSE,
  processing_status TEXT CHECK (processing_status IN ('pending', 'processing', 'complete', 'failed')) DEFAULT 'pending',
  
  -- Retention
  full_text_expires_at TIMESTAMPTZ,
  
  -- Timestamps
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Create indexes for performance
CREATE INDEX idx_saved_items_user_id ON saved_items(user_id);
CREATE INDEX idx_saved_items_timestamp ON saved_items(user_id, timestamp DESC);
CREATE INDEX idx_saved_items_processing_status ON saved_items(processing_status) WHERE processing_status != 'complete';
CREATE INDEX idx_saved_items_is_starred ON saved_items(user_id, is_starred) WHERE is_starred = TRUE;
CREATE INDEX idx_saved_items_concepts ON saved_items USING GIN(concepts);

-- Create index for vector similarity search using ivfflat
-- Adjust lists parameter based on your dataset size: rows/1000 for small datasets
CREATE INDEX idx_saved_items_embedding ON saved_items USING ivfflat (embedding vector_cosine_ops) WITH (lists = 100);

-- Create function for semantic search
CREATE OR REPLACE FUNCTION match_items(
  query_embedding vector(1536),
  match_user_id UUID,
  match_count int DEFAULT 20
)
RETURNS TABLE (
  id UUID,
  title TEXT,
  timestamp TIMESTAMPTZ,
  similarity float
)
LANGUAGE plpgsql
AS $$
BEGIN
  RETURN QUERY
  SELECT
    saved_items.id,
    saved_items.title,
    saved_items.timestamp,
    1 - (saved_items.embedding <=> query_embedding) as similarity
  FROM saved_items
  WHERE saved_items.user_id = match_user_id
    AND saved_items.embedding IS NOT NULL
    AND saved_items.processing_status = 'complete'
  ORDER BY saved_items.embedding <=> query_embedding
  LIMIT match_count;
END;
$$;

-- Create function to update updated_at timestamp
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Create trigger to auto-update updated_at
CREATE TRIGGER update_saved_items_updated_at
  BEFORE UPDATE ON saved_items
  FOR EACH ROW
  EXECUTE FUNCTION update_updated_at_column();

-- Row Level Security (RLS) Policies
ALTER TABLE saved_items ENABLE ROW LEVEL SECURITY;

-- Policy: Users can only see their own items
CREATE POLICY "Users can view their own items"
  ON saved_items
  FOR SELECT
  USING (auth.uid() = user_id);

-- Policy: Users can insert their own items
CREATE POLICY "Users can insert their own items"
  ON saved_items
  FOR INSERT
  WITH CHECK (auth.uid() = user_id);

-- Policy: Users can update their own items
CREATE POLICY "Users can update their own items"
  ON saved_items
  FOR UPDATE
  USING (auth.uid() = user_id);

-- Policy: Users can delete their own items
CREATE POLICY "Users can delete their own items"
  ON saved_items
  FOR DELETE
  USING (auth.uid() = user_id);

-- Create function to archive expired content (scheduled job)
CREATE OR REPLACE FUNCTION archive_expired_content()
RETURNS void
LANGUAGE plpgsql
AS $$
BEGIN
  UPDATE saved_items
  SET raw_text = ''
  WHERE full_text_expires_at < NOW()
    AND raw_text != '';
END;
$$;

-- Note: Set up a cron job in Supabase to run this daily:
-- SELECT cron.schedule('archive-expired-content', '0 2 * * *', 'SELECT archive_expired_content()');

-- Create view for analytics (optional)
CREATE OR REPLACE VIEW user_stats AS
SELECT
  user_id,
  COUNT(*) as total_items,
  COUNT(*) FILTER (WHERE is_starred) as starred_items,
  COUNT(*) FILTER (WHERE processing_status = 'complete') as processed_items,
  COUNT(*) FILTER (WHERE processing_status = 'pending') as pending_items,
  COUNT(*) FILTER (WHERE processing_status = 'failed') as failed_items,
  COUNT(*) FILTER (WHERE timestamp > NOW() - INTERVAL '7 days') as items_this_week,
  MAX(timestamp) as last_save_date
FROM saved_items
GROUP BY user_id;

-- Grant permissions for the view
GRANT SELECT ON user_stats TO authenticated;
