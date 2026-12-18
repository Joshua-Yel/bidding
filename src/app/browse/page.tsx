import { categories } from "@/lib/demo-data";
import { getListings } from "@/lib/marketplace";
import { ListingCard } from "@/components/listing-card";
import { BrowseFilterControls } from "@/components/browse-filter-controls";

export default async function BrowsePage({ searchParams }: { searchParams: Promise<{q?:string;type?:string;category?:string;condition?:string;sort?:string}> }) {
  const params = await searchParams;
  const listings = await getListings();
  const q = (params.q || "").toLowerCase();
  let items = listings.filter(item =>
    (!q || `${item.title} ${item.category} ${item.seller}`.toLowerCase().includes(q)) &&
    (!params.type || (params.type === "fixed" ? item.type === "FIXED_PRICE" : item.type !== "FIXED_PRICE")) &&
    (!params.category || item.category.toLowerCase().includes((categories.find(c=>c.slug===params.category)?.name??params.category).toLowerCase())) &&
    (!params.condition || item.condition===params.condition)
  );
  if(params.sort==="ending") items=[...items].sort((a,b)=>new Date(a.endsAt??"9999-12-31").getTime()-new Date(b.endsAt??"9999-12-31").getTime());
  if(params.sort==="price") items=[...items].sort((a,b)=>a.currentPrice-b.currentPrice);
  return <main className="page-shell">
    <div className="page-heading"><span className="eyebrow">THE MARKETPLACE</span><h1>{q ? `Results for “${q}”` : "Browse all listings"}</h1><p>Find something useful, unusual, or worth bidding on.</p></div>
    <BrowseFilterControls key={[q,params.type??"",params.category??"",params.condition??"",params.sort??""].join("|")} q={q} type={params.type} category={params.category} condition={params.condition} sort={params.sort} categories={categories} itemCount={items.length}>
      {items.length ? <div className="browse-grid">{items.map(item=><ListingCard key={item.id} listing={item}/>)}</div> : <div className="empty-state">No listings match those filters. Try another search.</div>}
    </BrowseFilterControls>
  </main>;
}
