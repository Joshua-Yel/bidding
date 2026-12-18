import Image from "next/image";
import Link from "next/link";
import { notFound } from "next/navigation";
import { BadgeCheck, Clock3, Gavel, MapPin, ShieldCheck } from "lucide-react";
import { getListingBySlug } from "@/lib/marketplace";
import { peso } from "@/lib/types";
import { BidPanel } from "@/components/bid-panel";

export default async function AuctionPage({params}:{params:Promise<{slug:string}>}) {
  const {slug}=await params;
  const item=await getListingBySlug(slug);
  if(!item || item.type==="FIXED_PRICE") notFound();
  return <main className="page-shell"><div className="page-heading"><Link href="/browse" className="text-link">Marketplace / Auctions</Link></div><div className="detail-layout"><div><div className="detail-image"><Image src={item.image} alt={item.title} fill sizes="(max-width:700px) 100vw, 55vw"/></div><div className="detail-section"><h3>Item description</h3><p className="detail-description">{item.description}</p></div></div><div className="detail-info"><span className="eyebrow">{item.category.toUpperCase()}</span><h1>{item.title}</h1><div className="detail-meta"><span>{item.condition.replaceAll("_"," ")}</span><span><MapPin size={13} style={{display:"inline"}}/> {item.location}</span></div><div className="seller-line" style={{marginTop:15}}>{item.sellerVerified&&<BadgeCheck size={15}/>}<strong>{item.seller}</strong><span>Seller profile</span></div><div className="price-panel"><small>Current bid</small><strong>{peso(item.currentPrice)}</strong><div className="detail-meta"><span><Gavel size={13} style={{display:"inline"}}/> {item.bidCount} bids</span><span><Clock3 size={13} style={{display:"inline"}}/> Auction in progress</span></div><BidPanel listingId={item.id} currentPrice={item.currentPrice} minIncrement={item.minIncrement??100} buyNowPrice={item.buyNowPrice} isDemo={item.isDemo}/></div><div className="detail-section"><h3>Auction details</h3><p>Starting price: {peso(item.startingPrice||item.currentPrice)}<br/>Minimum next bid: {peso(item.currentPrice+100)}<br/>Seller: {item.seller}</p></div><div className="detail-section"><h3>Shipping and pickup</h3><p>Shipping arrangements and final fees must be confirmed with the seller before payment. Pickup availability depends on the seller.</p></div>{item.isDemo&&<div className="notice"><ShieldCheck size={15} style={{display:"inline",marginRight:6}}/>Demo listing. Live bids are disabled for sample data. Configure Supabase and apply the migration to use live listings.</div>}</div></div></main>;
}
