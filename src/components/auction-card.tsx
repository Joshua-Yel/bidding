import { ResilientImage } from "@/components/resilient-image";
import Link from "next/link";
import { Clock3, Gavel, MapPin, Star } from "lucide-react";
import { SaveListingButton } from "@/components/save-listing-button";
import type { MockListing } from "@/data/mockListings";
import { peso } from "@/lib/types";

function remaining(endsAt?: string) {
  if (!endsAt) return "FIXED PRICE";
  const ms = Math.max(0, new Date(endsAt).getTime() - Date.now());
  const hours = Math.floor(ms / 3_600_000);
  const minutes = Math.floor((ms % 3_600_000) / 60_000);
  const seconds = Math.floor((ms % 60_000) / 1000);
  return hours > 0 ? `${String(hours).padStart(2,"0")}h ${String(minutes).padStart(2,"0")}m` : `${String(minutes).padStart(2,"0")}m ${String(seconds).padStart(2,"0")}s`;
}

export function AuctionCard({ listing }: { listing: MockListing }) {
  const auction = listing.type !== "FIXED_PRICE";
  const href = auction ? `/auctions/${listing.slug}` : `/listing/${listing.slug}`;
  const urgent = auction && !!listing.endsAt && new Date(listing.endsAt).getTime() - Date.now() < 15 * 60_000;
  return <article className="listing-card auction-card">
    <div className="auction-card-media">
      <Link href={href} className="card-image">
        <ResilientImage src={listing.image} alt={listing.title} fill sizes="(max-width: 700px) 48vw, (max-width: 1024px) 25vw, 19vw"/>
        {auction && <span className="image-countdown tabular-nums"><Clock3 size={11}/>{remaining(listing.endsAt)}</span>}
        {!auction && <span className="image-fixed-label">BUY NOW</span>}
      </Link>
      <SaveListingButton listingId={listing.id} isDemo={true} className="auction-card-heart"/>
    </div>
    <div className="card-content">
      <div className="card-category">{listing.category}</div>
      <Link href={href} className="card-title">{listing.title}</Link>
      <div className="seller-line"><MapPin size={11}/><span>{listing.location}</span><span className="dot">·</span><span>{listing.seller}</span></div>
      <div className="auction-card-price"><div><small>{auction ? "CURRENT BID" : "PRICE"}</small><strong className={`tabular-nums ${urgent ? "urgent-price" : ""}`}>{peso(listing.currentPrice)}</strong></div>{auction && <span className="card-bids"><Gavel size={12}/>{listing.bidCount} bids</span>}</div>
      {auction && <div className="minimum-increment">+{peso(listing.minIncrement ?? 100)} min. increment</div>}
      <div className="auction-card-footer"><span className="seller-rating"><Star size={12} fill="currentColor"/>{listing.sellerRating.toFixed(1)}</span><Link href={href} className="auction-card-cta">{auction ? "Bid Now" : "View item"}</Link></div>
    </div>
  </article>;
}
