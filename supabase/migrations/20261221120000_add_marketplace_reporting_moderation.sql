-- User reporting and administrator moderation workflow.
ALTER TABLE public.reports
  ADD COLUMN IF NOT EXISTS reviewer_id uuid REFERENCES public.profiles(id),
  ADD COLUMN IF NOT EXISTS resolution_note text,
  ADD COLUMN IF NOT EXISTS reviewed_at timestamptz,
  ADD COLUMN IF NOT EXISTS updated_at timestamptz NOT NULL DEFAULT now();

ALTER TABLE public.reports
  ADD CONSTRAINT reports_reason_allowed
  CHECK (reason IN (
    'PROHIBITED_ITEM',
    'COUNTERFEIT',
    'MISLEADING',
    'SUSPECTED_SCAM',
    'HARASSMENT',
    'SPAM',
    'IMPERSONATION',
    'OTHER'
  ));

ALTER TABLE public.reports
  ADD CONSTRAINT reports_resolution_note_length
  CHECK (resolution_note IS NULL OR char_length(resolution_note) <= 2000);

CREATE INDEX reports_status_created_idx
  ON public.reports(status, created_at DESC);
CREATE INDEX reports_target_idx
  ON public.reports(target_type, target_id, created_at DESC);
CREATE UNIQUE INDEX reports_one_open_per_reporter_target_idx
  ON public.reports(reporter_id, target_type, target_id)
  WHERE status IN ('OPEN', 'REVIEWING');

DROP POLICY IF EXISTS "Users submit reports" ON public.reports;
DROP POLICY IF EXISTS "Admins read reports" ON public.reports;
CREATE POLICY "Admins read reports"
  ON public.reports FOR SELECT TO authenticated
  USING (coalesce((select auth.jwt()->'app_metadata'->>'role'), '') = 'admin');

REVOKE ALL PRIVILEGES ON TABLE public.reports FROM anon, authenticated;
GRANT SELECT ON TABLE public.reports TO authenticated;

CREATE OR REPLACE FUNCTION public.submit_marketplace_report(
  p_target_type text,
  p_target_id uuid,
  p_reason text,
  p_details text DEFAULT NULL
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_reporter uuid := auth.uid();
  v_report_id uuid;
  v_details text := nullif(trim(coalesce(p_details, '')), '');
BEGIN
  IF v_reporter IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = v_reporter AND account_status = 'ACTIVE'
  ) THEN
    RAISE EXCEPTION 'Your account is not eligible to submit reports';
  END IF;

  IF p_target_type NOT IN ('USER', 'LISTING', 'MESSAGE', 'QUESTION') THEN
    RAISE EXCEPTION 'Unsupported report target';
  END IF;

  IF p_reason NOT IN (
    'PROHIBITED_ITEM', 'COUNTERFEIT', 'MISLEADING', 'SUSPECTED_SCAM',
    'HARASSMENT', 'SPAM', 'IMPERSONATION', 'OTHER'
  ) THEN
    RAISE EXCEPTION 'Select a valid report reason';
  END IF;

  IF p_target_id IS NULL THEN
    RAISE EXCEPTION 'Report target is required';
  END IF;

  IF v_details IS NOT NULL AND char_length(v_details) > 2000 THEN
    RAISE EXCEPTION 'Additional details must be 2000 characters or fewer';
  END IF;

  IF p_target_type = 'USER' THEN
    IF p_target_id = v_reporter THEN
      RAISE EXCEPTION 'You cannot report your own account';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM public.profiles WHERE id = p_target_id) THEN
      RAISE EXCEPTION 'Reported user was not found';
    END IF;
  ELSIF p_target_type = 'LISTING' THEN
    IF NOT EXISTS (
      SELECT 1 FROM public.listings
      WHERE id = p_target_id AND seller_id <> v_reporter
    ) THEN
      RAISE EXCEPTION 'Reported listing was not found or cannot be reported';
    END IF;
  ELSIF p_target_type = 'MESSAGE' THEN
    IF NOT EXISTS (
      SELECT 1
      FROM public.messages m
      JOIN public.conversation_members cm
        ON cm.conversation_id = m.conversation_id
      WHERE m.id = p_target_id
        AND cm.user_id = v_reporter
        AND m.sender_id <> v_reporter
    ) THEN
      RAISE EXCEPTION 'Reported message was not found or cannot be reported';
    END IF;
  ELSIF p_target_type = 'QUESTION' THEN
    IF NOT EXISTS (
      SELECT 1
      FROM public.listing_questions q
      JOIN public.listings l ON l.id = q.listing_id
      WHERE q.id = p_target_id
        AND q.is_hidden = false
        AND q.author_id <> v_reporter
        AND l.seller_id <> v_reporter
    ) THEN
      RAISE EXCEPTION 'Reported question was not found or cannot be reported';
    END IF;
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.reports
    WHERE reporter_id = v_reporter
      AND target_type = p_target_type
      AND target_id = p_target_id
      AND status IN ('OPEN', 'REVIEWING')
  ) THEN
    RAISE EXCEPTION 'You already have an open report for this item';
  END IF;

  INSERT INTO public.reports(reporter_id, target_type, target_id, reason, details)
  VALUES (v_reporter, p_target_type, p_target_id, p_reason, v_details)
  RETURNING id INTO v_report_id;

  RETURN v_report_id;
END;
$$;

REVOKE ALL ON FUNCTION public.submit_marketplace_report(text, uuid, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.submit_marketplace_report(text, uuid, text, text) TO authenticated;

CREATE OR REPLACE FUNCTION public.admin_review_report(
  p_report_id uuid,
  p_status text,
  p_resolution_note text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_admin uuid := auth.uid();
  v_report public.reports%rowtype;
  v_note text := nullif(trim(coalesce(p_resolution_note, '')), '');
BEGIN
  IF v_admin IS NULL OR coalesce(auth.jwt()->'app_metadata'->>'role', '') <> 'admin' THEN
    RAISE EXCEPTION 'Administrator access required';
  END IF;

  IF p_status NOT IN ('REVIEWING', 'ACTIONED', 'DISMISSED') THEN
    RAISE EXCEPTION 'Invalid report status';
  END IF;

  IF v_note IS NOT NULL AND char_length(v_note) > 2000 THEN
    RAISE EXCEPTION 'Resolution note must be 2000 characters or fewer';
  END IF;

  IF p_status IN ('ACTIONED', 'DISMISSED') AND v_note IS NULL THEN
    RAISE EXCEPTION 'Add a resolution note before closing this report';
  END IF;

  SELECT * INTO v_report
  FROM public.reports
  WHERE id = p_report_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Report not found';
  END IF;

  IF v_report.status IN ('ACTIONED', 'DISMISSED') THEN
    RAISE EXCEPTION 'This report has already been closed';
  END IF;

  UPDATE public.reports
  SET status = p_status,
      reviewer_id = v_admin,
      resolution_note = coalesce(v_note, resolution_note),
      reviewed_at = CASE WHEN p_status IN ('ACTIONED', 'DISMISSED') THEN clock_timestamp() ELSE reviewed_at END,
      updated_at = clock_timestamp()
  WHERE id = p_report_id;

  INSERT INTO public.audit_logs(actor_id, action, entity_type, entity_id, metadata)
  VALUES (
    v_admin,
    'REPORT_' || p_status,
    'REPORT',
    p_report_id,
    jsonb_build_object(
      'target_type', v_report.target_type,
      'target_id', v_report.target_id,
      'reason', v_report.reason,
      'resolution_note', v_note
    )
  );

  RETURN jsonb_build_object('success', true, 'status', p_status);
END;
$$;

REVOKE ALL ON FUNCTION public.admin_review_report(uuid, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_review_report(uuid, text, text) TO authenticated;
