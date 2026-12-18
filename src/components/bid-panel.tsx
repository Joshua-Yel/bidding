"use client";
import { useState } from "react";
import { peso } from "@/lib/types";

export function BidPanel({listingId,currentPrice,buyNowPrice}:{listingId:string;currentPrice:number;buyNowPrice?:number}) {
  const [amount,setAmount]=useState(String(currentPrice+100));
  const [message,setMessage]=useState("");
  const configured=Boolean(process.env.NEXT_PUBLIC_SUPABASE_URL&&process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY);
  async function placeBid(){
    if(!configured){setMessage("Bidding is unavailable in demo mode. Configure Supabase and apply the database migration first.");return;}
    try{
      const {createClient}=await import("@/lib/supabase/client");
      const supabase=createClient();
      const {data:{user}}=await supabase.auth.getUser();
      if(!user){setMessage("Sign in before placing a bid.");return;}
      const {data,error}=await supabase.rpc("place_bid",{p_auction_id:listingId,p_amount_minor:Math.round(Number(amount)*100),p_idempotency_key:crypto.randomUUID()});
      if(error) throw error;
      setMessage(data?.message||"Bid submitted.");
    }catch(e){setMessage(e instanceof Error?e.message:"Unable to place bid.");}
  }
  return <><div className="bid-form"><input type="number" min={currentPrice+100} step="1" value={amount} onChange={e=>setAmount(e.target.value)} aria-label="Your bid in Philippine pesos"/><button onClick={placeBid}>Place bid</button></div>{buyNowPrice&&<p style={{fontSize:12,marginTop:12}}>Buy Now: <strong>{peso(buyNowPrice)}</strong></p>}{message&&<div className="form-message" role="status">{message}</div>}</>;
}
