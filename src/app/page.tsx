import Link from "next/link";
import { ArrowRight, ArrowUpRight, Clock3, ShieldCheck, Tag, TrendingUp, Gavel, CheckCircle2 } from "lucide-react";
import { categories } from "@/lib/demo-data";
import { productPhotos } from "@/data/mockListings";
import { mockListings } from "@/data/mockListings";
import { AuctionCard } from "@/components/auction-card";
import { ResilientImage } from "@/components/resilient-image";

const featured = mockListings.find((item) => item.slug === "vintage-seiko-5-automatic-diver")!;
const categoryVisuals = [
  { slug: "electronics", image: productPhotos.switch },
  { slug: "fashion", image: productPhotos.jordan },
  { slug: "home-living", image: productPhotos.lamp },
  { slug: "collectibles-hobbies", image: productPhotos.card },
  { slug: "sports-outdoors", image: productPhotos.keychron },
  { slug: "automotive-mobility", image: productPhotos.iphone },
  { slug: "books-media-learning", image: productPhotos.canon },
];

export default function HomePage() {
  const ending = mockListings.filter((item) => item.type !== "FIXED_PRICE").slice(0, 4);
  const fresh = [...mockListings].slice(5).concat(mockListings.slice(0, 2));
  return <div className="market-home">
    <section className="market-hero page-shell grid grid-cols-1 lg:grid-cols-12 gap-4">
      <div className="market-hero-copy hero-energy-card lg:col-span-7">
        <Gavel className="hero-gavel-watermark" size={220} strokeWidth={1.1}/>
        <div className="hero-energy-content">
          <div className="hero-kicker"><span className="hero-live-badge"><i/> LIVE</span><span>THE PHILIPPINE MARKETPLACE</span></div>
          <h1>Find it. Bid on it. Win it.</h1>
          <p className="hero-ticker">LIVE AUCTIONS <b>·</b> FIXED-PRICE FINDS <b>·</b> SELLER-TO-BUYER OFFERS <b>·</b> PHILIPPINES-WIDE</p>
          <div className="hero-quick-filters" aria-label="Quick filters">
            <Link href="/auctions?ending=1h"><Clock3 size={13}/> Ending in &lt; 1 Hour</Link>
            <Link href="/browse?maxPrice=2000">Under ₱2,000</Link>
            <Link href="/auctions?reserve=none">No Reserve</Link>
            <Link href="/browse?seller=verified"><CheckCircle2 size={13}/> Verified Sellers</Link>
          </div>
        </div>
      </div>
      <article className="hot-auction-card hot-auction-horizontal lg:col-span-5">
        <div className="hot-auction-heading"><span>FEATURED HOT AUCTION</span><span className="hot-live-dot"><i/> LIVE</span></div>
        <div className="hot-auction-horizontal-body">
          <Link href={`/auctions/${featured.slug}`} className="hot-auction-image"><ResilientImage src={featured.image} alt={featured.title} fill sizes="(max-width: 1024px) 100vw, 40vw" className="object-cover" loading="eager" priority/></Link>
          <div className="hot-auction-body">
            <div className="hot-auction-meta">PRE-OWNED <span>·</span> MARIKINA</div>
            <Link href={`/auctions/${featured.slug}`} className="hot-auction-title">Vintage Seiko 5 Automatic Diver</Link>
            <div className="hot-countdown"><Clock3 size={12}/> 00:14:28</div>
            <div className="hot-price-row"><strong className="tabular-nums">₱8,400</strong><span>19 bids</span></div>
            <Link className="hot-bid-button" href={`/auctions/${featured.slug}`}>Place Bid <ArrowUpRight size={14}/></Link>
          </div>
        </div>
      </article>
    </section>
    <section className="category-rail"><div className="page-shell category-rail-inner">
      <div className="category-rail-label"><span>SHOP BY</span><strong>Category</strong></div>
      <nav className="category-pills category-tiles" aria-label="Shop by category">
        {categories.slice(0,7).map((category) => { const visual=categoryVisuals.find((item)=>item.slug===category.slug); return <Link href={`/category/${category.slug}`} key={category.slug}>
          <span className="category-tile-image">{visual && <img src={visual.image} alt="" className="absolute inset-0 h-full w-full object-cover" loading="lazy"/>}</span><strong>{category.name}</strong><small>{category.count}</small>
        </Link>;})}
      </nav><Link href="/browse" className="category-all">All categories <ArrowRight size={15}/></Link>
    </div></section>
    <section className="page-shell listing-section home-listing-section">
      <div className="section-top"><div><span className="section-kicker"><Clock3 size={14}/> THE CLOCK IS TICKING</span><h2>Ending soon</h2><p>Auctions worth checking before time runs out.</p></div><Link href="/auctions?sort=ending" className="text-link">See all auctions <ArrowRight size={16}/></Link></div>
      <div className="listing-grid auction-card-grid grid grid-cols-2 md:grid-cols-4 gap-4">{ending.map((item)=><AuctionCard key={item.id} listing={item}/>)}</div>
    </section>
    <section className="fresh-section"><div className="page-shell listing-section">
      <div className="section-top"><div><span className="section-kicker"><TrendingUp size={14}/> NEW ARRIVALS</span><h2>Fresh listings</h2><p>Recently added by sellers around the country.</p></div><Link href="/browse" className="text-link">Browse everything <ArrowRight size={16}/></Link></div>
      <div className="listing-grid auction-card-grid grid grid-cols-2 md:grid-cols-4 gap-4">{fresh.slice(0,4).map((item)=><AuctionCard key={`fresh-${item.id}`} listing={item}/>)}</div>
    </div></section>
    <section className="sell-promo"><div className="page-shell sell-promo-inner"><div><span>SELL ON BID.</span><h2>Turn your listings<br/>into someone&apos;s next find.</h2><p>Choose an auction or set your price. You stay in control.</p></div><Link className="button button-sell" href="/sell">Start selling <ArrowUpRight size={17}/></Link></div></section>
  </div>;
}
