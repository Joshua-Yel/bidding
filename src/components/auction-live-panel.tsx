"use client";
import { useEffect,useRef,useState } from "react";
import { Clock3,Gavel } from "lucide-react";
import { createClient } from "@/lib/supabase/client";
import { peso } from "@/lib/types";
import { BidPanel } from "@/components/bid-panel";

function AuctionCountdown({target}:{target?:string}) {
 const [now,setNow]=useState(Date.now());
 useEffect(()=>{const timer=window.setInterval(()=>setNow(Date.now()),1000);return()=>window.clearInterval(timer);},[]);
 const remaining=target?Math.max(0,new Date(target).getTime()-now):0;
 const hours=Math.floor(remaining/3600000);
 const minutes=Math.floor((remaining%3600000)/60000);
 const seconds=Math.floor((remaining%60000)/1000);
 return <span><Clock3 size={13} style={{display:"inline"}}/> {!now?"Checking time…":remaining?hours>0?`${hours}h ${minutes}m left`:`${minutes}m ${seconds}s left`:"Auction ended"}</span>;
}

export function AuctionLivePanel({auctionId,currentPrice,bidCount,startsAt,endsAt,status,minIncrement,buyNowPrice,isDemo,isAuthenticated}:{auctionId:string;currentPrice:number;bidCount:number;startsAt?:string;endsAt?:string;status:"ACTIVE"|"SCHEDULED";minIncrement:number;buyNowPrice?:number;isDemo?:boolean;isAuthenticated:boolean}){
 const [price,setPrice]=useState(currentPrice);const [bids,setBids]=useState(bidCount);const [end,setEnd]=useState(endsAt);const [currentStatus,setCurrentStatus]=useState(status);const versionRef=useRef(0);
 useEffect(()=>{if(isDemo||!process.env.NEXT_PUBLIC_SUPABASE_URL||!process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY)return;let alive=true;const supabase=createClient();const channel=supabase.channel(`auction:${auctionId}`).on("broadcast",{event:"auction.updated"},({payload})=>{if(!alive||Number(payload.version)<=versionRef.current)return;versionRef.current=Number(payload.version);setPrice(Number(payload.currentPriceMinor)/100);setBids(Number(payload.bidCount));setEnd(String(payload.endsAt));setCurrentStatus(String(payload.status)==="ACTIVE"?"ACTIVE":"SCHEDULED");}).subscribe();return()=>{alive=false;supabase.removeChannel(channel);};},[auctionId,isDemo]);
 const target=currentStatus==="SCHEDULED"?startsAt:end;
 return <div className="price-panel"><small>Current bid</small><strong>{peso(price)}</strong><div className="detail-meta"><span><Gavel size={13} style={{display:"inline"}}/> {bids} bids</span><AuctionCountdown target={target}/></div><BidPanel listingId={auctionId} currentPrice={price} minIncrement={minIncrement} buyNowPrice={buyNowPrice} isDemo={isDemo} isScheduled={currentStatus==="SCHEDULED"} isAuthenticated={isAuthenticated}/></div>;
}
