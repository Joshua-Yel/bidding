import { Suspense } from "react";
import Link from "next/link";
import { ListingCard } from "@/components/listing-card";
import { ListingGridSkeleton } from "@/components/listing-grid-skeleton";
import { getListings } from "@/lib/marketplace";
import { PageHeader } from "@/components/ui";

async function AuctionResults() {
  const items=(await getListings()).filter(x=>x.type!=="FIXED_PRICE");
  return <><div className="browse-toolbar"><span>{items.length} auctions</span></div>{items.length?<div className="browse-grid auction-results-grid">{items.map(item=><ListingCard key={item.id} listing={item}/>)}</div>:<div className="empty-state">No live auctions yet. Check back when sellers publish their listings.</div>}</>;
}

export default function AuctionsPage() {
  return <main className="page-shell"><PageHeader eyebrow="Timed auctions" title="Find your next winning bid." description="Current bids, clear deadlines and sellers across the Philippines." actions={<Link className="ui-button ui-button-secondary ui-button-md" href="/browse?type=fixed">Browse fixed-price listings</Link>}/><Suspense fallback={<ListingGridSkeleton/>}><AuctionResults/></Suspense></main>;
}
