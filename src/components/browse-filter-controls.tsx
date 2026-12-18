"use client";
import Link from "next/link";
import { useRouter } from "next/navigation";
import type { FormEvent, ReactNode } from "react";

type Category = { slug: string; name: string };
type Props = { q: string; type?: string; category?: string; condition?: string; sort?: string; categories: Category[]; itemCount: number; children: ReactNode };

export function BrowseFilterControls({q,type,category,condition,sort,categories,itemCount,children}:Props) {
  const router = useRouter();
  function navigate(event:FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const values = new FormData(event.currentTarget);
    const params = new URLSearchParams();
    values.forEach((value,key) => { const text=String(value).trim(); if(text) params.set(key,text); });
    const query=params.toString();\n    router.push(query ? `/browse?${query}` : "/browse");
  }
  return <div className="browse-layout">
    <aside className="filters">
      <h3>Refine results</h3>
      <div className="filter-group"><label>Listing type</label><div className="filter-links"><Link href="/browse">All listings</Link><Link href="/browse?type=auction">Auctions</Link><Link href="/browse?type=fixed">Fixed price</Link></div></div>
      <div className="filter-group"><label>Categories</label>{categories.map(item=><Link key={item.slug} href={`/browse?category=${item.slug}`} className="filter-option">{item.name}</Link>)}</div>
      <form onSubmit={navigate} className="filter-group">
        <input type="hidden" name="q" value={q}/><input type="hidden" name="type" value={type??""}/><input type="hidden" name="category" value={category??""}/>
        <label htmlFor="condition-filter">Condition</label>
        <select id="condition-filter" name="condition" defaultValue={condition??""}><option value="">Any condition</option><option value="NEW">New</option><option value="LIKE_NEW">Like new</option><option value="USED">Used</option><option value="FOR_PARTS">For parts / not working</option></select>
        <button className="filter-apply" type="submit">Apply filters</button>
      </form>
    </aside>
    <section>
      <form onSubmit={navigate} className="browse-toolbar">
        <input type="hidden" name="q" value={q}/><input type="hidden" name="type" value={type??""}/><input type="hidden" name="category" value={category??""}/><input type="hidden" name="condition" value={condition??""}/>
        <span>{itemCount} listings found</span>
        <select name="sort" defaultValue={sort??"recommended"} aria-label="Sort results"><option value="recommended">Recommended</option><option value="ending">Ending soon</option><option value="price">Price: low to high</option></select>
        <button className="sort-apply" type="submit">Sort</button>
      </form>
      {children}
    </section>
  </div>;
}
