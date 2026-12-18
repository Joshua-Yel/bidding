"use client";
import Link from "next/link";
import { useEffect,useState } from "react";
import { createClient } from "@/lib/supabase/client";
type SellerListing={id:string;title:string;status:string;listing_type:string;created_at:string};
export default function SellerHome(){
 const [items,setItems]=useState<SellerListing[]>([]);const [message,setMessage]=useState("Loading your listings…");
 useEffect(()=>{let live=true;try{const supabase=createClient();supabase.auth.getSession().then(async({data:{session}})=>{const user=session?.user;if(!user){if(live)setMessage("Your session could not be verified. Refresh the page or sign in again.");return;}const {data,error}=await supabase.from("listings").select("id,title,status,listing_type,created_at").eq("seller_id",user.id).order("created_at",{ascending:false});if(live){if(error)setMessage(error.message);else{setItems((data??[]) as SellerListing[]);setMessage(data?.length?"":"You have not listed anything yet.");}}});}catch{setMessage("Connect Supabase to manage listings.");}return()=>{live=false};},[]);
 return <main className="page-shell"><div className="page-heading"><span className="eyebrow">SELLER WORKSPACE</span><h1>Your listings</h1><p>Manage drafts, submitted listings and active auctions.</p></div><div style={{display:"flex",justifyContent:"flex-end",marginBottom:18}}><div className="seller-nav-links"><Link className="text-link" href="/seller/orders">Orders</Link><Link className="text-link" href="/seller/offers">Offers</Link><Link href="/seller/listings/new" className="button button-dark">Create a listing</Link></div></div>{items.length?<div className="seller-list">{items.map(item=><div key={item.id}><strong>{item.title}</strong><span>{item.listing_type.replaceAll("_"," ")} · {item.status.replaceAll("_"," ")}</span></div>)}</div>:<div className="empty-state">{message}<p><Link href="/seller/listings/new" className="text-link">Create your first listing</Link></p></div>}</main>;
}
