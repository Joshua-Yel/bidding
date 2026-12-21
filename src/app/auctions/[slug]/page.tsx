import Link from "next/link";
import { notFound } from "next/navigation";
import { BadgeCheck, MapPin, ShieldCheck } from "lucide-react";
import { getListingBySlug } from "@/lib/marketplace";
import { peso } from "@/lib/types";
import { AuctionLivePanel } from "@/components/auction-live-panel";
import { ContactSellerButton } from "@/components/contact-seller-button";
import { ListingQuestions } from "@/components/listing-questions";
import { getCurrentUser } from "@/lib/supabase/server";
import { ResilientImage } from "@/components/resilient-image";
import { ReportActionsMenu } from "@/components/report-actions-menu";

export default async function AuctionPage({params}:{params:Promise<{slug:string}>}) {
  const {slug}=await params;
  const [item,user]=await Promise.all([getListingBySlug(slug),getCurrentUser()]);
  if(!item || item.type==="FIXED_PRICE") notFound();
  return <main className="page-shell"><div className="page-heading"><Link href="/browse" className="text-link">Marketplace / Auctions</Link></div><div className="detail-layout"><div><div className="detail-image"><ResilientImage src={item.image} alt={item.title} fill sizes="(max-width:700px) 100vw, 55vw"/></div><div className="detail-section"><h3>Item description</h3><p className="detail-description">{item.description}</p></div><ListingQuestions listingId={item.id} sellerId={item.sellerId} isDemo={item.isDemo}/></div><div className="detail-info"><span className="eyebrow">{item.category.toUpperCase()}</span><h1>{item.title}</h1><div className="detail-meta"><span>{item.condition.replaceAll("_"," ")}</span><span><MapPin size={13} style={{display:"inline"}}/> {item.location}</span></div><div className="seller-line" style={{marginTop:15}}>{item.sellerVerified&&<BadgeCheck size={15}/>}<strong>{item.seller}</strong><span>Seller profile</span></div><ContactSellerButton listingId={item.id} isDemo={item.isDemo}/>{!item.isDemo && <ReportActionsMenu listingId={item.id} sellerId={item.sellerId}/>}<AuctionLivePanel auctionId={item.auctionId ?? item.id} currentPrice={item.currentPrice} bidCount={item.bidCount} startsAt={item.startsAt} endsAt={item.endsAt} status={item.status==="FIXED_PRICE"?"ACTIVE":item.status} minIncrement={item.minIncrement??100} buyNowPrice={item.buyNowPrice} isDemo={item.isDemo} isAuthenticated={!!user}/><div className="detail-section"><h3>Auction details</h3><p>Starting price: {peso(item.startingPrice||item.currentPrice)}<br/>Minimum next bid: {peso(item.currentPrice+(item.minIncrement??100))}<br/>Seller: {item.seller}</p></div><div className="detail-section"><h3>Shipping and pickup</h3><p>Choose shipping or pickup in your order. For shipping, the seller provides a delivery quote before payment; pickup has no shipping fee. Pickup availability depends on the seller.</p></div>{item.isDemo&&<div className="notice"><ShieldCheck size={15} style={{display:"inline",marginRight:6}}/>Demo listing. Live bids are disabled for sample data. Configure Supabase and apply the migration to use live listings.</div>}</div></div></main>;
}
