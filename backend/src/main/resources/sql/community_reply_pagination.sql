-- Run on PostgreSQL before starting the updated application.
-- Pause application writes while backfilling existing rows.
BEGIN;
ALTER TABLE comments ADD COLUMN IF NOT EXISTS root_comment_id bigint;
ALTER TABLE comments ADD COLUMN IF NOT EXISTS reply_depth integer;

WITH RECURSIVE thread AS (
    SELECT id, post_id, id AS root_id, 0 AS depth
    FROM comments
    WHERE parent_comment_id IS NULL
    UNION ALL
    SELECT child.id, child.post_id, parent.root_id, parent.depth + 1
    FROM comments child
    JOIN thread parent
      ON child.parent_comment_id = parent.id AND child.post_id = parent.post_id
)
UPDATE comments c
SET root_comment_id = t.root_id, reply_depth = t.depth
FROM thread t
WHERE c.id = t.id AND t.depth > 0
  AND (c.root_comment_id IS DISTINCT FROM t.root_id OR c.reply_depth IS DISTINCT FROM t.depth);

DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM comments
        WHERE parent_comment_id IS NOT NULL AND (root_comment_id IS NULL OR reply_depth IS NULL)
    ) THEN
        RAISE EXCEPTION 'Unresolvable comment hierarchy: check cycles and cross-post parents';
    END IF;
END $$;

CREATE INDEX IF NOT EXISTS idx_comments_visible_reply_page
    ON comments (post_id, root_comment_id, id)
    WHERE status IN ('ACTIVE', 'BLINDED');
ANALYZE comments;
COMMIT;
