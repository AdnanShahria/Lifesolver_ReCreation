-- Performance composite indexes for Planner & Mind hot queries
CREATE INDEX IF NOT EXISTS idx_notes_user_pin_updated ON notes(user_id, is_pinned, updated_at);
CREATE INDEX IF NOT EXISTS idx_notes_user_important ON notes(user_id, is_trashed, is_archived, is_important);
CREATE INDEX IF NOT EXISTS idx_flashcards_user ON flashcards(user_id);
CREATE INDEX IF NOT EXISTS idx_flashcards_user_review ON flashcards(user_id, next_review_date);
CREATE INDEX IF NOT EXISTS idx_tasks_user_list_status ON tasks(user_id, list_id, status);
CREATE INDEX IF NOT EXISTS idx_tasks_user_pin_order ON tasks(user_id, is_pinned, order_index);
