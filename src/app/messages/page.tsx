"use client";
import Link from "next/link";
import Image from "next/image";
import { useEffect,useState } from "react";
import { createClient } from "@/lib/supabase/client";
import { MessageCircle, Package } from "lucide-react";

type Conversation={id:string;listing_id:string|null;listings:{title:string}|null;created_at:string};
type Preview={body:string;created_at:string;sender_id:string};
type ListingMeta={id:string;slug:string;listing_type:string;fixed_price_minor:number|null;listing_images:{storage_path:string;sort_order:number}[]};
type ConversationView=Conversation & {preview?:Preview;listing?:ListingMeta;unread:boolean};
export default function InboxPage(){
 const [rows,setRows]=useState<ConversationView[]>([]);
 const [message,setMessage]=useState("Loading conversations…");
 useEffect(()=>{
  let active=true;
  (async()=>{
   const supabase=createClient();
   const {data:{session}}=await supabase.auth.getSession();
   const user=session?.user;
   if(!user){if(active)setMessage("Your session could not be verified. Refresh the page or sign in again.");return;}
   const {data,error}=await supabase.from("conversations").select("id,listing_id,created_at,listings(title),conversation_members!inner(user_id)").eq("conversation_members.user_id",user.id).order("created_at",{ascending:false});
   if(error)throw error;
   const conversations=(data??[]) as unknown as Conversation[];
   if(!conversations.length){if(active){setRows([]);setMessage("No conversations yet.");}return;}
   const listingIds=[...new Set(conversations.map(row=>row.listing_id).filter((id):id is string=>!!id))];
   const conversationIds=conversations.map(row=>row.id);
   const [listings,notifications]=await Promise.all([
    listingIds.length?supabase.from("listings").select("id,slug,listing_type,fixed_price_minor,listing_images(storage_path,sort_order)").in("id",listingIds):Promise.resolve({data:[],error:null}),
    supabase.from("notifications").select("action_url").eq("user_id",user.id).eq("type","NEW_MESSAGE").is("read_at",null),
   ]);
   const latestMessages=await Promise.all(conversationIds.map(id=>supabase.from("messages").select("body,created_at,sender_id").eq("conversation_id",id).order("created_at",{ascending:false}).limit(1).maybeSingle()));
   const listingMap=new Map((listings.data??[]).map(row=>[row.id,row as ListingMeta]));
   const unreadUrls=new Set((notifications.data??[]).map(row=>row.action_url).filter((url):url is string=>!!url));
   const next=conversations.map((row,index)=>({...row,listing:row.listing_id?listingMap.get(row.listing_id):undefined,preview:latestMessages[index].data??undefined,unread:unreadUrls.has(`/messages/${row.id}`)}));
   if(active){setRows(next);setMessage(next.length?"":"No conversations yet.");}
  })().catch(e=>{if(active)setMessage(e instanceof Error?e.message:"Could not load conversations.");});
  return()=>{active=false;};
 },[]);
 return <main className="page-shell">
  <div className="page-heading"><span className="eyebrow">PRIVATE MESSAGES</span><h1>Messages</h1><p>Private conversations about listings and orders.</p></div>
  {rows.length?<div className="conversation-inbox">{rows.map(row=>{
   const image=row.listing?.listing_images?.slice().sort((a,b)=>a.sort_order-b.sort_order)[0]?.storage_path;
   const imageUrl=image?( /^https?:\\/\\//i.test(image)?image:createClient().storage.from("listing-images").getPublicUrl(image).data.publicUrl):null;
   const href=row.listing?.slug?(row.listing.listing_type==="FIXED_PRICE"?`/listing/${row.listing.slug}`:`/auctions/${row.listing.slug}`):null;
   return <article className={`conversation-inbox-row ${row.unread?"is-unread":""}`} key={row.id}>
    <Link href={`/messages/${row.id}`} className="conversation-inbox-main">
     <span className="conversation-thumb">{imageUrl?<Image src={imageUrl} alt={row.listings?.title??"Listing"} width={52} height={52} unoptimized />:<Package size={20}/>}</span>
     <span className="conversation-inbox-copy"><strong>{row.listings?.title??"Marketplace conversation"}</strong><span className="conversation-preview">{row.preview?.body??"No messages yet. Start the conversation."}</span><time dateTime={row.preview?.created_at??row.created_at}>{new Date(row.preview?.created_at??row.created_at).toLocaleString("en-PH",{dateStyle:"medium",timeStyle:"short"})}</time></span>
     {row.unread&&<span className="conversation-unread-dot" aria-label="Unread message"/>}
    </Link>
    <div className="conversation-inbox-actions">{href&&<Link className="text-link" href={href}>View listing</Link>}<Link className="ui-button ui-button-dark ui-button-sm" href={`/messages/${row.id}`}>Open conversation</Link></div>
   </article>;
  })}</div>:<div className="empty-state"><MessageCircle size={26}/>{message}<p><Link className="text-link" href="/browse">Browse listings</Link></p></div>}
 </main>;
}
