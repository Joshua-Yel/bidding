"use client";
import Link from "next/link";
import { useState } from "react";
import { createClient } from "@/lib/supabase/client";

export default function RegisterPage(){
 const [name,setName]=useState("");const [email,setEmail]=useState("");const [password,setPassword]=useState("");const [message,setMessage]=useState("");
 async function register(e:React.FormEvent){e.preventDefault();try{const supabase=createClient();const {error}=await supabase.auth.signUp({email,password,options:{data:{full_name:name}}});if(error)throw error;setMessage("Check your email to confirm your account.");}catch(err){setMessage(err instanceof Error?err.message:"Registration failed.");}}
 return <main className="auth-wrap"><form className="auth-card" onSubmit={register}><span className="eyebrow">JOIN THE MARKETPLACE</span><h1>Create an account</h1><p>One account for buying, bidding and selling.</p><label>Full name</label><input required value={name} onChange={e=>setName(e.target.value)}/><label>Email address</label><input type="email" required value={email} onChange={e=>setEmail(e.target.value)}/><label>Password</label><input type="password" minLength={8} required value={password} onChange={e=>setPassword(e.target.value)}/><button className="button button-dark" type="submit">Create account</button>{message&&<div className="form-message">{message}</div>}<p style={{marginTop:20,fontSize:12}}>Already registered? <Link href="/login" className="text-link">Sign in</Link></p></form></main>;
}
