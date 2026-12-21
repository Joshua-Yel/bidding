import { demoListings } from "@/lib/demo-data";
import { mockListings, productPhotos } from "@/data/mockListings";
import { createClient } from "@/lib/supabase/server";
import type { Listing } from "@/lib/types";

type Row = Record<string, unknown>;
const listingSelect = "id,slug,title,description,listing_type,status,condition,location_city,seller_id,fixed_price_minor,offer_enabled,categories(name),profiles!listings_seller_id_fkey(display_name,seller_profiles(store_name,verification_level)),listing_images(storage_path,sort_order),auctions(id,status,current_price_minor,starting_price_minor,min_increment_minor,buy_now_price_minor,bid_count,starts_at,ends_at)";

function relation(value: unknown): Row | undefined {
  if (Array.isArray(value)) return value[0] as Row | undefined;
  return value !== null && typeof value === "object" ? value as Row : undefined;
}
function rows(value: unknown): Row[] { return Array.isArray(value) ? value as Row[] : []; }

function mapRow(row: Row, client: Awaited<ReturnType<typeof createClient>>): Listing {
  const auction = relation(row.auctions);
  const category = relation(row.categories);
  const profile = relation(row.profiles);
  const sellerProfile = relation(profile?.seller_profiles);
  const images = rows(row.listing_images).sort((a,b) => Number(a.sort_order??0)-Number(b.sort_order??0));
  const imagePath = typeof images[0]?.storage_path === "string" ? images[0].storage_path : undefined;
  const image = imagePath && client ? (/^https?:\\/\\//i.test(imagePath) ? imagePath : client.storage.from("listing-images").getPublicUrl(imagePath).data.publicUrl) : undefined;
  const type = row.listing_type as Listing["type"];
  const auctionType = type !== "FIXED_PRICE";
  const currentPriceMinor = auctionType ? auction?.current_price_minor : row.fixed_price_minor;
  return {
    id: String(row.id), auctionId: typeof auction?.id === "string" ? auction.id : undefined,
    sellerId: String(row.seller_id), slug: String(row.slug), title: String(row.title),
    category: String(category?.name ?? "Other permitted items"), condition: row.condition as Listing["condition"],
    type, image: image ?? productPhotos.seiko, location: String(row.location_city ?? ""),
    seller: String(sellerProfile?.store_name ?? profile?.display_name ?? "Marketplace seller"),
    sellerVerified: ["IDENTITY","BUSINESS"].includes(String(sellerProfile?.verification_level ?? "")),
    currentPrice: Number(currentPriceMinor ?? 0) / 100,
    startingPrice: auction?.starting_price_minor ? Number(auction.starting_price_minor)/100 : undefined,
    minIncrement: auction?.min_increment_minor ? Number(auction.min_increment_minor)/100 : 100,
    buyNowPrice: auction?.buy_now_price_minor ? Number(auction.buy_now_price_minor)/100 : undefined,
    bidCount: Number(auction?.bid_count ?? 0),
    startsAt: typeof auction?.starts_at === "string" ? auction.starts_at : undefined,
    endsAt: typeof auction?.ends_at === "string" ? auction.ends_at : undefined,
    status: auctionType ? (String(auction?.status ?? row.status) as Listing["status"]) : "FIXED_PRICE",
    offerEnabled: row.offer_enabled === true, description: String(row.description ?? ""),
  };
}

export async function getListings(): Promise<Listing[]> {
  const supabase = await createClient();
  if (!supabase) return demoListings.map(item => ({...item,isDemo:true}));
  const { data, error } = await supabase.from("listings").select(listingSelect)
    .in("status",["ACTIVE","SCHEDULED"]).order("published_at",{ascending:false}).limit(48);
  if (error) throw new Error(error.message);
  return (data ?? []).map(row => mapRow(row as unknown as Row,supabase));
}

export async function getListingBySlug(slug: string): Promise<Listing | undefined> {
  const supabase = await createClient();
  if (supabase) {
    const { data, error } = await supabase.from("listings").select(listingSelect)
      .eq("slug",slug).in("status",["ACTIVE","SCHEDULED","ENDED","SOLD","UNSOLD"]).maybeSingle();
    if (error) throw new Error(error.message);
    if (data) return mapRow(data as unknown as Row,supabase);
  }
  const sampleListing = mockListings.find(item => item.slug === slug);
  return sampleListing ? { ...sampleListing, isDemo: true } : undefined;
}
