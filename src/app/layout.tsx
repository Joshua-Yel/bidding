import type { Metadata } from "next";
import { Inter } from "next/font/google";
import "./globals.css";
import { SiteHeader } from "@/components/site-header";
import { SiteFooter } from "@/components/site-footer";

const inter = Inter({ subsets: ["latin"], variable: "--font-inter", display: "swap" });

export const metadata: Metadata = {
  title: "Philippine Bidding Platform — Buy. Bid. Win.",
  description: "A Philippine marketplace for timed auctions, fixed-price finds and better buying decisions."
};

export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return <html lang="en-PH"><body className={`min-h-screen flex flex-col font-sans ${inter.variable}`}><SiteHeader/><main className="flex-1">{children}</main><SiteFooter/></body></html>;
}
