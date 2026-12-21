import { ListingGridSkeleton } from "@/components/listing-grid-skeleton";
export default function BrowseLoading() { return <main className="page-shell"><div className="page-heading"><span className="eyebrow">THE MARKETPLACE</span><h1>Browse all listings</h1><p>Loading current listings…</p></div><ListingGridSkeleton/></main>; }
