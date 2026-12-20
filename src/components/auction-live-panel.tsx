"use client";
import { useEffect,useRef,useState } from "react";
import { Clock3,Gavel } from "lucide-react";
import { createClient } from "@/lib/supabase/client";
import { peso } from "@/lib/types";
import { BidPanel } from "@/components/bid-panel";

type LiveStatus = "ACTIVE"|"SCHEDULED"|"AWAITING_PAYMENT"|"PAYMENT_COMPLETED"|"FULFILLMENT"|"COMPLETED"|"RESOLUTION_REQUIRED"|"NO_SALE"|"CANCELLED";

function AuctionCountdown({target}:{target?:string}) {
 const [now,setNow]=useState(Date.now());
 useEffect(()=>{const timer=window.setInterval(()=>setNow(Date.now()),1000);return()=>window.clearInterval(timer);},[]);
 const remaining=target?Math.max(0,new Date(target).getTime()-now):0;
 const hours=Math.floor(remaining/3600000);
 const minutes=Math.floor((remaining%3600000)/60000);
 const seconds=Math.floor((remaining%60000)/1000);
 return <span><Clock3 size={13} style={{display:"inline"}}/> {!now?"Checking time…":remaining?hours>0?`${hours}h ${minutes}m left`:`${minutes}m ${seconds}s left`:"Auction ended"}</span>;
}

const statusMessages:Record<Exclude<LiveStatus,"ACTIVE"|"SCHEDULED">,{title:string;detail:string}>={
 AWAITING_PAYMENT:{title:"Awaiting winner payment",detail:"The auction has ended and the winning buyer has a payment deadline."},
 PAYMENT_COMPLETED:{title:"Payment received",detail:"The winning order is awaiting fulfillment."},
 FULFILLMENT:{title:"Order being fulfilled",detail:"The seller is preparing the winning order."},
 COMPLETED:{title:"Auction completed",detail:"This auction and its order are complete."},
 RESOLUTION_REQUIRED:{title:"Seller resolution pending",detail:"The original winner did not pay. The seller is resolving the auction."},
 NO_SALE:{title:"Auction ended without a sale",detail:"The reserve was not met or the auction had no eligible winning bid."},
 CANCELLED:{title:"Auction cancelled",detail:"This auction is no longer available."}
};

export function AuctionLivePanel({auctionId,currentPrice,bidCount,startsAt,endsAt,status,minIncrement,buyNowPrice,isDemo,isAuthenticated}:{auctionId:string;currentPrice:number;bidCount:number;startsAt?:string;endsAt?:string;status:"ACTIVE"|"SCHEDULED"|"AWAITING_PAYMENT"|"PAYMENT_COMPLETED"|"FULFILLMENT"|"COMPLETED"|"RESOLUTION_REQUIRED"|"NO_SALE"|"CANCELLED";minIncrement:number;buyNowPrice?:number;isDemo?:boolean;isAuthenticated:boolean}){
 const [price,setPrice]=useState(currentPrice);const [bids,setBids]=useState(bidCount);const [end,setEnd]=useState(endsAt);const [currentStatus,setCurrentStatus]=useState<LiveStatus>(status);const versionRef=useRef(0);
 useEffect(()=>{if(isDemo||!process.env.NEXT_PUBLIC_SUPABASE_URL||!process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY)return;let alive=true;const supabase=createClient();const channel=supabase.channel(`auction:${auctionId}`).on("broadcast",{event:"auction.updated"},({payload})=>{if(!alive||Number(payload.version)<=versionRef.current)return;versionRef.current=Number(payload.version);setPrice(Number(payload.currentPriceMinor)/100);setBids(Number(payload.bidCount));setEnd(String(payload.endsAt));const next=String(payload.status) as LiveStatus;if(["ACTIVE","SCHEDULED","AWAITING_PAYMENT","PAYMENT_COMPLETED","FULFILLMENT","COMPLETED","RESOLUTION_REQUIRED","NO_SALE","CANCELLED"].includes(next))setCurrentStatus(next);}).subscribe();return()=>{alive=false;supabase.removeChannel(channel);};},[auctionId,isDemo]);
 const target=currentStatus==="SCHEDULED"?startsAt:end;
 return <div className="price-panel"><small>{currentStatus==="SCHEDULED"?"Starting bid":"Current bid"}</small><strong>{peso(price)}</strong><div className="detail-meta"><span><Gavel size={13} style={{display:"inline"}}/> {bids} bids</span>{(currentStatus==="ACTIVE"||currentStatus==="SCHEDULED")&&<AuctionCountdown target={target}/>}</div>{currentStatus==="ACTIVE"||currentStatus==="SCHEDULED"?<BidPanel listingId={auctionId} currentPrice={price} minIncrement={minIncrement} buyNowPrice={buyNowPrice} isDemo={isDemo} isScheduled={currentStatus==="SCHEDULED"} isAuthenticated={isAuthenticated}/>:<div className="notice" role="status"><strong>{statusMessages[currentStatus].title}</strong><p>{statusMessages[currentStatus].detail}</p></div>}</div>;
}
