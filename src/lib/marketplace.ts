import { demoListings } from "@/lib/demo-data";
import { createClient } from "@/lib/supabase/server";
import type { Listing } from "@/lib/types";

type Row = Record<string, any>;

function mapRow(row: Row, client: Awaited<ReturnType<typeof createClient>>): Listing {
  const auction = Array.isArray(row.auctions) ? row.auctions[0] : row.auctions;
  const category = Array.isArray(row.categories) ? row.categories[0] : row.categories;
  const profile = Array.isArray(row.profiles) ? row.profiles[0] : row.profiles;
  const sellerProfile = Array.isArray(profile?.seller_profiles) ? profile.seller_profiles[0] : profile?.seller_profiles;
  const images = (row.listing_images ?? []).sort((a: Row,b: Row) => (a.sort_order ?? 0)-(b.sort_order ?? 0));
  const imagePath = images[0]?.storage_path;
  const image = imagePath && client ? client.storage.from("listing-images").getPublicUrl(imagePath).data.publicUrl : undefined;
  const type = row.listing_type as Listing["type"];
  const auctionType = type !== "FIXED_PRICE";
  return {
    id: row.id,
    auctionId: auction?.id,
    sellerId: row.seller_id,
    slug: row.slug,
    title: row.title,
    category: category?.name ?? "Other permitted items",
    condition: row.condition,
    type,
    image: image ?? "https://images.unsplash.com/photo-1523275335684-37898b6baf30?w=900&q=80",
    location: row.location_city,
    seller: sellerProfile?.store_name ?? profile?.display_name ?? "Marketplace seller",
    sellerVerified: ["IDENTITY","BUSINESS"].includes(sellerProfile?.verification_level),
    currentPrice: (auction ? auction?.current_price_minor : row.fixed_price_minor ?? 0) / 100,
    startingPrice: auction?.starting_price_minor ? auction.starting_price_minor/100 : undefined,
    minIncrement: auction?.min_increment_minor ? auction.min_increment_minor/100 : 100,
    buyNowPrice: auction?.buy_now_price_minor ? auction.buy_now_price_minor/100 : undefined,
    bidCount: auction?.bid_count ?? 0,
    endsAt: auction?.ends_at,
    status: auctionType ? (row.status === "SCHEDULED" ? "SCHEDULED" : "ACTIVE") : "FIXED_PRICE",
    offerEnabled: row.offer_enabled,
    description: row.description,
  };
}

export async function getListings(): Promise<Listing[]> {
  const supabase = await createClient();
  if (!supabase) return demoListings.map(item => ({...item,isDemo:true}));
  const { data, error } = await supabase
    .from("listings")
    .select("id,slug,title,description,listing_type,status,condition,location_city,fixed_price_minor,offer_enabled,categories(name),profiles!listings_seller_id_fkey(display_name,seller_profiles(store_name,verification_level)),listing_images(storage_path,sort_order),auctions(id,status,current_price_minor,starting_price_minor,min_increment_minor,buy_now_price_minor,bid_count,ends_at)")
    .in("status",["ACTIVE","SCHEDULED","ENDED","SOLD","UNSOLD"])
    .order("published_at",{ascending:false})
    .limit(48);
  if (error) throw new Error(error.message);
  return (data ?? []).map(row => mapRow(row as Row,supabase));
}

export async function getListingBySlug(slug: string): Promise<Listing | undefined> {
  const listings = await getListings();
  return listings.find(item => item.slug === slug);
}
