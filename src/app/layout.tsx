import type { Metadata } from "next";
import "./globals.css";
import { SiteHeader } from "@/components/site-header";
import Link from "next/link";

export const metadata: Metadata = {
  title: "Bidwell — Buy. Bid. Win.",
  description: "A Philippine marketplace for timed auctions, fixed-price finds and better buying decisions."
};

export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return <html lang="en-PH"><body><SiteHeader/>{children}<footer className="site-footer"><div className="page-shell footer-inner"><div><Link href="/" className="wordmark footer-wordmark">bidwell</Link><p>A marketplace built around the bid.</p></div><div className="footer-links"><Link href="/how-it-works">How it works</Link><Link href="/policies">Marketplace policies</Link><Link href="/help">Help centre</Link></div><span>Philippines · PHP</span></div></footer></body></html>;
}
import Link from "next/link";
