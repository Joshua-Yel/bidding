CREATE OR REPLACE FUNCTION public.get_public_auction(p_auction_id uuid)
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
  SELECT jsonb_build_object(
    'id', a.id,
    'listing_id', a.listing_id,
    'status', a.status,
    'current_price_minor', a.current_price_minor,
    'bid_count', a.bid_count,
    'bidder_count', a.bidder_count,
    'starts_at', a.starts_at,
    'ends_at', a.ends_at,
    'reserve_met', a.reserve_met_at IS NOT NULL,
    'version', a.version
  )
  FROM public.auctions AS a
  JOIN public.listings AS l ON l.id = a.listing_id
  WHERE a.id = p_auction_id
    AND l.status IN ('ACTIVE', 'SCHEDULED', 'ENDED', 'SOLD', 'UNSOLD');
$function$;
