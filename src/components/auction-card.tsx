import Image from "next/image";
import Link from "next/link";
import { BadgeCheck, Clock3, Gavel, MapPin, Star } from "lucide-react";
import { SaveListingButton } from "@/components/save-listing-button";
import type { MockListing } from "@/data/mockListings";
import { peso } from "@/lib/types";

function countdown(endsAt?: string) {
  if (!endsAt) return "Fixed price";
  const remaining = Math.max(0, new Date(endsAt).getTime() - Date.now());
  const hours = Math.floor(remaining / 3_600_000);
  const minutes = Math.floor((remaining % 3_600_000) / 60_000);
  return hours > 0 ? `${hours}h ${minutes}m left` : `${minutes}m left`;
}

export function AuctionCard({ listing }: { listing: MockListing }) {
  const auction = listing.type !== "FIXED_PRICE";
  const href = auction ? `/auctions/${listing.slug}` : `/listing/${listing.slug}`;
  return <article className="listing-card auction-card">
    <div className="auction-card-media">
      <Link href={href} className="card-image">
        <Image src={listing.image} alt={listing.title} fill sizes="(max-width: 700px) 48vw, (max-width: 1024px) 25vw, 19vw"/>
        <span className={auction ? "type-label" : "type-label fixed"}>{auction ? <><i className="live-dot"/> LIVE AUCTION</> : "FIXED PRICE"}</span>
        {auction && <span className="image-countdown tabular-nums"><Clock3 size={11}/>{countdown(listing.endsAt)}</span>}
      </Link>
      <SaveListingButton listingId={listing.id} isDemo={true} className="auction-card-heart"/>
    </div>
    <div className="card-content">
      <div className="card-category">{listing.category}</div>
      <Link href={href} className="card-title">{listing.title}</Link>
      <div className="seller-line"><span className="seller-rating"><Star size={11} fill="currentColor"/>{listing.sellerRating.toFixed(1)}</span>{listing.sellerVerified && <BadgeCheck size={12}/>}<span>{listing.seller}</span><span className="dot">·</span><MapPin size={11}/><span>{listing.location}</span></div>
      <div className="auction-card-price"><div><small>{auction ? "CURRENT BID" : "PRICE"}</small><strong className="tabular-nums">{peso(listing.currentPrice)}</strong></div>{auction && <span className="card-bids"><Gavel size={12}/>{listing.bidCount} bids</span>}</div>
      {auction ? <div className="minimum-increment">+{peso(listing.minIncrement ?? 100)} min. increment</div> : <div className="minimum-increment">Make an offer available</div>}
      <Link href={href} className="auction-card-cta">{auction ? "Bid Now" : "View item"}</Link>
    </div>
  </article>;
}
