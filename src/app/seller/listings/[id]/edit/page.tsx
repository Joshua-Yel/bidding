"use client";
import {useEffect,useState} from "react";
import {useParams,useRouter} from "next/navigation";
import Link from "next/link";
import {createClient} from "@/lib/supabase/client";
export default function EditSellerListing(){
 const params=useParams<{id:string}>(),router=useRouter();
 const [form,setForm]=useState({title:"",description:"",condition:"USED",location_city:"",shipping_details:""});
 const [loading,setLoading]=useState(true),[busy,setBusy]=useState(false),[message,setMessage]=useState(""),[status,setStatus]=useState("DRAFT");
 useEffect(()=>{const supabase=createClient();supabase.from("listings").select("title,description,condition,location_city,shipping_details,status").eq("id",params.id).single().then(({data,error})=>{if(error||!data)setMessage(error?.message||"Listing not found.");else if(!["DRAFT","PENDING_REVIEW"].includes(data.status))setMessage("Only drafts and listings awaiting review can be edited.");else {setStatus(data.status);setForm({title:data.title,description:data.description,condition:data.condition,location_city:data.location_city,shipping_details:data.shipping_details});}setLoading(false);});},[params.id]);
 const update=(key:keyof typeof form,value:string)=>setForm(old=>({...old,[key]:value}));
 async function submit(e:React.FormEvent){e.preventDefault();setBusy(true);const {error}=await createClient().from("listings").update(form).eq("id",params.id);setBusy(false);if(error)setMessage(error.message);else router.push("/seller");}
 async function submitDraft(){setBusy(true);const {error}=await createClient().from("listings").update({...form,status:"PENDING_REVIEW"}).eq("id",params.id).eq("status","DRAFT");setBusy(false);if(error)setMessage(error.message);else router.push("/seller");}
 const input="mt-2 w-full rounded-lg border border-slate-200 px-3 py-3 text-sm outline-none focus:border-orange-500";
 return <main className="page-shell max-w-3xl pb-16"><div className="page-heading"><span className="eyebrow">SELLER WORKSPACE</span><h1>Edit listing</h1><p>Update your draft or listing currently awaiting review.</p></div>{loading?<p className="py-12 text-sm text-slate-500">Loading listing…</p>:<form onSubmit={submit} className="mt-6 space-y-4 rounded-xl border border-slate-200 bg-white p-5 shadow-sm">
  <label className="block text-sm font-semibold">Title<input required minLength={8} maxLength={140} className={input} value={form.title} onChange={e=>update("title",e.target.value)}/></label>
  <label className="block text-sm font-semibold">Description<textarea required minLength={20} maxLength={10000} rows={6} className={input} value={form.description} onChange={e=>update("description",e.target.value)}/></label>
  <label className="block text-sm font-semibold">Condition<select className={input} value={form.condition} onChange={e=>update("condition",e.target.value)}><option value="NEW">New</option><option value="LIKE_NEW">Like new</option><option value="USED">Used</option><option value="FOR_PARTS">For parts / not working</option></select></label>
  <label className="block text-sm font-semibold">City / Municipality<input required className={input} value={form.location_city} onChange={e=>update("location_city",e.target.value)}/></label>
  <label className="block text-sm font-semibold">Shipping / pickup details<textarea required rows={3} className={input} value={form.shipping_details} onChange={e=>update("shipping_details",e.target.value)}/></label>
  {message&&<p role="status" className="rounded-lg bg-amber-50 p-3 text-sm text-amber-800">{message}</p>}
  <div className="flex justify-end gap-2"><Link href="/seller" className="rounded-lg border border-slate-300 px-4 py-3 text-sm font-semibold">Cancel</Link><button disabled={busy||!!message} className="rounded-lg bg-slate-900 px-5 py-3 text-sm font-bold text-white disabled:opacity-50">{busy?"Saving…":"Save changes"}</button>{status==="DRAFT"&&<button type="button" disabled={busy||!!message} onClick={()=>void submitDraft()} className="rounded-lg bg-orange-600 px-5 py-3 text-sm font-bold text-white disabled:opacity-50">Submit for review</button>}</div>
 </form>}</main>;
}