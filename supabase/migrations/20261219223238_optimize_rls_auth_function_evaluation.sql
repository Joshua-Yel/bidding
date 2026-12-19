DO $migration$
DECLARE
  p record;
  v_using text;
  v_check text;
  v_sql text;
BEGIN
  FOR p IN
    SELECT schemaname, tablename, policyname, qual, with_check
    FROM pg_policies
    WHERE schemaname = 'public'
      AND (
        coalesce(qual, '') LIKE '%auth.uid()%'
        OR coalesce(with_check, '') LIKE '%auth.uid()%'
        OR coalesce(qual, '') LIKE '%auth.jwt()%'
        OR coalesce(with_check, '') LIKE '%auth.jwt()%'
        OR coalesce(qual, '') LIKE '%current_setting(%'
        OR coalesce(with_check, '') LIKE '%current_setting(%'
      )
      AND coalesce(qual, '') NOT LIKE '%( SELECT auth.uid()%'
      AND coalesce(with_check, '') NOT LIKE '%( SELECT auth.uid()%'
      AND coalesce(qual, '') NOT LIKE '%( SELECT auth.jwt()%'
      AND coalesce(with_check, '') NOT LIKE '%( SELECT auth.jwt()%'
  LOOP
    v_using := p.qual;
    v_check := p.with_check;

    IF v_using IS NOT NULL THEN
      v_using := replace(v_using, 'auth.uid()', '(select auth.uid())');
      v_using := replace(v_using, 'auth.jwt()', '(select auth.jwt())');
      v_using := regexp_replace(v_using, 'current_setting\\(([^()]*)\\)', '(select current_setting(\\1))', 'g');
    END IF;

    IF v_check IS NOT NULL THEN
      v_check := replace(v_check, 'auth.uid()', '(select auth.uid())');
      v_check := replace(v_check, 'auth.jwt()', '(select auth.jwt())');
      v_check := regexp_replace(v_check, 'current_setting\\(([^()]*)\\)', '(select current_setting(\\1))', 'g');
    END IF;

    v_sql := format('ALTER POLICY %I ON %I.%I', p.policyname, p.schemaname, p.tablename);
    IF v_using IS NOT NULL THEN
      v_sql := v_sql || format(' USING (%s)', v_using);
    END IF;
    IF v_check IS NOT NULL THEN
      v_sql := v_sql || format(' WITH CHECK (%s)', v_check);
    END IF;
    EXECUTE v_sql;
  END LOOP;
END
$migration$;
