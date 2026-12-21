"use client";
import Link from "next/link";
import { useEffect,useState } from "react";
import { createClient } from "@/lib/supabase/client";
import { PageHeader } from "@/components/ui";

type Saved={listing_id:string;created_at:string;listings:{title:string;slug:string;listing_type:string;fixed_price_minor:number|null;location_city:string}|null};
export default function WatchlistPage(){
 const [rows,setRows]=useState<Saved[]>([]);const [message,setMessage]=useState("Loading your watchlist…");
 async function load(){const supabase=createClient();const {data:{session}}=await supabase.auth.getSession();const user=session?.user;if(!user){setMessage("Your session could not be verified. Refresh the page or sign in again.");return;}const {data,error}=await supabase.from("watchlists").select("listing_id,created_at,listings(title,slug,listing_type,fixed_price_minor,location_city)").eq("user_id",user.id).order("created_at",{ascending:false});if(error)setMessage(error.message);else{setRows((data??[]) as unknown as Saved[]);setMessage(data?.length?"":"Your watchlist is empty.");}}
 useEffect(()=>{load().catch(e=>setMessage(e.message));},[]);
 async function remove(id:string){const supabase=createClient();const {data:{session}}=await supabase.auth.getSession();const user=session?.user;if(!user)return;const {error}=await supabase.from("watchlists").delete().eq("user_id",user.id).eq("listing_id",id);if(error){setMessage(error.message);return;}setRows(items=>items.filter(x=>x.listing_id!==id));}
 return <main className="page-shell"><PageHeader eyebrow="Your saved items" title="Watchlist" description="Keep track of listings you may want to bid on or buy."/>{rows.length?<div className="seller-list">{rows.map(row=><div key={row.listing_id}><strong>{row.listings?.title??"Listing no longer available"}</strong><span>{row.listings?.location_city??""} · {row.listings?.listing_type?.replaceAll("_"," ")}</span><div className="watchlist-actions">{row.listings?.slug&&<Link className="text-link" href={row.listings.listing_type==="FIXED_PRICE"?`/listing/${row.listings.slug}`:`/auctions/${row.listings.slug}`}>View listing</Link>}<button className="text-link" onClick={()=>remove(row.listing_id)}>Remove</button></div></div>)}</div>:<div className="empty-state">{message}<p><Link className="text-link" href="/browse">Browse the marketplace</Link></p></div>}</main>;
}
