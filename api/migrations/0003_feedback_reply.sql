-- Your reply to a feedback message. The app that sent it shows the reply in FeedbackView, and marks it new:
--   UPDATE feedback SET reply = 'Thanks, fixed in 1.5' WHERE id = 42;
ALTER TABLE feedback ADD COLUMN reply TEXT;
ALTER TABLE feedback ADD COLUMN replied_at TEXT;

-- an edited reply counts as new again
CREATE TRIGGER feedback_replied AFTER UPDATE OF reply ON feedback WHEN NEW.reply IS NOT NULL
BEGIN
  UPDATE feedback SET replied_at = CURRENT_TIMESTAMP WHERE id = NEW.id;
END;
