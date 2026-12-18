import { ResilientImage } from "@/components/resilient-image";
import Link from "next/link";
import { Clock3, MapPin, Gavel, BadgeCheck } from "lucide-react";
import { SaveListingButton } from "@/components/save-listing-button";
import type { Listing } from "@/lib/types";
import { peso } from "@/lib/types";

function remaining(endsAt?: string) {
  if (!endsAt) return "";
  const ms = Math.max(0, new Date(endsAt).getTime() - Date.now());
  const hours = Math.floor(ms / 3_600_000);
  const mins = Math.floor((ms % 3_600_000) / 60_000);
  return hours > 0 ? `${hours}h ${mins}m` : `${mins}m`;
}

export function ListingCard({ listing }: { listing: Listing }) {
  const auction = listing.type !== "FIXED_PRICE";
  const target = listing.status === "SCHEDULED" ? listing.startsAt : listing.endsAt;
  const timeLeft = target ? Math.max(0, new Date(target).getTime() - Date.now()) : Number.MAX_SAFE_INTEGER;
  const urgency = listing.status === "SCHEDULED" ? "scheduled" : timeLeft < 900_000 ? "critical" : timeLeft < 3_600_000 ? "warning" : "";
  return <article className="listing-card">
    <Link href={auction ? `/auctions/${listing.slug}` : `/listing/${listing.slug}`} className="card-image">
      <ResilientImage src={listing.image} alt={listing.title} fill sizes="(max-width: 640px) 48vw, (max-width: 1024px) 30vw, 22vw" />
      <span className={auction ? "type-label" : "type-label fixed"}>{auction ? <>{listing.status === "ACTIVE" && <i className="live-dot"/>}{listing.status === "SCHEDULED" ? "Scheduled" : "Live auction"}</> : "Fixed price"}</span>{listing.isDemo&&<span className="sample-label">Sample</span>}
    </Link>
    <div className="card-content">
      <div className="card-category">{listing.category}</div>
      <Link href={auction ? `/auctions/${listing.slug}` : `/listing/${listing.slug}`} className="card-title">{listing.title}</Link>
      <div className="seller-line">{listing.sellerVerified && <BadgeCheck size={13}/>}<span>{listing.seller}</span><span className="dot">·</span><MapPin size={12}/><span>{listing.location}</span></div>
      <div className="card-price-row"><div><span className="price-caption">{auction ? "Current bid" : "Price"}</span><strong className="tabular-nums">{peso(listing.currentPrice)}</strong></div>{auction ? <div className="card-bids"><Gavel size={13}/>{listing.bidCount} bids</div> : listing.offerEnabled ? <span className="offer-note">Offers welcome</span> : null}</div>
      {auction && <div className={`card-countdown tabular-nums ${urgency}`}><Clock3 size={14}/><span>{listing.status==="SCHEDULED"?"Starts in":"Ends in"} {remaining(listing.status==="SCHEDULED"?listing.startsAt:listing.endsAt)}</span></div>}
    </div>
    <SaveListingButton listingId={listing.id} isDemo={listing.isDemo}/>
  </article>;
}
