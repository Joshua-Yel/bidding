"use client";
import { useEffect,useState } from "react";
import { useParams } from "next/navigation";
import { createClient } from "@/lib/supabase/client";

type MessageRow={id:string;sender_id:string;body:string;created_at:string};
export default function ConversationPage(){
 const params=useParams<{conversationId:string}>();const id=params.conversationId;
 const [userId,setUserId]=useState("");const [title,setTitle]=useState("Conversation");const [rows,setRows]=useState<MessageRow[]>([]);const [body,setBody]=useState("");const [message,setMessage]=useState("Loading messages…");const [busy,setBusy]=useState(false);
 async function load(){const supabase=createClient();const {data:{user}}=await supabase.auth.getUser();if(!user){setMessage("Your session could not be verified. Refresh the page or sign in again.");return;}setUserId(user.id);const [conversation,messages]=await Promise.all([supabase.from("conversations").select("id,listings(title)").eq("id",id).single(),supabase.from("messages").select("id,sender_id,body,created_at").eq("conversation_id",id).order("created_at")]);if(conversation.error){setMessage(conversation.error.message);return;}setTitle((conversation.data as unknown as {listings?:{title?:string}|null})?.listings?.title??"Listing conversation");if(messages.error)setMessage(messages.error.message);else{setRows(messages.data??[]);setMessage(messages.data?.length?"":"No messages yet. Start the conversation.");}}
 useEffect(()=>{load().catch(e=>setMessage(e.message));},[id]);
 async function send(e:React.FormEvent){e.preventDefault();if(!body.trim())return;setBusy(true);try{const supabase=createClient();const {error}=await supabase.from("messages").insert({conversation_id:id,sender_id:userId,body:body.trim()});if(error)throw error;setBody("");await load();}catch(e){setMessage(e instanceof Error?e.message:"Message could not be sent.");}finally{setBusy(false);}}
 return <main className="page-shell"><div className="page-heading"><span className="eyebrow">MESSAGES</span><h1>{title}</h1><p>Keep listing and transaction conversations on the platform.</p></div><section className="conversation-panel"><div className="message-list">{rows.map(row=><article key={row.id} className={row.sender_id===userId?"message-bubble own":"message-bubble"}><p>{row.body}</p><small>{new Date(row.created_at).toLocaleString("en-PH",{dateStyle:"medium",timeStyle:"short"})}</small></article>)}</div><p className="form-message">{message}</p><form className="message-compose" onSubmit={send}><textarea value={body} onChange={e=>setBody(e.target.value)} rows={2} maxLength={5000} placeholder="Write a message…" required/><button className="button button-dark" disabled={busy||!body.trim()}>{busy?"Sending…":"Send message"}</button></form></section></main>;
}
