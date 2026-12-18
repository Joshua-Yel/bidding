"use client";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { useState } from "react";
import { createClient } from "@/lib/supabase/client";

export default function RegisterPage(){
 const [name,setName]=useState("");const [email,setEmail]=useState("");const [password,setPassword]=useState("");const [message,setMessage]=useState("");const [busy,setBusy]=useState(false);
 const router=useRouter();
 async function register(e:React.FormEvent){e.preventDefault();setBusy(true);setMessage("");try{const supabase=createClient();const {data,error}=await supabase.auth.signUp({email,password,options:{data:{full_name:name}}});if(error)throw error;if(data.session){await supabase.auth.getUser();router.refresh();router.push("/account");}else{setMessage("Account created. Check your email to confirm your address, then sign in.");}}catch(err){setMessage(err instanceof Error?err.message:"Registration failed.");}finally{setBusy(false);}}
 return <main className="auth-wrap"><form className="auth-card" onSubmit={register}><span className="eyebrow">JOIN THE MARKETPLACE</span><h1>Create an account</h1><p>One account for buying, bidding and selling.</p><label>Full name</label><input required value={name} onChange={e=>setName(e.target.value)}/><label>Email address</label><input type="email" required value={email} onChange={e=>setEmail(e.target.value)}/><label>Password</label><input type="password" minLength={8} required value={password} onChange={e=>setPassword(e.target.value)}/><button className="button button-dark" type="submit" disabled={busy}>{busy?"Creating account…":"Create account"}</button>{message&&<div className="form-message">{message}</div>}<p style={{marginTop:20,fontSize:12}}>Already registered? <Link href="/login" className="text-link">Sign in</Link></p></form></main>;
}
