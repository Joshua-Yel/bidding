import type { Listing } from "./types";

const inHours = (hours: number) => new Date(Date.now() + hours * 3_600_000).toISOString();

export const demoListings: Listing[] = [
  { id: "1", slug: "sony-wh-1000xm4-wireless-headphones", title: "Sony WH-1000XM4 Wireless Noise Cancelling Headphones", category: "Electronics", condition: "LIKE_NEW", type: "AUCTION", image: "https://images.unsplash.com/photo-1546435770-a3e426bf472b?w=900&q=85", location: "Quezon City", seller: "MNL Audio Finds", sellerVerified: true, currentPrice: 4200, startingPrice: 3000, bidCount: 8, endsAt: inHours(2.4), status: "ACTIVE", description: "Genuine Sony headphones in very good condition. Includes carrying case and USB-C cable." },
  { id: "2", slug: "mechanical-keyboard-keychron-k2", title: "Keychron K2 Mechanical Keyboard, RGB", category: "Computers & Laptops", condition: "USED", type: "AUCTION_WITH_BUY_NOW", image: "https://images.unsplash.com/photo-1595225476474-87563907a212?w=900&q=85", location: "Makati City", seller: "Desk Setup PH", sellerVerified: true, currentPrice: 1850, startingPrice: 1500, buyNowPrice: 3200, bidCount: 4, endsAt: inHours(5.2), status: "ACTIVE", description: "Hot-swappable mechanical keyboard. All keys tested and working." },
  { id: "3", slug: "canon-eos-m50-camera-kit", title: "Canon EOS M50 Mirrorless Camera with 15–45mm Lens", category: "Cameras & Photography", condition: "USED", type: "AUCTION", image: "https://images.unsplash.com/photo-1516035069371-29a1b244cc32?w=900&q=85", location: "Pasig City", seller: "Frame by Frame", sellerVerified: true, currentPrice: 12800, startingPrice: 10000, bidCount: 11, endsAt: inHours(8.1), status: "ACTIVE", description: "Working Canon EOS M50 kit. Shutter count and included accessories disclosed in listing photos." },
  { id: "4", slug: "ikea-tertial-work-lamp", title: "IKEA TERTIAL Adjustable Work Lamp", category: "Home & Living", condition: "LIKE_NEW", type: "FIXED_PRICE", image: "https://images.unsplash.com/photo-1507473885765-e6ed057f782c?w=900&q=85", location: "Mandaluyong City", seller: "Room Reset", sellerVerified: false, currentPrice: 650, bidCount: 0, status: "FIXED_PRICE", offerEnabled: true, description: "Black adjustable desk lamp. Clean and fully working. Pick-up or courier booking." },
  { id: "5", slug: "pokemon-tcg-151-booster-bundle", title: "Pokémon TCG Scarlet & Violet 151 Booster Bundle", category: "Collectibles & Hobbies", condition: "NEW", type: "AUCTION", image: "https://images.unsplash.com/photo-1612036782180-6f0b6cd846fe?w=900&q=85", location: "Cebu City", seller: "Cardboard Corner", sellerVerified: true, currentPrice: 2350, startingPrice: 1800, bidCount: 15, endsAt: inHours(1.1), status: "ACTIVE", description: "Factory-sealed English booster bundle. Stored in a smoke-free cabinet." },
  { id: "6", slug: "dewalt-20v-impact-driver", title: "DeWalt 20V MAX Cordless Impact Driver", category: "Tools & Home Improvement", condition: "USED", type: "AUCTION_WITH_BUY_NOW", image: "https://images.unsplash.com/photo-1504148455328-c376907d081c?w=900&q=85", location: "Davao City", seller: "Workshop Surplus", sellerVerified: true, currentPrice: 2600, startingPrice: 2200, buyNowPrice: 4500, bidCount: 3, endsAt: inHours(11), status: "ACTIVE", description: "Tool only, tested under load. Battery and charger are not included." },
  { id: "7", slug: "casio-g-shock-ga-2100", title: "Casio G-Shock GA-2100 Carbon Core Guard", category: "Watches", condition: "LIKE_NEW", type: "FIXED_PRICE", image: "https://images.unsplash.com/photo-1524805444758-089113d48a6d?w=900&q=85", location: "Marikina City", seller: "Secondhand Standard", sellerVerified: true, currentPrice: 3900, bidCount: 0, status: "FIXED_PRICE", offerEnabled: true, description: "Authentic GA-2100. Light signs of wear on strap; watch only." },
  { id: "8", slug: "yamaha-f310-acoustic-guitar", title: "Yamaha F310 Acoustic Guitar with Gig Bag", category: "Musical Instruments", condition: "USED", type: "AUCTION", image: "https://images.unsplash.com/photo-1510915361894-db8b60106cb1?w=900&q=85", location: "Antipolo City", seller: "Sunday Sessions", sellerVerified: false, currentPrice: 2800, startingPrice: 2000, bidCount: 6, endsAt: inHours(17), status: "ACTIVE", description: "Well-kept Yamaha F310. Fresh strings, no structural cracks. Includes gig bag." }
];

export const categories = [
  { name: "Electronics", count: 248, slug: "electronics" },
  { name: "Fashion", count: 186, slug: "fashion" },
  { name: "Home & Living", count: 132, slug: "home-living" },
  { name: "Collectibles & Hobbies", count: 94, slug: "collectibles-hobbies" },
  { name: "Sports & Outdoors", count: 76, slug: "sports-outdoors" },
  { name: "Automotive & Mobility", count: 63, slug: "automotive-mobility" },
  { name: "Books, Media & Learning", count: 51, slug: "books-media-learning" },
  { name: "Business & Industrial", count: 39, slug: "business-industrial" }
];
