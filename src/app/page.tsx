import Link from "next/link";
import { ArrowRight, ArrowUpRight, Clock3, ShieldCheck, Tag } from "lucide-react";
import { categories } from "@/lib/demo-data";
import { getListings } from "@/lib/marketplace";
import { ListingCard } from "@/components/listing-card";

export default async function HomePage() {
  const listings = await getListings();
  const auctions = listings.filter(x => x.type !== "FIXED_PRICE");
  const ending = [...auctions].sort((a,b) => new Date(a.endsAt ?? 0).getTime()-new Date(b.endsAt ?? 0).getTime()).slice(0,4);
  const fresh = listings.slice(0,4);
  return <main>
    <section className="hero page-shell">
      <div className="hero-copy"><div className="eyebrow"><span/> THE PHILIPPINE AUCTION MARKETPLACE</div><h1>Find it.<br/><em>Bid on it.</em><br/>Make it yours.</h1><p>Discover products from sellers across the Philippines. Place a bid, buy it now, or make an offer.</p><div className="hero-actions"><Link className="button button-dark" href="/auctions">Explore auctions <ArrowUpRight size={17}/></Link><Link className="text-link" href="/sell">Start selling <ArrowRight size={16}/></Link></div><div className="hero-proof"><span><ShieldCheck size={16}/> Seller profiles</span><span><Clock3 size={16}/> Timed bidding</span><span><Tag size={16}/> Clear prices</span></div></div>
      <div className="hero-feature"><div className="feature-image" style={{backgroundImage:"url(https://images.unsplash.com/photo-1511499767150-a48a237f0083?w=1200&q=90)"}}/><div className="feature-caption"><span>THE GOOD FINDS</span><strong>Something worth<br/>a closer look.</strong><Link href="/browse">Browse the marketplace <ArrowUpRight size={16}/></Link></div><div className="feature-index">01 / 04</div></div>
    </section>
    <section className="category-strip"><div className="page-shell"><div className="section-top"><div><span className="eyebrow">A LITTLE OF EVERYTHING</span><h2>Browse by category</h2></div><Link href="/browse" className="text-link">All categories <ArrowRight size={16}/></Link></div><div className="category-grid">{categories.slice(0,6).map((c,i)=><Link href={`/category/${c.slug}`} key={c.slug} className="category-tile"><span className="category-number">0{i+1}</span><strong>{c.name}</strong><span>{c.count} listings <ArrowUpRight size={14}/></span></Link>)}</div></div></section>
    <section className="page-shell listing-section"><div className="section-top"><div><span className="eyebrow">DON&apos;T WAIT TOO LONG</span><h2>Ending soon</h2><p>Auctions with the clock running down.</p></div><Link href="/auctions?sort=ending" className="text-link">See all auctions <ArrowRight size={16}/></Link></div>{ending.length?<div className="listing-grid">{ending.map(item=><ListingCard key={item.id} listing={item}/>)}</div>:<div className="empty-state">No active auctions yet.</div>}</section>
    <section className="page-shell listing-section new-section"><div className="section-top"><div><span className="eyebrow">JUST LISTED</span><h2>Fresh on the marketplace</h2><p>New finds from sellers around the country.</p></div><Link href="/browse" className="text-link">Browse everything <ArrowRight size={16}/></Link></div>{fresh.length?<div className="listing-grid">{fresh.map(item=><ListingCard key={item.id} listing={item}/>)}</div>:<div className="empty-state">New listings will appear here when sellers publish them.</div>}</section>
    <section className="sell-band"><div className="page-shell sell-band-inner"><div><span className="eyebrow">HAVE SOMETHING TO SELL?</span><h2>Let the market<br/>decide its value.</h2></div><Link className="button button-light" href="/sell">List an item <ArrowUpRight size={17}/></Link></div></section>
  </main>;
}
