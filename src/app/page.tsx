import Link from "next/link";
import { ArrowRight, ArrowUpRight, Clock3, TrendingUp, Gavel } from "lucide-react";
import { categories } from "@/lib/demo-data";
import { categoryPhotos } from "@/data/categoryPhotos";
import { AuctionCard } from "@/components/auction-card";
import { ResilientImage } from "@/components/resilient-image";
import { getListings } from "@/lib/marketplace";
import { peso } from "@/lib/types";

function remaining(endsAt?: string) {
  if (!endsAt) return "Time not set";
  const ms = Math.max(0, new Date(endsAt).getTime() - Date.now());
  const hours = Math.floor(ms / 3_600_000);
  const minutes = Math.floor((ms % 3_600_000) / 60_000);
  const seconds = Math.floor((ms % 60_000) / 1000);
  return hours > 0 ? `${String(hours).padStart(2,"0")}h ${String(minutes).padStart(2,"0")}m` : `${String(minutes).padStart(2,"0")}m ${String(seconds).padStart(2,"0")}s`;
}

const categoryVisuals = [
  { slug: "electronics", image: categoryPhotos.switch },
  { slug: "fashion", image: categoryPhotos.jordan },
  { slug: "home-living", image: categoryPhotos.lamp },
  { slug: "collectibles-hobbies", image: categoryPhotos.card },
  { slug: "sports-outdoors", image: categoryPhotos.keychron },
  { slug: "automotive-mobility", image: categoryPhotos.iphone },
  { slug: "books-media-learning", image: categoryPhotos.canon },
];

export default async function HomePage() {
  const listings = await getListings();
  const now = Date.now();
  const ending = listings
    .filter((item) => item.type !== "FIXED_PRICE" && item.status === "ACTIVE" && !!item.endsAt && new Date(item.endsAt).getTime() > now)
    .sort((a,b) => new Date(a.endsAt!).getTime() - new Date(b.endsAt!).getTime())
    .slice(0,4);
  const fresh = listings.slice(0,4);
  const featured = ending[0] ?? listings.find((item) => item.type !== "FIXED_PRICE");
  const categoryCounts = (name: string) => listings.filter((item) => item.category === name).length;

  return <div className="market-home">
    <section className="market-hero page-shell grid grid-cols-1 lg:grid-cols-12 gap-4">
      <div className="market-hero-copy hero-energy-card lg:col-span-7">
        <Gavel className="hero-gavel-watermark" size={220} strokeWidth={1.1}/>
        <div className="hero-energy-content">
          <div className="hero-kicker"><span className="hero-live-badge"><i/> LIVE</span><span>THE PHILIPPINE MARKETPLACE</span></div>
          <h1>Find it. Bid on it. Win it.</h1>
          <p className="hero-ticker">LIVE AUCTIONS <b>·</b> FIXED-PRICE FINDS <b>·</b> SELLER-TO-BUYER OFFERS <b>·</b> PHILIPPINES-WIDE</p>
          <div className="hero-quick-filters" aria-label="Quick filters">
            <Link href="/auctions?ending=1h"><Clock3 size={13}/> Ending soon</Link>
            <Link href="/browse?maxPrice=2000">Under ₱2,000</Link>
          </div>
        </div>
      </div>
      <article className="hot-auction-card hot-auction-horizontal lg:col-span-5">
        <div className="hot-auction-heading"><span>FEATURED AUCTION</span>{featured?.status === "ACTIVE" && <span className="hot-live-dot"><i/> LIVE</span>}</div>
        {featured ? <div className="hot-auction-horizontal-body">
          <Link href={`/auctions/${featured.slug}`} className="hot-auction-image">
            {featured.image ? <ResilientImage src={featured.image} alt={featured.title} fill sizes="(max-width: 1024px) 100vw, 40vw" className="object-cover" loading="eager" priority/> : <span className="grid h-full w-full place-items-center bg-slate-100 text-slate-400">No photo</span>}
          </Link>
          <div className="hot-auction-body">
            <div className="hot-auction-meta">{featured.condition.replaceAll("_"," ")} <span>·</span> {featured.location || "Philippines"}</div>
            <Link href={`/auctions/${featured.slug}`} className="hot-auction-title">{featured.title}</Link>
            <div className="hot-countdown"><Clock3 size={12}/> {featured.status === "ACTIVE" ? remaining(featured.endsAt) : "Scheduled auction"}</div>
            <div className="hot-price-row"><strong className="tabular-nums">{peso(featured.currentPrice)}</strong><span>{featured.bidCount} bids</span></div>
            <Link className="hot-bid-button" href={`/auctions/${featured.slug}`}>{featured.status === "ACTIVE" ? "Place Bid" : "View Auction"} <ArrowUpRight size={14}/></Link>
          </div>
        </div> : <div className="p-6 text-sm text-slate-500">No public auctions yet. Approved seller listings will appear here.</div>}
      </article>
    </section>
    <section className="category-rail"><div className="page-shell category-rail-inner">
      <div className="category-rail-label"><span>SHOP BY</span><strong>Category</strong></div>
      <nav className="category-pills category-tiles" aria-label="Shop by category">
        {categories.slice(0,7).map((category) => { const visual=categoryVisuals.find((item)=>item.slug===category.slug); return <Link href={`/category/${category.slug}`} key={category.slug}>
          <span className="category-tile-image">{visual && <ResilientImage src={visual.image} alt="" fill sizes="100px" className="object-cover" loading="lazy" fallbackSrc={category.slug === "fashion" ? "https://images.unsplash.com/photo-1542291026-7eec264c27ff?auto=format&fit=crop&w=600&q=80" : undefined}/>}</span><strong>{category.name}</strong><small>{categoryCounts(category.name)} listings</small>
        </Link>;})}
      </nav><Link href="/browse" className="category-all">All categories <ArrowRight size={15}/></Link>
    </div></section>
    <section className="page-shell listing-section home-listing-section">
      <div className="section-top"><div><span className="section-kicker"><Clock3 size={14}/> THE CLOCK IS TICKING</span><h2>Ending soon</h2><p>Auctions worth checking before time runs out.</p></div><Link href="/auctions?sort=ending" className="text-link">See all auctions <ArrowRight size={16}/></Link></div>
      {ending.length ? <div className="listing-grid auction-card-grid grid grid-cols-2 md:grid-cols-4 gap-4">{ending.map((item)=><AuctionCard key={item.id} listing={item}/>)}</div> : <p className="rounded-xl border border-dashed border-slate-300 p-8 text-center text-sm text-slate-500">No active auctions are ending soon. Check back after sellers publish their listings.</p>}
    </section>
    <section className="fresh-section"><div className="page-shell listing-section">
      <div className="section-top"><div><span className="section-kicker"><TrendingUp size={14}/> NEW ARRIVALS</span><h2>Fresh listings</h2><p>Recently added by sellers around the country.</p></div><Link href="/browse" className="text-link">Browse everything <ArrowRight size={16}/></Link></div>
      {fresh.length ? <div className="listing-grid auction-card-grid grid grid-cols-2 md:grid-cols-4 gap-4">{fresh.map((item)=><AuctionCard key={`fresh-${item.id}`} listing={item}/>)}</div> : <p className="rounded-xl border border-dashed border-slate-300 p-8 text-center text-sm text-slate-500">No public listings yet. Approved listings will appear here.</p>}
    </div></section>
    <section className="sell-promo"><div className="page-shell sell-promo-inner"><div><span>SELL ON BID.</span><h2>Turn your listings<br/>into someone&apos;s next find.</h2><p>Choose an auction or set your price. You stay in control.</p></div><Link className="button button-sell" href="/sell">Start selling <ArrowUpRight size={17}/></Link></div></section>
  </div>;
}
