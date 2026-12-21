import type { Metadata } from "next";
import { Inter } from "next/font/google";
import Link from "next/link";
import "./globals.css";
import { SiteHeader } from "@/components/site-header";

const inter = Inter({ subsets: ["latin"], variable: "--font-inter", display: "swap" });

export const metadata: Metadata = {
  title: "Philippine Bidding Platform — Buy. Bid. Win.",
  description: "A Philippine marketplace for timed auctions, fixed-price finds and better buying decisions."
};

export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return <html lang="en-PH"><body className={`min-h-screen flex flex-col font-sans ${inter.variable}`}><SiteHeader/><main className="flex-1">{children}</main><footer className="site-footer"><div className="page-shell footer-inner"><div><Link href="/" className="wordmark footer-wordmark">BID<span className="wordmark-period">.</span></Link><p>Buy. Bid. Win.</p></div><div className="footer-links"><Link href="/how-it-works">How it works</Link><Link href="/policies">Marketplace policies</Link><Link href="/help">Help centre</Link></div><span>Philippines · PHP</span></div></footer></body></html>;
}
