"use client";
import { useState } from "react";
import { useRouter } from "next/navigation";
import { MessageSquare } from "lucide-react";
import { createClient } from "@/lib/supabase/client";

export function ContactSellerButton({listingId,isDemo}:{listingId:string;isDemo?:boolean}){
 const router=useRouter();const [busy,setBusy]=useState(false);const [message,setMessage]=useState("");
 async function start(){if(isDemo){setMessage("Messaging is not enabled for sample listings.");return;}setBusy(true);try{const supabase=createClient();const {data:{session}}=await supabase.auth.getSession();const user=session?.user;if(!user){router.push("/login");return;}const {data,error}=await supabase.rpc("start_conversation",{p_listing_id:listingId});if(error)throw error;router.push(`/messages/${data}`);}catch(e){setMessage(e instanceof Error?e.message:"Unable to open a conversation.");}finally{setBusy(false);}}
 return <div><button className="button button-outline" style={{width:"100%"}} onClick={start} disabled={busy||isDemo}><MessageSquare size={16}/>{busy?"Opening…":"Message seller"}</button>{message&&<p className="form-message">{message}</p>}</div>;
}
