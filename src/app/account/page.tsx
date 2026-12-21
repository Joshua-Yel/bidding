"use client";
import Link from "next/link";
import { useEffect,useState } from "react";
import { createClient } from "@/lib/supabase/client";
import { PageHeader } from "@/components/ui";
type UserInfo={email?:string;id:string};
export default function AccountPage(){
 const [user,setUser]=useState<UserInfo|null>(null);const [loading,setLoading]=useState(true);
 useEffect(()=>{let active=true;try{const supabase=createClient();supabase.auth.getSession().then(({data})=>{const currentUser=data.session?.user;if(active){setUser(currentUser?{id:currentUser.id,email:currentUser.email}:null);setLoading(false);}});}catch{setLoading(false);}return()=>{active=false};},[]);
 if(loading)return <main className="page-shell"><div className="page-heading"><h1>Your account</h1></div><p>Loading account…</p></main>;
 if(!user)return <main className="page-shell"><div className="page-heading"><h1>Verifying your account…</h1></div></main>;
 return <main className="page-shell"><PageHeader eyebrow="Account" title="Welcome back" description={user.email}/><div className="account-grid"><Link href="/account/bids"><strong>Your bids</strong><span>Track auctions you have entered.</span></Link><Link href="/account/orders"><strong>Orders and purchases</strong><span>View payment and delivery updates.</span></Link><Link href="/account/offers"><strong>Offers</strong><span>Review seller counteroffers on items you want.</span></Link><Link href="/account/successor-offers"><strong>Second-chance invitations</strong><span>Respond if a seller invites you after a winner does not pay.</span></Link><Link href="/messages"><strong>Messages</strong><span>Continue private seller conversations.</span></Link><Link href="/seller"><strong>Seller workspace</strong><span>Manage your listings and sales.</span></Link><Link href="/watchlist"><strong>Watchlist</strong><span>Return to items you saved.</span></Link></div></main>;
}
