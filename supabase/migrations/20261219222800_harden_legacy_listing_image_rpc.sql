CREATE OR REPLACE FUNCTION public.attach_listing_image(
  p_listing_id uuid,
  p_storage_path text,
  p_alt_text text DEFAULT NULL::text
)
RETURNS uuid
LANGUAGE sql
SECURITY INVOKER
SET search_path TO 'public'
AS $function$
  SELECT public.attach_listing_image(
    p_listing_id,
    p_storage_path,
    p_alt_text,
    (
      SELECT count(*)::integer
      FROM public.listing_images
      WHERE listing_id = p_listing_id
    )
  );
$function$;
