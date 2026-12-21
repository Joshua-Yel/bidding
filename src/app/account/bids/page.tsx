"use client";
import Link from "next/link";
import { useEffect,useState } from "react";
import { createClient } from "@/lib/supabase/client";
import { PageHeader } from "@/components/ui";

type AuctionRelation={id:string;listing_id:string;ends_at:string;status:string;current_price_minor:number;bid_count:number;listings:{title:string;slug:string}|null}|{id:string;listing_id:string;ends_at:string;status:string;current_price_minor:number;bid_count:number;listings:{title:string;slug:string}|null}[]|null;
type BidRow={id:string;amount_minor:number;accepted_at:string;auctions:AuctionRelation};
type OrderRow={id:string;auction_id:string;status:string;payment_due_at:string|null};
type AuctionOrder=Record<string,OrderRow>;
const auctionFor=(value:AuctionRelation)=>Array.isArray(value)?value[0]:value;
const peso=(value:number)=>"₱"+(value/100).toLocaleString("en-PH",{minimumFractionDigits:2,maximumFractionDigits:2});

export default function MyBids(){
 const [rows,setRows]=useState<BidRow[]>([]);
 const [orders,setOrders]=useState<AuctionOrder>({});
 const [message,setMessage]=useState("Loading your bids…");
 useEffect(()=>{let live=true;(async()=>{const supabase=createClient();const {data:{session}}=await supabase.auth.getSession();const user=session?.user;if(!user){if(live)setMessage("Sign in to track your bids.");return;}
 const [{data,error},{data:orderRows,error:orderError}]=await Promise.all([
  supabase.from("bids").select("id,amount_minor,accepted_at,auctions(id,listing_id,ends_at,status,current_price_minor,bid_count,listings(title,slug))").eq("bidder_id",user.id).order("accepted_at",{ascending:false}),
  supabase.from("orders").select("id,auction_id,status,payment_due_at").eq("buyer_id",user.id).not("auction_id","is",null)
 ]);
 if(!live)return;if(error){setMessage(error.message);return;}if(orderError){setMessage(orderError.message);return;}
 const map:AuctionOrder={};for(const order of (orderRows??[]) as OrderRow[])map[order.auction_id]=order;
 setRows((data??[]) as unknown as BidRow[]);setOrders(map);setMessage(data?.length?"":"You have not placed any bids yet.");
 })().catch(error=>{if(live)setMessage(error instanceof Error?error.message:"Could not load your bids.");});return()=>{live=false;};},[]);
 return <main className="page-shell"><PageHeader eyebrow="Buyer workspace" title="Your bids" description="Track each auction, see whether you are leading, and continue to payment if you win."/>{rows.length?<div className="seller-list">{rows.map(row=>{const auction=auctionFor(row.auctions);const order=auction?orders[auction.id]:undefined;const title=auction?.listings?.title??"Auction listing";const slug=auction?.listings?.slug;const won=!!order;const live=["ACTIVE","SCHEDULED"].includes(auction?.status??"");const outcome=live?(auction?.status==="SCHEDULED"?"Scheduled":"Auction in progress"):won?(order?.status==="PENDING_PAYMENT"?"You won — payment required":order?.status.replaceAll("_"," ")):auction?.status==="AWAITING_PAYMENT"?"Auction ended — another bidder won":auction?.status==="RESOLUTION_REQUIRED"?"Seller is reviewing the unpaid winning bid":auction?.status==="NO_SALE"?"Ended without a sale":auction?.status?.replaceAll("_"," ")??"Status unavailable";
 return <div key={row.id}><strong>{title}</strong><span>Your bid: {peso(row.amount_minor)} · Current price: {peso(auction?.current_price_minor??row.amount_minor)}</span><span>{outcome}{order?.payment_due_at&&order.status==="PENDING_PAYMENT"?" · Pay by "+new Date(order.payment_due_at).toLocaleString("en-PH"):""}</span><div className="watchlist-actions">{slug&&<Link className="text-link" href={"/auctions/"+slug}>View auction</Link>}{order&&<Link className="text-link" href="/account/orders">{order.status==="PENDING_PAYMENT"?"Continue to payment":"View order"}</Link>}{auction?.status==="RESOLUTION_REQUIRED"&&<Link className="text-link" href="/account/successor-offers">Check second-chance offers</Link>}</div></div>;
 })}</div>:<div className="empty-state">{message}<p><Link className="text-link" href="/auctions">Browse auctions</Link></p></div>}</main>;
}
