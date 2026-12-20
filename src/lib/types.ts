export type ListingType = "AUCTION" | "FIXED_PRICE" | "AUCTION_WITH_BUY_NOW";
export type Condition = "NEW" | "LIKE_NEW" | "USED" | "FOR_PARTS";
export type AuctionStatus = "SCHEDULED" | "ACTIVE" | "AWAITING_PAYMENT" | "ENDED" | "NO_SALE";

export type Listing = {
  id: string;
  auctionId?: string;
  sellerId?: string;
  slug: string;
  title: string;
  category: string;
  condition: Condition;
  type: ListingType;
  image: string;
  location: string;
  seller: string;
  sellerVerified: boolean;
  currentPrice: number;
  startingPrice?: number;
  buyNowPrice?: number;
  bidCount: number;
  minIncrement?: number;
  isDemo?: boolean;
  startsAt?: string;
  endsAt?: string;
  status: "ACTIVE" | "FIXED_PRICE" | "SCHEDULED" | "AWAITING_PAYMENT" | "PAYMENT_COMPLETED" | "FULFILLMENT" | "COMPLETED" | "RESOLUTION_REQUIRED" | "NO_SALE" | "CANCELLED";
  offerEnabled?: boolean;
  description: string;
};

export const peso = (amount: number) =>
  new Intl.NumberFormat("en-PH", { style: "currency", currency: "PHP", maximumFractionDigits: 0 }).format(amount);
