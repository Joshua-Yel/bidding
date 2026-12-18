"use client";
import Link from "next/link";
import { useEffect,useState } from "react";
import { createClient } from "@/lib/supabase/client";
type UserInfo={email?:string;id:string};
export default function AccountPage(){
 const [user,setUser]=useState<UserInfo|null>(null);const [loading,setLoading]=useState(true);
 useEffect(()=>{let active=true;try{const supabase=createClient();supabase.auth.getUser().then(({data})=>{if(active){setUser(data.user?{id:data.user.id,email:data.user.email}:null);setLoading(false);}});}catch{setLoading(false);}return()=>{active=false};},[]);
 if(loading)return <main className="page-shell"><div className="page-heading"><h1>Your account</h1></div><p>Loading account…</p></main>;
 if(!user)return <main className="page-shell"><div className="page-heading"><span className="eyebrow">YOUR MARKETPLACE</span><h1>Sign in to continue</h1><p>Manage your bids, purchases and listings in one place.</p></div><Link className="button button-dark" href="/login">Sign in</Link></main>;
 return <main className="page-shell"><div className="page-heading"><span className="eyebrow">ACCOUNT</span><h1>Welcome back</h1><p>{user.email}</p></div><div className="account-grid"><Link href="/account/bids"><strong>Your bids</strong><span>Track auctions you have entered.</span></Link><Link href="/account/orders"><strong>Orders and purchases</strong><span>View payment and delivery updates.</span></Link><Link href="/account/offers"><strong>Offers</strong><span>Review seller counteroffers on items you want.</span></Link><Link href="/account/successor-offers"><strong>Second-chance invitations</strong><span>Respond if a seller invites you after a winner does not pay.</span></Link><Link href="/messages"><strong>Messages</strong><span>Continue private seller conversations.</span></Link><Link href="/seller"><strong>Seller workspace</strong><span>Manage your listings and sales.</span></Link><Link href="/watchlist"><strong>Watchlist</strong><span>Return to items you saved.</span></Link></div></main>;
}
