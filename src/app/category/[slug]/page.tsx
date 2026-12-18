import Link from "next/link";
import { notFound } from "next/navigation";
import { ListingCard } from "@/components/listing-card";
import { getListings } from "@/lib/marketplace";
import { categories } from "@/lib/demo-data";

export default async function CategoryPage({params}:{params:Promise<{slug:string}>}) {
 const {slug}=await params;const category=categories.find(c=>c.slug===slug);
 if(!category)notFound();
 const items=(await getListings()).filter(item=>item.category.toLowerCase().replaceAll(" & ","-").replaceAll(" ","-").includes(slug)||slug.includes(item.category.toLowerCase().split(" ")[0]));
 return <main className="page-shell"><div className="page-heading"><Link href="/browse" className="text-link">Marketplace / Categories</Link><h1>{category.name}</h1><p>Browse auctions and fixed-price listings in this category.</p></div>{items.length?<div className="browse-grid" style={{paddingBottom:70}}>{items.map(item=><ListingCard key={item.id} listing={item}/>)}</div>:<div className="empty-state">No listings in this category yet.</div>}</main>;
}
