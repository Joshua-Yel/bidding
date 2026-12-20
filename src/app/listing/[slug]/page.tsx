import Link from "next/link";
import { notFound } from "next/navigation";
import { BadgeCheck, MapPin, ShieldCheck } from "lucide-react";
import { getListingBySlug } from "@/lib/marketplace";
import { peso } from "@/lib/types";
import { PurchasePanel } from "@/components/purchase-panel";
import { ContactSellerButton } from "@/components/contact-seller-button";
import { ListingQuestions } from "@/components/listing-questions";
import { getCurrentUser } from "@/lib/supabase/server";
import { ResilientImage } from "@/components/resilient-image";
import { ReportButton } from "@/components/report-button";

export default async function FixedListingPage({params}:{params:Promise<{slug:string}>}) {
  const {slug}=await params;
  const [item,user]=await Promise.all([getListingBySlug(slug),getCurrentUser()]);
  if(!item || item.type!=="FIXED_PRICE") notFound();
  return <main className="page-shell"><div className="page-heading"><Link href="/browse" className="text-link">Marketplace / Fixed price</Link></div><div className="detail-layout"><div><div className="detail-image"><ResilientImage src={item.image} alt={item.title} fill sizes="(max-width:700px) 100vw, 55vw"/></div><div className="detail-section"><h3>Item description</h3><p className="detail-description">{item.description}</p></div><ListingQuestions listingId={item.id} sellerId={item.sellerId} isDemo={item.isDemo}/></div><div className="detail-info"><span className="eyebrow">{item.category.toUpperCase()}</span><h1>{item.title}</h1><div className="detail-meta"><span>{item.condition.replaceAll("_"," ")}</span><span><MapPin size={13} style={{display:"inline"}}/> {item.location}</span></div><div className="seller-line" style={{marginTop:15}}>{item.sellerVerified&&<BadgeCheck size={15}/>}<strong>{item.seller}</strong>{!item.isDemo && <ReportButton targetType="USER" targetId={item.sellerId}/>}</div><ContactSellerButton listingId={item.id} isDemo={item.isDemo}/>{!item.isDemo && <ReportButton targetType="LISTING" targetId={item.id} label="Report listing"/>}<div className="price-panel"><small>Asking price</small><strong>{peso(item.currentPrice)}</strong><p style={{fontSize:12,color:"#77746d"}}>{item.offerEnabled?"Seller is open to offers.":"Fixed price listing."}</p><PurchasePanel listingId={item.id} price={item.currentPrice} offerEnabled={item.offerEnabled} isDemo={item.isDemo} isAuthenticated={!!user}/></div><div className="detail-section"><h3>Shipping and pickup</h3><p>Shipping arrangements and final fees must be confirmed with the seller before payment.</p></div>{item.isDemo&&<div className="notice"><ShieldCheck size={15} style={{display:"inline",marginRight:6}}/> Sample listing. Purchases are not enabled for sample data.</div>}</div></div></main>;
}
