"use client";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { useState } from "react";
import { createClient } from "@/lib/supabase/client";

export default function LoginPage(){
 const [email,setEmail]=useState("");const [password,setPassword]=useState("");const [message,setMessage]=useState("");const [busy,setBusy]=useState(false);
 const router=useRouter();
 async function signIn(e:React.FormEvent){e.preventDefault();setBusy(true);setMessage("");try{const supabase=createClient();const {error}=await supabase.auth.signInWithPassword({email,password});if(error)throw error;await supabase.auth.getUser();router.refresh();const next = new URLSearchParams(window.location.search).get("next");router.push(next?.startsWith("/") && !next.startsWith("//") ? next : "/account");}catch(err){setMessage(err instanceof Error?err.message:"Sign in failed.");}finally{setBusy(false);}}
 return <main className="auth-wrap"><form className="auth-card" onSubmit={signIn}><span className="eyebrow">WELCOME BACK</span><h1>Sign in</h1><p>Access your bids, purchases and seller workspace.</p><label>Email address</label><input type="email" required value={email} onChange={e=>setEmail(e.target.value)}/><label>Password</label><input type="password" required value={password} onChange={e=>setPassword(e.target.value)}/><button className="button button-dark" type="submit" disabled={busy}>{busy?"Signing in…":"Sign in"}</button>{message&&<div className="form-message">{message}</div>}<p style={{marginTop:20,fontSize:12}}>New here? <Link href="/register" className="text-link">Create an account</Link></p></form></main>;
}
