"use client";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { useState } from "react";
import { createClient } from "@/lib/supabase/client";
import { Button, Field, Input } from "@/components/ui";

export default function LoginPage(){
 const [email,setEmail]=useState("");const [password,setPassword]=useState("");const [message,setMessage]=useState("");const [busy,setBusy]=useState(false);
 const router=useRouter();
 async function signIn(e:React.FormEvent){e.preventDefault();setBusy(true);setMessage("");try{const supabase=createClient();const {error}=await supabase.auth.signInWithPassword({email,password});if(error)throw error;const next = new URLSearchParams(window.location.search).get("next");router.replace(next?.startsWith("/") && !next.startsWith("//") ? next : "/account");}catch(err){setMessage(err instanceof Error?err.message:"Sign in failed.");}finally{setBusy(false);}}
 return <main className="auth-wrap"><form className="auth-card" onSubmit={signIn}><span className="eyebrow">WELCOME BACK</span><h1>Sign in</h1><p>Access your bids, purchases and seller workspace.</p><Field label="Email address" htmlFor="login-email" required><Input id="login-email" type="email" required autoComplete="email" value={email} onChange={e=>setEmail(e.target.value)}/></Field><Field label="Password" htmlFor="login-password" required><Input id="login-password" type="password" required autoComplete="current-password" value={password} onChange={e=>setPassword(e.target.value)}/></Field><Button className="auth-submit" block={false} type="submit" disabled={busy} loading={busy}>Sign in</Button>{message&&<div className="form-message" role="alert">{message}</div>}<p style={{marginTop:20,fontSize:12}}>New here? <Link href="/register" className="text-link">Create an account</Link></p></form></main>;
}
