-- Migration: Add last_message_text column to person table
-- Run this in your Supabase SQL editor

ALTER TABLE person
ADD COLUMN IF NOT EXISTS last_message_text TEXT;

-- Add a comment to document the column
COMMENT ON COLUMN person.last_message_text IS 'The text content of the last message in the conversation thread';

