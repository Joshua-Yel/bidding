"use client";
import { useEffect,useState } from "react";
import { useRouter } from "next/navigation";
import { peso } from "@/lib/types";

export function BidPanel({listingId,currentPrice,minIncrement,buyNowPrice,isDemo,isScheduled,isAuthenticated}:{listingId:string;currentPrice:number;minIncrement:number;buyNowPrice?:number;isDemo?:boolean;isScheduled?:boolean;isAuthenticated:boolean}) {
  const router = useRouter();
  const [amount,setAmount]=useState(String(currentPrice+minIncrement));
  const [message,setMessage]=useState("");
  const [busy,setBusy]=useState(false);
  useEffect(()=>{setAmount(String(currentPrice+minIncrement));},[currentPrice,minIncrement]);
  async function callRpc(name:"place_bid"|"buy_now"){
    if(isDemo){setMessage("This is a sample listing. Live transactions are not enabled.");return;}
    if(isScheduled){setMessage("Bidding opens when the scheduled auction starts.");return;}
    if(name==="buy_now"&&!window.confirm(`Buy this item now for ${peso(buyNowPrice??0)}?`))return;
    if(name==="place_bid"&&!window.confirm(`Submit a bid of ${peso(Number(amount))}?`))return;
    setBusy(true);setMessage("");
    try{
      const {createClient}=await import("@/lib/supabase/client");
      const supabase=createClient();
      const args=name==="place_bid"?{p_auction_id:listingId,p_amount_minor:Math.round(Number(amount)*100),p_idempotency_key:crypto.randomUUID()}:{p_auction_id:listingId,p_idempotency_key:crypto.randomUUID()};
      const {error}=await supabase.rpc(name,args);
      if(error)throw error;
      setMessage(name==="place_bid"?"Your bid was accepted. The auction price is updating.":"Buy Now order created. Payment provider setup is still required to complete checkout.");
    }catch(e){setMessage(e instanceof Error?e.message:"Unable to complete this action.");}
    finally{setBusy(false);}
  }
  if (!isAuthenticated) return <div className="auth-action-group"><button className="button button-dark" onClick={() => router.push("/login")}>Place bid</button>{buyNowPrice && <button className="button button-outline" onClick={() => router.push("/login")}>Buy Now</button>}</div>;
  return <><div className="bid-entry"><p className="bid-minimum">Minimum next bid <strong className="tabular-nums">{peso(currentPrice+minIncrement)}</strong></p><div className="bid-form"><input type="number" min={currentPrice+minIncrement} step="1" value={amount} onChange={e=>setAmount(e.target.value)} aria-label="Your bid in Philippine pesos" disabled={isDemo||isScheduled||busy}/><button onClick={()=>callRpc("place_bid")} disabled={isDemo||isScheduled||busy}>{isDemo?"Sample listing":busy?"Please wait":"Place bid"}</button></div></div>{buyNowPrice&&<button className="buy-now-button" onClick={()=>callRpc("buy_now")} disabled={isDemo||isScheduled||busy}>Buy Now for {peso(buyNowPrice)}</button>}{message&&<div className="form-message" role="status">{message}</div>}</>;
}
