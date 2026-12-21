import Link from "next/link";
import { SearchX } from "lucide-react";
export default function NotFound() {
  return <main className="page-shell ui-error-page"><span className="ui-error-icon"><SearchX size={30}/></span><span className="ui-eyebrow">404 · NOT FOUND</span><h1>We couldn’t find that page.</h1><p>The listing or page may have moved, ended, or no longer be available.</p><div><Link className="ui-button ui-button-dark ui-button-md" href="/browse">Browse listings</Link><Link className="ui-button ui-button-secondary ui-button-md" href="/">Go to home</Link></div></main>;
}
