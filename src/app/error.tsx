"use client";
import { useEffect } from "react";
import Link from "next/link";
import { AlertTriangle } from "lucide-react";
export default function ErrorPage({ error, reset }: { error: Error & { digest?: string }; reset: () => void }) {
  useEffect(() => { console.error(error); }, [error]);
  return <main className="page-shell ui-error-page"><span className="ui-error-icon"><AlertTriangle size={30}/></span><span className="ui-eyebrow">SOMETHING WENT WRONG</span><h1>This page didn’t load.</h1><p>Please try again. Your marketplace activity and account data have not been changed by this display error.</p><div><button className="ui-button ui-button-dark ui-button-md" onClick={() => reset()}>Try again</button><Link className="ui-button ui-button-secondary ui-button-md" href="/">Go to home</Link></div></main>;
}
