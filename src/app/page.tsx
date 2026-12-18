import Image from "next/image";
import Link from "next/link";
import { ArrowRight, ArrowUpRight, Clock3, ShieldCheck, Tag, TrendingUp, Gavel } from "lucide-react";
import { categories } from "@/lib/demo-data";
import { getListings } from "@/lib/marketplace";
import { ListingCard } from "@/components/listing-card";
import { peso } from "@/lib/types";

export default async function HomePage() {
  const listings = await getListings();
  const auctions = listings.filter(x => x.type !== "FIXED_PRICE");
  const ending = [...auctions].sort((a,b) => new Date(a.endsAt ?? 0).getTime()-new Date(b.endsAt ?? 0).getTime()).slice(0,4);
  const fresh = listings.slice(0,4);
  const featured = ending[0] ?? listings[0];

  return <main className="market-home">
    <section className="market-hero page-shell">
      <div className="market-hero-copy">
        <div className="hero-kicker"><span className="live-dot"/> THE PHILIPPINE MARKETPLACE</div>
        <h1>Good finds.<br/><span>Better bids.</span></h1>
        <p>Shop listings from sellers across the Philippines. Bid against the clock, buy at a set price, or make an offer.</p>
        <div className="market-hero-actions">
          <Link className="button button-dark" href="/auctions">Explore auctions <ArrowUpRight size={17}/></Link>
          <Link className="sell-link" href="/sell">Sell an item <ArrowRight size={16}/></Link>
        </div>
        <div className="market-trust-row">
          <span><ShieldCheck size={15}/> Seller profiles</span>
          <span><Gavel size={15}/> Live bidding</span>
          <span><Tag size={15}/> Fixed-price finds</span>
        </div>
      </div>
      {featured && <article className="featured-auction">
        <Link href={featured.type === "FIXED_PRICE" ? `/listing/${featured.slug}` : `/auctions/${featured.slug}`} className="featured-image">
          <Image src={featured.image} alt={featured.title} fill priority sizes="(max-width: 700px) 100vw, 48vw"/>
          <span className="featured-tag">{featured.type === "FIXED_PRICE" ? "JUST LISTED" : <><span className="live-dot"/> FEATURED AUCTION</>}</span>
        </Link>
        <div className="featured-info">
          <div className="featured-meta"><span>{featured.category}</span><span>{featured.location}</span></div>
          <Link href={featured.type === "FIXED_PRICE" ? `/listing/${featured.slug}` : `/auctions/${featured.slug}`} className="featured-title">{featured.title}</Link>
          <div className="featured-bottom"><div><small>{featured.type === "FIXED_PRICE" ? "PRICE" : "CURRENT BID"}</small><strong className="tabular-nums">{peso(featured.currentPrice)}</strong></div><Link href={featured.type === "FIXED_PRICE" ? `/listing/${featured.slug}` : `/auctions/${featured.slug}`} aria-label="View featured listing"><ArrowUpRight size={20}/></Link></div>
        </div>
      </article>}
    </section>

    <section className="category-rail">
      <div className="page-shell category-rail-inner">
        <div className="category-rail-label"><span>SHOP BY</span><strong>Category</strong></div>
        <nav className="category-pills" aria-label="Shop by category">{categories.slice(0,7).map(c=><Link href={`/category/${c.slug}`} key={c.slug}>{c.name}<span>{c.count}</span></Link>)}</nav>
        <Link href="/browse" className="category-all">All categories <ArrowRight size={15}/></Link>
      </div>
    </section>

    <section className="page-shell listing-section home-listing-section">
      <div className="section-top"><div><span className="section-kicker"><Clock3 size={14}/> THE CLOCK IS TICKING</span><h2>Ending soon</h2><p>Auctions worth checking before time runs out.</p></div><Link href="/auctions?sort=ending" className="text-link">See all auctions <ArrowRight size={16}/></Link></div>
      {ending.length ? <div className="listing-grid">{ending.map(item=><ListingCard key={item.id} listing={item}/>)}</div> : <div className="empty-state">No active auctions yet.</div>}
    </section>

    <section className="fresh-section">
      <div className="page-shell listing-section">
        <div className="section-top"><div><span className="section-kicker"><TrendingUp size={14}/> NEW ARRIVALS</span><h2>Fresh listings</h2><p>Recently added by sellers around the country.</p></div><Link href="/browse" className="text-link">Browse everything <ArrowRight size={16}/></Link></div>
        {fresh.length ? <div className="listing-grid">{fresh.map(item=><ListingCard key={item.id} listing={item}/>)}</div> : <div className="empty-state">New listings will appear here when sellers publish them.</div>}
      </div>
    </section>

    <section className="sell-promo">
      <div className="page-shell sell-promo-inner"><div><span>SELL ON BID.</span><h2>Turn your listings<br/>into someone&apos;s next find.</h2><p>Choose an auction or set your price. You stay in control.</p></div><Link className="button button-sell" href="/sell">Start selling <ArrowUpRight size={17}/></Link></div>
    </section>
  </main>;
}