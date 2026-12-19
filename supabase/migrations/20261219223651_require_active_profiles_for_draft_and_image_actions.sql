DO $migration$
DECLARE
  v_def text;
  v_new text;
BEGIN
  v_def := pg_get_functiondef('public.attach_listing_image(uuid,text,text,integer)'::regprocedure);
  v_new := replace(v_def,
    'if v_user is null then raise exception ''Authentication required''; end if;',
    'if v_user is null then raise exception ''Authentication required''; end if;
 if not exists(select 1 from public.profiles where id=v_user and account_status = ''ACTIVE'') then raise exception ''Your account cannot upload listing images''; end if;');
  IF v_new = v_def THEN RAISE EXCEPTION 'Expected attach_listing_image auth guard was not found'; END IF;
  EXECUTE v_new;

  v_def := pg_get_functiondef('public.save_listing_draft(jsonb,jsonb)'::regprocedure);
  v_new := replace(v_def,
    'if v_user is null then raise exception ''Authentication required''; end if;',
    'if v_user is null then raise exception ''Authentication required''; end if;
 if not exists(select 1 from public.profiles where id=v_user and account_status = ''ACTIVE'') then raise exception ''Your account cannot save listing drafts''; end if;');
  IF v_new = v_def THEN RAISE EXCEPTION 'Expected save_listing_draft auth guard was not found'; END IF;
  EXECUTE v_new;
END
$migration$;
