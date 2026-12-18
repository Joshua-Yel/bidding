"use client";
import { useState } from "react";
import { createClient } from "@/lib/supabase/client";
import { peso } from "@/lib/types";

export function PurchasePanel({listingId,price,offerEnabled,isDemo}:{listingId:string;price:number;offerEnabled?:boolean;isDemo?:boolean}){
 const [offer,setOffer]=useState(String(Math.max(1,Math.floor(price*.85))));const [message,setMessage]=useState("");const [busy,setBusy]=useState(false);
 async function run(action:"buy"|"offer"){if(isDemo){setMessage("This sample listing is not available for purchase.");return;}setBusy(true);setMessage("");try{const supabase=createClient();const {data:{user}}=await supabase.auth.getUser();if(!user){window.location.href="/login";return;}const {data,error}=action==="buy"?await supabase.rpc("purchase_fixed_price_listing",{p_listing_id:listingId,p_quantity:1,p_idempotency_key:crypto.randomUUID()}):await supabase.rpc("submit_offer",{p_listing_id:listingId,p_amount_minor:Math.round(Number(offer)*100),p_idempotency_key:crypto.randomUUID()});if(error)throw error;setMessage(action==="buy"?"Order reserved. Payment provider integration is required before checkout can be completed.":"Offer sent to the seller.");}catch(e){setMessage(e instanceof Error?e.message:"Unable to complete this action.");}finally{setBusy(false);}}
 return <><button className="button button-dark" style={{width:"100%"}} onClick={()=>run("buy")} disabled={busy||isDemo}>{isDemo?"Sample listing":busy?"Please wait":"Buy at "+peso(price)}</button>{offerEnabled&&<div className="offer-box"><label htmlFor="offer-amount">Your offer (₱)</label><div className="bid-form"><input id="offer-amount" type="number" min="1" max={price-1} value={offer} onChange={e=>setOffer(e.target.value)} disabled={busy||isDemo}/><button onClick={()=>run("offer")} disabled={busy||isDemo}>Make an offer</button></div></div>}{message&&<div className="form-message" role="status">{message}</div>}</>;
}
