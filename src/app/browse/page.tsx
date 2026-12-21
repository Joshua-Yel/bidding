import { Suspense } from "react";
import { categories } from "@/lib/demo-data";
import { getListings } from "@/lib/marketplace";
import { ListingCard } from "@/components/listing-card";
import { BrowseFilterControls } from "@/components/browse-filter-controls";
import { ListingGridSkeleton } from "@/components/listing-grid-skeleton";
import { PageHeader } from "@/components/ui";

type BrowseParams = {q?:string;type?:string;category?:string;condition?:string;sort?:string};

async function BrowseResults({params,q}:{params:BrowseParams;q:string}) {
  const listings = await getListings();
  let items = listings.filter(item =>
    (!q || `${item.title} ${item.category} ${item.seller}`.toLowerCase().includes(q)) &&
    (!params.type || (params.type === "fixed" ? item.type === "FIXED_PRICE" : item.type !== "FIXED_PRICE")) &&
    (!params.category || item.category.toLowerCase().includes((categories.find(c=>c.slug===params.category)?.name??params.category).toLowerCase())) &&
    (!params.condition || item.condition===params.condition)
  );
  if(params.sort==="ending") items=[...items].sort((a,b)=>new Date(a.endsAt??"9999-12-31").getTime()-new Date(b.endsAt??"9999-12-31").getTime());
  if(params.sort==="price") items=[...items].sort((a,b)=>a.currentPrice-b.currentPrice);
  return <BrowseFilterControls key={[q,params.type??"",params.category??"",params.condition??"",params.sort??""].join("|")} q={q} type={params.type} category={params.category} condition={params.condition} sort={params.sort} categories={categories} itemCount={items.length}>
    {items.length ? <div className="browse-grid">{items.map(item=><ListingCard key={item.id} listing={item}/>)}</div> : <div className="empty-state">No listings match those filters. Try another search.</div>}
  </BrowseFilterControls>;
}

export default async function BrowsePage({ searchParams }: { searchParams: Promise<BrowseParams> }) {
  const params = await searchParams;
  const q = (params.q || "").toLowerCase();
  return <main className="page-shell">
    <PageHeader eyebrow="The marketplace" title={q ? `Results for “${q}”` : "Browse all listings"} description="Find something useful, unusual, or worth bidding on."/>
    <Suspense fallback={<ListingGridSkeleton/>}><BrowseResults params={params} q={q}/></Suspense>
  </main>;
}
