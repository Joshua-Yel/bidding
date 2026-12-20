"use client";
import Link from "next/link";
import {useEffect,useMemo,useState} from "react";
import {createClient} from "@/lib/supabase/client";
import {Activity,Clock3,Gavel,Package,Plus,Eye,Pencil,MoreHorizontal,Copy,Trash2,XCircle,AlertCircle,ChevronRight} from "lucide-react";
type Row={id:string;slug:string;title:string;status:string;listing_type:string;created_at:string;fixed_price_minor:number|null;listing_images:{storage_path:string;sort_order:number}[];auctions:{current_price_minor:number;starting_price_minor:number;bid_count:number}|{current_price_minor:number;starting_price_minor:number;bid_count:number}[]|null};
type Filter="ALL"|"PENDING_REVIEW"|"ACTIVE"|"DRAFT"|"ENDED"|"REJECTED";
const tabs:{id:Filter;label:string}[]=[{id:"ALL",label:"All"},{id:"PENDING_REVIEW",label:"Pending Review"},{id:"ACTIVE",label:"Active"},{id:"DRAFT",label:"Drafts"},{id:"ENDED",label:"Ended / Sold"},{id:"REJECTED",label:"Rejected"}];
const peso=(v:number)=>"₱"+(v/100).toLocaleString("en-PH",{maximumFractionDigits:0});
const auctionFor=(item:Row)=>Array.isArray(item.auctions)?item.auctions[0]:item.auctions;
const statusText=(s:string)=>s==="PENDING_REVIEW"?"Pending review":s==="ACTIVE"?"Active":s==="DRAFT"?"Draft":s==="REJECTED"?"Rejected":s==="SOLD"?"Sold":s==="ENDED"?"Ended":s.replaceAll("_"," ").toLowerCase();
const statusStyle=(s:string)=>s==="PENDING_REVIEW"?"bg-amber-50 text-amber-700":s==="ACTIVE"?"bg-emerald-50 text-emerald-700":s==="DRAFT"?"bg-slate-100 text-slate-600":s==="REJECTED"?"bg-rose-50 text-rose-700":"bg-blue-50 text-blue-700";

export default function SellerHome(){
 const [items,setItems]=useState<Row[]>([]),[orders,setOrders]=useState(0),[filter,setFilter]=useState<Filter>("ALL"),[loading,setLoading]=useState(true),[message,setMessage]=useState(""),[busyId,setBusyId]=useState("");
 async function load(){
  setLoading(true);setMessage("");const supabase=createClient();const {data:{session}}=await supabase.auth.getSession();
  if(!session?.user){setMessage("Please sign in to view your seller workspace.");setLoading(false);return;}
  const [listings,shipments]=await Promise.all([
   supabase.from("listings").select("id,slug,title,status,listing_type,created_at,fixed_price_minor,listing_images(storage_path,sort_order),auctions(current_price_minor,starting_price_minor,bid_count)").eq("seller_id",session.user.id).order("created_at",{ascending:false}),
   supabase.from("orders").select("id",{count:"exact",head:true}).eq("seller_id",session.user.id).in("status",["PAID","PREPARING"])
  ]);
  if(listings.error)setMessage(listings.error.message);setItems((listings.data??[]) as unknown as Row[]);setOrders(shipments.count??0);setLoading(false);
 }
 useEffect(()=>{let active=true;const supabase=createClient();void load();const channel=supabase.channel("seller-auction-dashboard").on("postgres_changes",{event:"UPDATE",schema:"public",table:"auctions"},()=>{if(active)void load();}).subscribe();return()=>{active=false;void supabase.removeChannel(channel);};},[]);
 const filtered=useMemo(()=>items.filter(x=>filter==="ALL"||(filter==="ENDED"?["ENDED","SOLD","UNSOLD"].includes(x.status):x.status===filter)),[items,filter]);
 const stats=[
  {label:"Active auctions",value:items.filter(x=>x.status==="ACTIVE"&&x.listing_type!=="FIXED_PRICE").length,icon:Activity,color:"text-emerald-600",bg:"bg-emerald-50"},
  {label:"Pending review",value:items.filter(x=>x.status==="PENDING_REVIEW").length,icon:Clock3,color:"text-amber-600",bg:"bg-amber-50"},
  {label:"Total bids",value:items.reduce((n,x)=>n+(auctionFor(x)?.bid_count??0),0),icon:Gavel,color:"text-blue-600",bg:"bg-blue-50"},
  {label:"Orders to ship",value:orders,icon:Package,color:"text-violet-600",bg:"bg-violet-50"}
 ];
 async function action(item:Row,kind:"withdraw"|"delete"|"duplicate"){
  if(kind==="delete"&&!window.confirm("Delete this draft permanently?"))return;
  if(kind==="withdraw"&&!window.confirm("Withdraw this listing from review? It will return to Drafts."))return;
  setBusyId(item.id);setMessage("");const supabase=createClient();
  const {error}=await supabase.rpc(kind==="withdraw"?"seller_withdraw_listing":kind==="delete"?"seller_delete_draft":"seller_duplicate_listing",{p_listing_id:item.id});
  if(error)setMessage(error.message);else await load();setBusyId("");
 }
 return <main className="page-shell pb-16">
  <div className="mb-7 flex flex-wrap items-end justify-between gap-4"><div className="page-heading mb-0"><span className="eyebrow">SELLER WORKSPACE</span><h1>Your listings</h1><p>Keep track of your listings, bids and orders in one place.</p></div><div className="flex gap-2"><Link href="/seller/orders" className="rounded-lg border border-slate-300 px-4 py-2.5 text-sm font-semibold text-slate-700 hover:bg-white">Orders</Link><Link href="/seller/listings/new" className="inline-flex items-center gap-2 rounded-lg bg-slate-900 px-4 py-2.5 text-sm font-bold text-white hover:bg-slate-700"><Plus size={16}/>Create listing</Link></div></div>
  <section className="mb-7 grid grid-cols-2 gap-3 lg:grid-cols-4">{stats.map(s=><article key={s.label} className="rounded-xl border border-slate-200 bg-white p-4 shadow-sm"><div className="flex items-center justify-between"><span className="text-xs font-semibold text-slate-500">{s.label}</span><span className={"grid h-8 w-8 place-items-center rounded-lg "+s.bg}><s.icon size={16} className={s.color}/></span></div><strong className="mt-2 block text-2xl font-extrabold tabular-nums text-slate-900">{s.value}</strong></article>)}</section>
  <div className="mb-4 flex gap-1 overflow-x-auto border-b border-slate-200">{tabs.map(t=><button key={t.id} onClick={()=>setFilter(t.id)} className={"shrink-0 border-b-2 px-3 py-3 text-sm font-semibold "+(filter===t.id?"border-orange-600 text-orange-700":"border-transparent text-slate-500 hover:text-slate-900")}>{t.label}<span className="ml-2 text-xs text-slate-400">{t.id==="ALL"?items.length:t.id==="ENDED"?items.filter(x=>["ENDED","SOLD","UNSOLD"].includes(x.status)).length:items.filter(x=>x.status===t.id).length}</span></button>)}</div>
  {filter==="PENDING_REVIEW"&&<div className="mb-4 flex gap-3 rounded-xl border border-amber-200 bg-amber-50 p-4 text-sm text-amber-900"><AlertCircle size={19} className="mt-0.5 shrink-0"/><div><strong className="font-bold">Your listings are awaiting moderation.</strong><p className="mt-1 text-xs leading-relaxed text-amber-800">Submitted listings are checked for accuracy and marketplace policy compliance before buyers can see them. You can edit a pending listing or withdraw it back to Drafts while it is under review.</p></div></div>}
  {message&&<p role="status" className="mb-4 rounded-lg bg-rose-50 p-3 text-sm text-rose-700">{message}</p>}
  <section className="overflow-hidden rounded-xl border border-slate-200 bg-white shadow-sm">
   {loading?<div className="p-12 text-center text-sm text-slate-500">Loading your seller workspace…</div>:filtered.length===0?<div className="px-6 py-14 text-center"><div className="mx-auto grid h-12 w-12 place-items-center rounded-full bg-slate-100 text-slate-500"><Package size={21}/></div><h2 className="mt-4 font-bold text-slate-900">{filter==="ALL"?"No listings yet":"No listings in this status"}</h2><p className="mt-1 text-sm text-slate-500">Create a listing to start selling on Bid.</p><Link href="/seller/listings/new" className="mt-4 inline-flex items-center gap-2 rounded-lg bg-orange-600 px-4 py-2.5 text-sm font-bold text-white">Create a listing<ChevronRight size={15}/></Link></div>:
   <div className="divide-y divide-slate-100">{filtered.map(item=>{
    const auction=auctionFor(item),image=item.listing_images?.slice().sort((a,b)=>a.sort_order-b.sort_order)[0]?.storage_path;
    const supabase=createClient(),url=image?supabase.storage.from("listing-images").getPublicUrl(image).data.publicUrl:"";
    const amount=item.listing_type==="FIXED_PRICE"?item.fixed_price_minor??0:auction?.current_price_minor??auction?.starting_price_minor??0;
    const detail="/seller/listings/"+item.id;
    return <article key={item.id} className="flex flex-col gap-4 p-4 sm:flex-row sm:items-center sm:gap-5 sm:px-5">
     <Link href={detail} className="h-20 w-20 shrink-0 overflow-hidden rounded-lg bg-slate-100">{url?<img src={url} alt="" className="h-full w-full object-cover"/>:<div className="grid h-full w-full place-items-center text-slate-300"><Package size={24}/></div>}</Link>
     <div className="min-w-0 flex-1"><div className="flex flex-wrap items-center gap-2"><span className={"rounded px-2 py-1 text-[9px] font-extrabold tracking-wide "+(item.listing_type==="FIXED_PRICE"?"bg-slate-100 text-slate-600":"bg-orange-50 text-orange-700")}>{item.listing_type==="FIXED_PRICE"?"FIXED PRICE":"AUCTION"}</span><span className={"rounded-full px-2.5 py-1 text-[10px] font-bold uppercase tracking-wide "+statusStyle(item.status)}>{statusText(item.status)}</span></div>
      <Link href={detail} className="mt-2 block truncate text-sm font-bold text-slate-900 hover:text-orange-700">{item.title}</Link>
      <div className="mt-1.5 flex flex-wrap items-center gap-x-3 gap-y-1 text-xs text-slate-500"><span className="font-bold tabular-nums text-slate-900">{item.listing_type==="FIXED_PRICE"?peso(amount):"Start "+peso(auction?.starting_price_minor??0)+" · Current "+peso(auction?.current_price_minor??0)}</span>{item.listing_type!=="FIXED_PRICE"&&<span>{auction?.bid_count??0} bids</span>}<span>Created {new Date(item.created_at).toLocaleDateString("en-PH",{day:"numeric",month:"short",year:"numeric"})}</span></div>
     </div>
     <div className="flex shrink-0 items-center gap-2"><Link href={detail} className="inline-flex h-9 items-center gap-1.5 rounded-lg border border-slate-200 px-2.5 text-xs font-semibold text-slate-600 hover:bg-slate-50"><Eye size={15}/><span>View</span></Link>
      {(item.status==="DRAFT"||item.status==="PENDING_REVIEW")&&<Link href={"/seller/listings/"+item.id+"/edit"} className="inline-flex h-9 items-center gap-1.5 rounded-lg border border-slate-200 px-2.5 text-xs font-semibold text-slate-600 hover:bg-slate-50"><Pencil size={15}/><span>Edit</span></Link>}
      <details className="relative"><summary aria-label="More listing actions" className="inline-flex h-9 cursor-pointer list-none items-center gap-1 rounded-lg border border-slate-200 px-2.5 text-xs font-semibold text-slate-600 hover:bg-slate-50"><MoreHorizontal size={16}/><span>More</span></summary><div className="absolute right-0 z-20 mt-2 w-52 rounded-lg border border-slate-200 bg-white p-1.5 shadow-xl">
       {item.status==="PENDING_REVIEW"&&<button disabled={busyId===item.id} onClick={()=>void action(item,"withdraw")} className="flex w-full items-center gap-2 rounded-md px-3 py-2 text-left text-xs font-semibold text-slate-700 hover:bg-slate-50"><XCircle size={14}/>Withdraw from review</button>}
       {item.status==="DRAFT"&&<button disabled={busyId===item.id} onClick={()=>void action(item,"delete")} className="flex w-full items-center gap-2 rounded-md px-3 py-2 text-left text-xs font-semibold text-rose-600 hover:bg-rose-50"><Trash2 size={14}/>Delete draft</button>}
       <button disabled={busyId===item.id} onClick={()=>void action(item,"duplicate")} className="flex w-full items-center gap-2 rounded-md px-3 py-2 text-left text-xs font-semibold text-slate-700 hover:bg-slate-50"><Copy size={14}/>Duplicate listing</button>
      </div></details>
     </div>
    </article>;
   })}</div>}
  </section>
 </main>;
}