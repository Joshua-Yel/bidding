"use client";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { useState } from "react";
import { createClient } from "@/lib/supabase/client";
import { Button, Field, Input } from "@/components/ui";

export default function RegisterPage(){
 const [name,setName]=useState("");const [email,setEmail]=useState("");const [password,setPassword]=useState("");const [message,setMessage]=useState("");const [busy,setBusy]=useState(false);
 const router=useRouter();
 async function register(e:React.FormEvent){e.preventDefault();setBusy(true);setMessage("");try{const supabase=createClient();const {data,error}=await supabase.auth.signUp({email,password,options:{data:{full_name:name}}});if(error)throw error;if(data.session){router.replace("/account");}else{setMessage("Account created. Check your email to confirm your address, then sign in.");}}catch(err){setMessage(err instanceof Error?err.message:"Registration failed.");}finally{setBusy(false);}}
 return <main className="auth-wrap"><form className="auth-card" onSubmit={register}><span className="eyebrow">JOIN THE MARKETPLACE</span><h1>Create an account</h1><p>One account for buying, bidding and selling.</p><Field label="Full name" htmlFor="register-name" required><Input id="register-name" required autoComplete="name" value={name} onChange={e=>setName(e.target.value)}/></Field><Field label="Email address" htmlFor="register-email" required><Input id="register-email" type="email" required autoComplete="email" value={email} onChange={e=>setEmail(e.target.value)}/></Field><Field label="Password" htmlFor="register-password" required help="Use at least 8 characters."><Input id="register-password" type="password" minLength={8} required autoComplete="new-password" value={password} onChange={e=>setPassword(e.target.value)}/></Field><Button className="auth-submit" type="submit" disabled={busy} loading={busy}>Create account</Button>{message&&<div className="form-message" role="alert">{message}</div>}<p style={{marginTop:20,fontSize:12}}>Already registered? <Link href="/login" className="text-link">Sign in</Link></p></form></main>;
}
