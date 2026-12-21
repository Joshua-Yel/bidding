"use client";
import { useEffect, useState } from "react";
import { createClient } from "@/lib/supabase/client";
import { Dialog, Button, Textarea, Field, StatusPill } from "@/components/ui";

type ListingRow={id:string;title:string;description:string;status:string;listing_type:string;condition:string;location_city:string;created_at:string;categories?:{name:string}[]|null};
export default function ListingModeration(){
 const [rows,setRows]=useState<ListingRow[]>([]);
 const [message,setMessage]=useState("Checking administrator access…");
 const [admin,setAdmin]=useState(false);
 const [busy,setBusy]=useState<string|null>(null);
 const [rejecting,setRejecting]=useState<ListingRow|null>(null);
 const [reason,setReason]=useState("");
 async function load(){
  const supabase=createClient();
  const {data:{session}}=await supabase.auth.getSession();
  const user=session?.user;
  if(user?.app_metadata?.role!=="admin"){setMessage("This workspace is restricted to marketplace administrators.");return;}
  setAdmin(true);
  const {data,error}=await supabase.from("listings").select("id,title,description,status,listing_type,condition,location_city,created_at,categories(name)").eq("status","PENDING_REVIEW").order("created_at");
  if(error)setMessage(error.message);else{setRows(data??[]);setMessage(data?.length?"":"No listings are waiting for review.");}
 }
 useEffect(()=>{load().catch(e=>setMessage(e.message));},[]);
 async function review(id:string,approve:boolean){
  setBusy(id);
  try{
   const supabase=createClient();
   const {error}=await supabase.rpc("admin_review_listing",{p_listing_id:id,p_approve:approve});
   if(error)throw error;
   setRows(items=>items.filter(x=>x.id!==id));
   setMessage(approve?"Listing approved.":"Listing rejected. The reason entered in the dialog was for this review only; the existing RPC does not persist a reason.");
   setRejecting(null);setReason("");
  }catch(e){setMessage(e instanceof Error?e.message:"Review failed.");}
  finally{setBusy(null);}
 }
 return <main className="page-shell">
  <div className="page-heading"><span className="eyebrow">PLATFORM OPERATIONS</span><h1>Listing review</h1><p>Review listings before they appear in the public marketplace.</p></div>
  {admin&&rows.map(row=><article className="moderation-card" key={row.id}>
   <div><div className="flex flex-wrap items-center gap-2"><span className="eyebrow">{row.categories?.[0]?.name??"Uncategorized"} · {row.listing_type==="FIXED_PRICE"?"Fixed price":"Auction"}</span><StatusPill domain="listing" status={row.status}/></div><h2>{row.title}</h2><p>{row.description}</p><small>{row.condition.replaceAll("_"," ")} · {row.location_city}</small></div>
   <div className="moderation-actions"><Button variant="dark" disabled={busy===row.id} onClick={()=>void review(row.id,true)}>Approve</Button><Button variant="secondary" disabled={busy===row.id} onClick={()=>{setRejecting(row);setReason("");}}>Reject</Button></div>
  </article>)}
  {message&&<div className="empty-state">{message}</div>}
  <Dialog.Root open={!!rejecting} onOpenChange={value=>{if(!value){setRejecting(null);setReason("");}}}>
   <Dialog.Content>
    <Dialog.Title className="text-lg font-extrabold">Reject listing</Dialog.Title>
    <Dialog.Description className="mt-2 text-sm text-slate-600">Add a reason to guide the seller. The current admin_review_listing RPC accepts only the listing ID and approval boolean, so this reason is not saved to the database.</Dialog.Description>
    <div className="mt-5"><Field label="Rejection reason" htmlFor="rejection-reason" required><Textarea id="rejection-reason" rows={4} value={reason} onChange={event=>setReason(event.target.value)} placeholder="Explain what needs to be corrected before resubmission."/></Field></div>
    <div className="mt-5 flex justify-end gap-2"><Dialog.Close asChild><Button variant="secondary">Cancel</Button></Dialog.Close><Button variant="danger" disabled={!rejecting||!reason.trim()||busy===rejecting?.id} loading={!!rejecting&&busy===rejecting.id} onClick={()=>{if(rejecting)void review(rejecting.id,false);}}>Reject listing</Button></div>
   </Dialog.Content>
  </Dialog.Root>
 </main>;
}
