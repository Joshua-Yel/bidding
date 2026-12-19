DO $migration$
DECLARE
  v_def text;
  v_new text;
BEGIN
  v_def := pg_get_functiondef('public.create_listing_with_auction(jsonb,jsonb)'::regprocedure);
  v_new := replace(v_def,
    'if exists(select 1 from public.profiles where id=v_user and account_status <> ''ACTIVE'') then raise exception ''Your account cannot create listings''; end if;',
    'if not exists(select 1 from public.profiles where id=v_user and account_status = ''ACTIVE'') then raise exception ''Your account cannot create listings''; end if;');
  IF v_new = v_def THEN RAISE EXCEPTION 'Expected create_listing_with_auction account guard was not found'; END IF;
  EXECUTE v_new;

  v_def := pg_get_functiondef('public.place_bid(uuid,bigint,uuid)'::regprocedure);
  v_new := replace(v_def,
    'if exists(select 1 from public.profiles where id=v_user and account_status <> ''ACTIVE'') then',
    'if not exists(select 1 from public.profiles where id=v_user and account_status = ''ACTIVE'') then');
  IF v_new = v_def THEN RAISE EXCEPTION 'Expected place_bid account guard was not found'; END IF;
  EXECUTE v_new;

  v_def := pg_get_functiondef('public.seller_submit_draft(uuid)'::regprocedure);
  v_new := replace(v_def,
    'if v_user is null then raise exception ''Authentication required''; end if;',
    'if v_user is null then raise exception ''Authentication required''; end if;
 if not exists(select 1 from public.profiles where id=v_user and account_status = ''ACTIVE'') then raise exception ''Your account cannot submit listings''; end if;');
  IF v_new = v_def THEN RAISE EXCEPTION 'Expected seller_submit_draft auth guard was not found'; END IF;
  EXECUTE v_new;

  v_def := pg_get_functiondef('public.seller_duplicate_listing(uuid)'::regprocedure);
  v_new := replace(v_def,
    'select * into v_old',
    'if v_user is null then raise exception ''Authentication required''; end if;
 if not exists(select 1 from public.profiles where id=v_user and account_status = ''ACTIVE'') then raise exception ''Your account cannot duplicate listings''; end if;
 select * into v_old');
  IF v_new = v_def THEN RAISE EXCEPTION 'Expected seller_duplicate_listing body was not found'; END IF;
  EXECUTE v_new;

  v_def := pg_get_functiondef('public.start_conversation(uuid)'::regprocedure);
  v_new := replace(v_def,
    'if v_user is null then raise exception ''Authentication required''; end if;',
    'if v_user is null then raise exception ''Authentication required''; end if;
 if not exists(select 1 from public.profiles where id=v_user and account_status = ''ACTIVE'') then raise exception ''Your account cannot start conversations''; end if;');
  IF v_new = v_def THEN RAISE EXCEPTION 'Expected start_conversation auth guard was not found'; END IF;
  EXECUTE v_new;

  v_def := pg_get_functiondef('public.answer_listing_question(uuid,text)'::regprocedure);
  v_new := replace(v_def,
    'if v_user is null then raise exception ''Authentication required''; end if;',
    'if v_user is null then raise exception ''Authentication required''; end if;
 if not exists(select 1 from public.profiles where id=v_user and account_status = ''ACTIVE'') then raise exception ''Your account cannot answer listing questions''; end if;');
  IF v_new = v_def THEN RAISE EXCEPTION 'Expected answer_listing_question auth guard was not found'; END IF;
  EXECUTE v_new;
END
$migration$;
