"use client";
import { useState } from "react";\nimport { useRouter } from "next/navigation";
import { Heart } from "lucide-react";
import { createClient } from "@/lib/supabase/client";

export function SaveListingButton({listingId,isDemo,className}:{listingId:string;isDemo?:boolean;className?:string}){
 const router=useRouter();const [saved,setSaved]=useState(false);const [busy,setBusy]=useState(false);
 async function toggle(){if(isDemo||busy)return;setBusy(true);try{const supabase=createClient();const {data:{session}}=await supabase.auth.getSession();const user=session?.user;if(!user){router.push("/login");return;}if(saved){const {error}=await supabase.from("watchlists").delete().eq("user_id",user.id).eq("listing_id",listingId);if(error)throw error;setSaved(false);}else{const {error}=await supabase.from("watchlists").insert({user_id:user.id,listing_id:listingId});if(error)throw error;setSaved(true);}}catch{window.alert("Could not update your watchlist. Please try again.");}finally{setBusy(false);}}
 return <button className={`save-button ${className ?? ""} ${saved?"is-saved":""}`} onClick={toggle} disabled={isDemo||busy} aria-label={saved?"Remove from watchlist":"Save to watchlist"} aria-pressed={saved}><Heart size={17} fill={saved?"currentColor":"none"}/></button>;
}
