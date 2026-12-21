"use client";
import {useEffect,useRef,useState} from "react";
import {useRouter} from "next/navigation";
import {createClient} from "@/lib/supabase/client";
import {UploadCloud,X,Star,ImagePlus,Gavel,Tag,MapPin,CheckCircle2,AlertCircle} from "lucide-react";
import { PageHeader } from "@/components/ui";

type Category={id:string;name:string};
type Photo={file:File;url:string};
const field="w-full rounded-lg border border-slate-200 bg-white px-3.5 py-3 text-sm text-slate-900 outline-none focus:border-orange-500 focus:ring-2 focus:ring-orange-100";
const label="mb-2 block text-sm font-semibold text-slate-700";
const card="rounded-xl border border-slate-200 bg-white p-5 shadow-sm sm:p-6";
const money=(v:string)=>v?"₱"+Number(v).toLocaleString("en-PH"):"₱—";

export default function NewListingPage(){
 const router=useRouter(),inputRef=useRef<HTMLInputElement>(null);
 const [categories,setCategories]=useState<Category[]>([]);
 const [type,setType]=useState<"AUCTION"|"FIXED_PRICE">("AUCTION");
 const [title,setTitle]=useState(""),[description,setDescription]=useState(""),[condition,setCondition]=useState("USED");
 const [categoryId,setCategoryId]=useState(""),[city,setCity]=useState(""),[shipping,setShipping]=useState("Shipping and local pickup can be arranged.");
 const [price,setPrice]=useState(""),[increment,setIncrement]=useState("100"),[reserve,setReserve]=useState(""),[duration,setDuration]=useState("24"),[customDuration,setCustomDuration]=useState("24"),[offer,setOffer]=useState(false);
 const [photos,setPhotos]=useState<Photo[]>([]),[cover,setCover]=useState(0),[message,setMessage]=useState(""),[busy,setBusy]=useState(false);
 useEffect(()=>{const supabase=createClient();supabase.from("categories").select("id,name").eq("is_active",true).order("sort_order").then(({data})=>{setCategories((data??[]) as Category[]);if(data?.[0])setCategoryId(data[0].id);});const requested=new URLSearchParams(window.location.search).get("type");if(requested==="FIXED_PRICE")setType("FIXED_PRICE");},[]);
 function addFiles(list:FileList|File[]){const files=Array.from(list);const valid=files.filter(f=>/^image\/(jpeg|png|webp)$/.test(f.type)&&f.size<=8*1024*1024);if(valid.length!==files.length)setMessage("Use JPG, PNG or WebP photos up to 8 MB each.");const remaining=8-photos.length;if(valid.length>remaining)setMessage("A listing can contain up to 8 photos.");const added=valid.slice(0,remaining).map(file=>({file,url:URL.createObjectURL(file)}));setPhotos(old=>[...old,...added]);if(!photos.length&&added.length)setCover(0);}
 function removePhoto(i:number){URL.revokeObjectURL(photos[i].url);setPhotos(old=>old.filter((_,n)=>n!==i));setCover(old=>old===i?0:old>i?old-1:old);}
 async function save(draft:boolean){
  if(busy)return;
  if(!categories.length){setMessage("Categories are still loading.");return;}
  const durationHours=duration==="custom"?Number(customDuration):Number(duration);
  if(type==="AUCTION"&&(!Number.isInteger(durationHours)||durationHours<1||durationHours>720)){setMessage("Choose a custom auction duration from 1 to 720 hours.");return;}
  if(title.trim().length<8||description.trim().length<20||!categoryId||!city.trim()||!shipping.trim()||!price||Number(price)<=0){setMessage("Complete the required details and pricing before saving.");return;}
  if(!draft&&!photos.length){setMessage("Add at least one photo before submitting for review.");return;}
  setBusy(true);setMessage("");
  try{
   const supabase=createClient(),{data:{session}}=await supabase.auth.getSession();
   if(!session?.user){router.push("/login");return;}
   const now=new Date(),end=new Date(now.getTime()+durationHours*3600000);
   const listing={title:title.trim(),description:description.trim(),condition,category_id:categoryId,listing_type:type,location_city:city.trim(),shipping_details:shipping.trim(),quantity:1,...(type==="FIXED_PRICE"?{fixed_price_minor:Math.round(Number(price)*100),offer_enabled:offer}:{})};
   const auction=type==="FIXED_PRICE"?{}:{starts_at:now.toISOString(),ends_at:end.toISOString(),starting_price_minor:Math.round(Number(price)*100),min_increment_minor:Math.round(Number(increment)*100),...(reserve?{reserve_price_minor:Math.round(Number(reserve)*100)}:{})};
   const {data,error}=draft?await supabase.rpc("save_listing_draft",{p_listing:listing,p_auction:auction}):await supabase.rpc("create_listing_with_auction",{p_listing:listing,p_auction:auction});
   if(error)throw error;
   const listingId=data.listing_id as string;
   const ordered=[...photos];if(ordered.length){const first=ordered.splice(cover,1)[0];ordered.unshift(first);}
   for(let i=0;i<ordered.length;i++){
    const file=ordered[i].file,ext=file.name.split(".").pop()?.toLowerCase()||"jpg";
    const storagePath=session.user.id+"/"+listingId+"-"+Date.now()+"-"+i+"."+ext;
    const {error:uploadError}=await supabase.storage.from("listing-images").upload(storagePath,file,{upsert:false,contentType:file.type});
    if(uploadError)throw uploadError;
    const {error:imageError}=await supabase.rpc("attach_listing_image",{p_listing_id:listingId,p_storage_path:storagePath,p_alt_text:title,p_sort_order:i});
    if(imageError)throw imageError;
   }
   router.push("/seller");router.refresh();
  }catch(err){setMessage(err instanceof Error?err.message:"We couldn't save this listing.");}
  finally{setBusy(false);}
 }
 return <main className="page-shell pb-16">
  <PageHeader eyebrow="Seller workspace" title="Create a listing" description="Build a clear, trustworthy listing. Submissions are reviewed before they go live."/>
  <form onSubmit={e=>{e.preventDefault();void save(false);}} className="grid grid-cols-1 items-start gap-6 lg:grid-cols-12">
   <div className="space-y-5 lg:col-span-8">
    <section className={card}>
     <div className="mb-4 flex items-center justify-between gap-3"><div><h2 className="text-lg font-bold text-slate-900">Photos</h2><p className="mt-1 text-sm text-slate-500">Use clear photos of the actual item.</p></div><span className="rounded-full bg-slate-100 px-3 py-1 text-xs font-semibold text-slate-600">{photos.length}/8 photos</span></div>
     <input ref={inputRef} type="file" accept="image/jpeg,image/png,image/webp" multiple className="hidden" onChange={e=>{if(e.target.files)addFiles(e.target.files);e.currentTarget.value="";}}/>
     <button type="button" onClick={()=>inputRef.current?.click()} onDragOver={e=>e.preventDefault()} onDrop={e=>{e.preventDefault();addFiles(e.dataTransfer.files);}} className="flex min-h-[180px] w-full flex-col items-center justify-center rounded-lg border-2 border-dashed border-slate-300 bg-slate-50 px-5 py-7 text-center transition hover:border-orange-400 hover:bg-orange-50/40">
      <span className="mb-3 grid h-12 w-12 place-items-center rounded-full bg-orange-100 text-orange-600"><UploadCloud size={25}/></span><strong className="text-sm font-bold text-slate-800">Drag &amp; drop up to 8 photos, or click to browse</strong><span className="mt-1.5 text-xs text-slate-500">JPG, PNG or WebP · 8 MB max per photo · Choose a cover image below</span>
     </button>
     {!!photos.length&&<div className="mt-4 grid grid-cols-2 gap-3 sm:grid-cols-4">{photos.map((p,i)=><div key={p.url} className={"group relative overflow-hidden rounded-lg border bg-slate-50 "+(cover===i?"border-orange-500 ring-2 ring-orange-100":"border-slate-200")}><img src={p.url} alt={"Listing photo "+(i+1)} className="aspect-square w-full object-cover"/><button type="button" onClick={()=>removePhoto(i)} aria-label="Remove photo" className="absolute right-2 top-2 grid h-7 w-7 place-items-center rounded-full bg-slate-950/75 text-white hover:bg-red-600"><X size={14}/></button><button type="button" onClick={()=>setCover(i)} className={"absolute bottom-2 left-2 rounded-md px-2 py-1 text-[10px] font-bold "+(cover===i?"bg-orange-600 text-white":"bg-white/95 text-slate-700")}>{cover===i?<><Star size={10} className="mr-1 inline"/>COVER</>:"Set as cover"}</button></div>)}</div>}
    </section>
    <section className={card}><h2 className="mb-5 text-lg font-bold text-slate-900">Item details</h2><div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
     <div className="sm:col-span-2"><label className={label}>Title</label><input className={field} required minLength={8} maxLength={140} value={title} onChange={e=>setTitle(e.target.value)} placeholder="e.g. Vintage Seiko 5 Automatic Diver"/></div>
     <div><label className={label}>Category</label><select className={field} required value={categoryId} onChange={e=>setCategoryId(e.target.value)}><option value="">Choose a category</option>{categories.map(c=><option key={c.id} value={c.id}>{c.name}</option>)}</select></div>
     <div><label className={label}>Condition</label><select className={field} value={condition} onChange={e=>setCondition(e.target.value)}><option value="NEW">New</option><option value="LIKE_NEW">Like new</option><option value="USED">Used</option><option value="FOR_PARTS">For parts / not working</option></select></div>
     <div className="sm:col-span-2"><label className={label}>Description</label><textarea className={field+" min-h-36 resize-y"} required minLength={20} maxLength={10000} value={description} onChange={e=>setDescription(e.target.value)} placeholder="Describe condition, defects, accessories and repairs."/></div>
    </div></section>
    <section className={card}><h2 className="mb-4 text-lg font-bold text-slate-900">Format &amp; pricing</h2>
     <div className="mb-5 grid grid-cols-1 gap-3 sm:grid-cols-2">
      <button type="button" onClick={()=>setType("AUCTION")} className={"rounded-xl border-2 p-4 text-left "+(type==="AUCTION"?"border-orange-500 bg-orange-50":"border-slate-200 hover:border-slate-300")}><span className="mb-3 grid h-10 w-10 place-items-center rounded-lg bg-white text-orange-600 shadow-sm"><Gavel size={20}/></span><strong className="block text-sm font-bold text-slate-900">Timed Auction</strong><span className="mt-1 block text-xs text-slate-500">Buyers compete by placing bids before the timer ends.</span></button>
      <button type="button" onClick={()=>setType("FIXED_PRICE")} className={"rounded-xl border-2 p-4 text-left "+(type==="FIXED_PRICE"?"border-orange-500 bg-orange-50":"border-slate-200 hover:border-slate-300")}><span className="mb-3 grid h-10 w-10 place-items-center rounded-lg bg-white text-orange-600 shadow-sm"><Tag size={20}/></span><strong className="block text-sm font-bold text-slate-900">Fixed Price</strong><span className="mt-1 block text-xs text-slate-500">Set your asking price and optionally accept offers.</span></button>
     </div>
     <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
      <div><label className={label}>{type==="FIXED_PRICE"?"Asking price (₱)":"Starting price (₱)"}</label><input className={field} type="number" min="1" required value={price} onChange={e=>setPrice(e.target.value)} placeholder="0"/></div>
      {type==="AUCTION"&&<div><label className={label}>Min bid increment (₱)</label><input className={field} type="number" min="1" required value={increment} onChange={e=>setIncrement(e.target.value)}/></div>}
      {type==="AUCTION"&&<div><label className={label}>Duration</label><select className={field} value={duration} onChange={e=>setDuration(e.target.value)}><option value="6">6 hours</option><option value="12">12 hours</option><option value="24">24 hours</option><option value="48">2 days</option><option value="72">3 days</option><option value="168">7 days</option><option value="custom">Custom duration…</option></select>{duration==="custom"&&<div className="mt-2"><input className={field} type="number" inputMode="numeric" min="1" max="720" step="1" required value={customDuration} onChange={e=>setCustomDuration(e.target.value)} aria-label="Custom auction duration in hours" placeholder="Enter hours"/><p className="mt-1 text-xs text-slate-500">Enter 1–720 hours (up to 30 days).</p></div>}</div>}
      {type==="AUCTION"&&<div><label className={label}>Reserve price (optional, ₱)</label><input className={field} type="number" min="1" value={reserve} onChange={e=>setReserve(e.target.value)} placeholder="No reserve"/></div>}
      {type==="FIXED_PRICE"&&<label className="flex items-center gap-3 rounded-lg border border-slate-200 p-3 text-sm font-medium text-slate-700"><input type="checkbox" checked={offer} onChange={e=>setOffer(e.target.checked)} className="h-4 w-4 accent-orange-600"/>Accept Make an Offer</label>}
     </div>
    </section>
    <section className={card}><h2 className="mb-4 text-lg font-bold text-slate-900">Location &amp; delivery</h2><div className="grid grid-cols-1 gap-4 sm:grid-cols-2"><div><label className={label}>City / Municipality</label><div className="relative"><MapPin size={16} className="absolute left-3 top-3.5 text-slate-400"/><input className={field+" pl-9"} required value={city} onChange={e=>setCity(e.target.value)} placeholder="e.g. Quezon City"/></div></div><div><label className={label}>Shipping / pickup options</label><input className={field} required value={shipping} onChange={e=>setShipping(e.target.value)} placeholder="Courier, pickup, shipping fees…"/></div></div></section>
   </div>
   <aside className="space-y-4 lg:sticky lg:top-24 lg:col-span-4">
    <section className="overflow-hidden rounded-xl border border-slate-200 bg-white shadow-sm"><div className="border-b border-slate-100 px-5 py-4"><p className="text-xs font-bold uppercase tracking-wider text-slate-500">Live listing preview</p></div><div className="p-4">
     <div className="relative overflow-hidden rounded-lg bg-slate-100">{photos[cover]?<img src={photos[cover].url} alt="" className="aspect-[4/3] w-full object-cover"/>:<div className="flex aspect-[4/3] flex-col items-center justify-center text-slate-400"><ImagePlus size={34}/><span className="mt-2 text-xs">Your cover photo appears here</span></div>}<span className="absolute left-3 top-3 rounded-md bg-slate-950/80 px-2 py-1 text-[10px] font-bold uppercase text-white">{type==="AUCTION"?"Timed auction":"Fixed price"}</span></div>
     <p className="mt-4 text-[11px] font-semibold uppercase tracking-wide text-slate-400">{categories.find(c=>c.id===categoryId)?.name||"Category"}</p><h3 className="mt-1 line-clamp-2 min-h-12 text-base font-bold text-slate-900">{title||"Your listing title"}</h3>
     <div className="mt-4 flex items-end justify-between border-t border-slate-100 pt-3"><div><p className="text-[11px] text-slate-500">{type==="AUCTION"?"Starting price":"Asking price"}</p><strong className="text-xl font-extrabold tabular-nums text-slate-900">{money(price)}</strong></div>{type==="AUCTION"&&<span className="text-xs text-slate-500">{duration==="custom"?`${customDuration}h custom`:duration+"h"} duration</span>}</div><p className="mt-3 text-xs text-slate-500">{city||"Your city"} · {condition.replaceAll("_"," ")}</p>
    </div></section>
    <section className="rounded-xl border border-slate-200 bg-white p-5 shadow-sm">
     <button type="submit" disabled={busy||!categories.length} className="w-full rounded-lg bg-orange-600 px-4 py-3.5 text-sm font-bold text-white hover:bg-orange-700 disabled:opacity-60">{busy?"Saving…":"Submit for review"}</button>
     <button type="button" onClick={()=>void save(true)} disabled={busy||!categories.length} className="mt-2 w-full rounded-lg border border-slate-300 px-4 py-3 text-sm font-bold text-slate-700 hover:bg-slate-50 disabled:opacity-60">Save as draft</button>
     <div className="mt-5 border-t border-slate-100 pt-4"><h3 className="text-sm font-bold text-slate-900">Before you publish</h3><ul className="mt-3 space-y-2.5 text-xs leading-relaxed text-slate-600"><li className="flex gap-2"><CheckCircle2 size={15} className="shrink-0 text-emerald-600"/>Use clear photos that show the actual item.</li><li className="flex gap-2"><CheckCircle2 size={15} className="shrink-0 text-emerald-600"/>Disclose defects, wear and missing accessories.</li><li className="flex gap-2"><CheckCircle2 size={15} className="shrink-0 text-emerald-600"/>Confirm price and delivery details.</li></ul></div>
     {message&&<p role="status" className="mt-4 flex gap-2 rounded-lg bg-amber-50 p-3 text-xs leading-relaxed text-amber-800"><AlertCircle size={15} className="shrink-0"/>{message}</p>}
    </section>
   </aside>
  </form>
 </main>;
}