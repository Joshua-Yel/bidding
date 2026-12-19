DROP POLICY IF EXISTS "Owners can read their listing images" ON public.listing_images;
DROP POLICY IF EXISTS "Public can read listing images" ON public.listing_images;
CREATE POLICY "Listing image visibility"
ON public.listing_images
FOR SELECT
TO public
USING (
  EXISTS (
    SELECT 1
    FROM public.listings AS l
    WHERE l.id = listing_images.listing_id
      AND (
        l.status IN ('ACTIVE', 'SCHEDULED', 'ENDED', 'SOLD', 'UNSOLD')
        OR l.seller_id = (SELECT auth.uid())
      )
  )
);

DROP POLICY IF EXISTS "Admins can read listings awaiting review" ON public.listings;
DROP POLICY IF EXISTS "Owners can read all own listings" ON public.listings;
DROP POLICY IF EXISTS "Public can read published listings" ON public.listings;
CREATE POLICY "Listing visibility"
ON public.listings
FOR SELECT
TO public
USING (
  status IN ('ACTIVE', 'SCHEDULED', 'ENDED', 'SOLD', 'UNSOLD')
  OR seller_id = (SELECT auth.uid())
  OR COALESCE((SELECT auth.jwt())->'app_metadata'->>'role', '') = 'admin'
);
