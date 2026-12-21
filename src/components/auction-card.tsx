import Link from "next/link";
import { Clock3, Gavel, MapPin, Heart } from "lucide-react";
import { ResilientImage } from "@/components/resilient-image";
import type { Listing } from "@/lib/types";
import { peso } from "@/lib/types";

function remaining(endsAt?: string) {
  if (!endsAt) return "FIXED PRICE";
  const ms = Math.max(0, new Date(endsAt).getTime() - Date.now());
  const hours = Math.floor(ms / 3_600_000);
  const minutes = Math.floor((ms % 3_600_000) / 60_000);
  const seconds = Math.floor((ms % 60_000) / 1000);
  return hours > 0 ? `${String(hours).padStart(2,"0")}h ${String(minutes).padStart(2,"0")}m` : `${String(minutes).padStart(2,"0")}m ${String(seconds).padStart(2,"0")}s`;
}

export function AuctionCard({ listing }: { listing: Listing }) {
  const auction = listing.type !== "FIXED_PRICE";
  const href = auction ? `/auctions/${listing.slug}` : `/listing/${listing.slug}`;
  const urgent = auction && !!listing.endsAt && new Date(listing.endsAt).getTime() - Date.now() < 15 * 60_000;
  return <article className="listing-card auction-card">
    <div className="auction-card-media">
      <Link href={href} className="card-image">
        {listing.image ? <ResilientImage src={listing.image} fallbackSrc={listing.category === "Fashion" ? "https://images.unsplash.com/photo-1542291026-7eec264c27ff?auto=format&fit=crop&w=1200&q=85" : undefined} alt={listing.title} fill sizes="(max-width: 640px) 48vw, (max-width: 1024px) 30vw, 22vw" loading="lazy"/> : <span className="grid h-full w-full place-items-center bg-slate-100 text-slate-400">No photo</span>}
        {auction && <span className="image-countdown tabular-nums"><Clock3 size={11}/>{remaining(listing.endsAt)}</span>}
        {!auction && <span className="image-fixed-label">BUY NOW</span>}
      </Link>
      <button type="button" className="save-button auction-card-heart" disabled aria-label="Save listing (coming soon)"><Heart size={17}/></button>
    </div>
    <div className="card-content">
      <div className="card-category">{listing.category}</div>
      <Link href={href} className="card-title">{listing.title}</Link>
      <div className="seller-line"><MapPin size={11}/><span>{listing.location}</span><span className="dot">·</span><span>{listing.seller}</span></div>
      <div className="auction-card-price"><div><small>{auction ? "CURRENT BID" : "PRICE"}</small><strong className={`tabular-nums ${urgent ? "urgent-price" : ""}`}>{peso(listing.currentPrice)}</strong></div>{auction && <span className="card-bids"><Gavel size={12}/>{listing.bidCount} bids</span>}</div>
      {auction && <div className="minimum-increment">+{peso(listing.minIncrement ?? 100)} min. increment</div>}
      <div className="auction-card-footer"><span className="seller-rating">{listing.sellerVerified ? "Verified seller" : "Seller"}</span><Link href={href} className="auction-card-cta">{auction ? "Place bid" : "View item"}</Link></div>
    </div>
  </article>;
}
