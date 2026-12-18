import { Suspense } from "react";
import Link from "next/link";
import { ListingCard } from "@/components/listing-card";
import { ListingGridSkeleton } from "@/components/listing-grid-skeleton";
import { getListings } from "@/lib/marketplace";

async function AuctionResults() {
  const items=(await getListings()).filter(x=>x.type!=="FIXED_PRICE");
  return <><div className="browse-toolbar"><span>{items.length} auctions</span><Link className="text-link" href="/browse?type=fixed">Browse fixed-price listings</Link></div>{items.length?<div className="browse-grid" style={{paddingBottom:70}}>{items.map(item=><ListingCard key={item.id} listing={item}/>)}</div>:<div className="empty-state">No live auctions yet. Check back when sellers publish their listings.</div>}</>;
}

export default function AuctionsPage() {
  return <main className="page-shell"><div className="page-heading"><span className="eyebrow">TIMED AUCTIONS</span><h1>Find your next winning bid.</h1><p>Current bids, clear deadlines and sellers across the Philippines.</p></div><Suspense fallback={<ListingGridSkeleton/>}><AuctionResults/></Suspense></main>;
}
