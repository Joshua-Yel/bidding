import { categories } from "@/lib/demo-data";
import { getListings } from "@/lib/marketplace";
import { ListingCard } from "@/components/listing-card";
import Link from "next/link";

export default async function BrowsePage({ searchParams }: { searchParams: Promise<{q?:string;type?:string;category?:string}> }) {
  const params = await searchParams;
  const listings = await getListings();
  const q = (params.q || "").toLowerCase();
  const items = listings.filter(item => (!q || `${item.title} ${item.category} ${item.seller}`.toLowerCase().includes(q)) && (!params.type || (params.type === "fixed" ? item.type === "FIXED_PRICE" : item.type !== "FIXED_PRICE")) && (!params.category || item.category.toLowerCase().includes(params.category.replaceAll("-"," "))));
  return <main className="page-shell"><div className="page-heading"><span className="eyebrow">THE MARKETPLACE</span><h1>{q ? `Results for “${q}”` : "Browse all listings"}</h1><p>Find something useful, unusual, or worth bidding on.</p></div><div className="browse-layout"><aside className="filters"><h3>Refine results</h3><div className="filter-group"><label>Listing type</label><div className="filter-links"><Link href="/browse">All listings</Link><Link href="/browse?type=auction">Auctions</Link><Link href="/browse?type=fixed">Fixed price</Link></div></div><div className="filter-group"><label>Categories</label>{categories.map(c=><Link key={c.slug} href={`/browse?category=${c.slug}`} className="filter-option">{c.name}</Link>)}</div><div className="filter-group"><label>Condition</label><select defaultValue=""><option value="">Any condition</option><option>New</option><option>Like new</option><option>Used</option><option>For parts</option></select></div></aside><section><div className="browse-toolbar"><span>{items.length} listings found</span><select defaultValue="recommended" aria-label="Sort results"><option value="recommended">Recommended</option><option value="ending">Ending soon</option><option value="price">Price: low to high</option></select></div>{items.length ? <div className="browse-grid">{items.map(item=><ListingCard key={item.id} listing={item}/>)}</div> : <div className="empty-state">No listings match those filters. Try another search.</div>}</section></div></main>;
}
