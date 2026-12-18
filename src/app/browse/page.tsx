import { categories } from "@/lib/demo-data";
import { getListings } from "@/lib/marketplace";
import { ListingCard } from "@/components/listing-card";
import Link from "next/link";

export default async function BrowsePage({ searchParams }: { searchParams: Promise<{q?:string;type?:string;category?:string;condition?:string;sort?:string}> }) {
  const params = await searchParams;
  const listings = await getListings();
  const q = (params.q || "").toLowerCase();
  let items = listings.filter(item =>
    (!q || `${item.title} ${item.category} ${item.seller}`.toLowerCase().includes(q)) &&
    (!params.type || (params.type === "fixed" ? item.type === "FIXED_PRICE" : item.type !== "FIXED_PRICE")) &&
    (!params.category || item.category.toLowerCase().includes((categories.find(c=>c.slug===params.category)?.name??params.category).toLowerCase()))
    && (!params.condition || item.condition===params.condition)
  );
  if(params.sort==="ending") items=[...items].sort((a,b)=>new Date(a.endsAt??"9999-12-31").getTime()-new Date(b.endsAt??"9999-12-31").getTime());
  if(params.sort==="price") items=[...items].sort((a,b)=>a.currentPrice-b.currentPrice);
  return <main className="page-shell"><div className="page-heading"><span className="eyebrow">THE MARKETPLACE</span><h1>{q ? `Results for “${q}”` : "Browse all listings"}</h1><p>Find something useful, unusual, or worth bidding on.</p></div><div className="browse-layout"><aside className="filters"><h3>Refine results</h3><div className="filter-group"><label>Listing type</label><div className="filter-links"><Link href="/browse">All listings</Link><Link href="/browse?type=auction">Auctions</Link><Link href="/browse?type=fixed">Fixed price</Link></div></div><div className="filter-group"><label>Categories</label>{categories.map(c=><Link key={c.slug} href={`/browse?category=${c.slug}`} className="filter-option">{c.name}</Link>)}</div><form method="get" className="filter-group"><input type="hidden" name="q" value={q}/><input type="hidden" name="type" value={params.type??""}/><input type="hidden" name="category" value={params.category??""}/><label htmlFor="condition-filter">Condition</label><select id="condition-filter" name="condition" defaultValue={params.condition??""}><option value="">Any condition</option><option value="NEW">New</option><option value="LIKE_NEW">Like new</option><option value="USED">Used</option><option value="FOR_PARTS">For parts / not working</option></select><button className="filter-apply" type="submit">Apply filters</button></form></aside><section><form method="get" className="browse-toolbar"><input type="hidden" name="q" value={q}/><input type="hidden" name="type" value={params.type??""}/><input type="hidden" name="category" value={params.category??""}/><input type="hidden" name="condition" value={params.condition??""}/><span>{items.length} listings found</span><select name="sort" defaultValue={params.sort??"recommended"} aria-label="Sort results" onChange={undefined}><option value="recommended">Recommended</option><option value="ending">Ending soon</option><option value="price">Price: low to high</option></select><button className="sort-apply" type="submit">Sort</button></form>{items.length ? <div className="browse-grid">{items.map(item=><ListingCard key={item.id} listing={item}/>)}</div> : <div className="empty-state">No listings match those filters. Try another search.</div>}</section></div></main>;
}
