import { ListingGridSkeleton } from "@/components/listing-grid-skeleton";
export default function AuctionsLoading() { return <main className="page-shell"><div className="page-heading"><span className="eyebrow">TIMED AUCTIONS</span><h1>Auctions</h1><p>Loading current auctions…</p></div><ListingGridSkeleton/></main>; }
