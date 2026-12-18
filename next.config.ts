import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  images: {
    remotePatterns: [
      { protocol: "https", hostname: "rjealsymrvynzejhdezp.supabase.co", pathname: "/storage/v1/object/public/**" },
      { protocol: "https", hostname: "images.unsplash.com" },
      { protocol: "https", hostname: "i.etsystatic.com" },
      { protocol: "https", hostname: "cdn.etoren.com" },
      { protocol: "https", hostname: "sportsconnectionpa.com" },
      { protocol: "https", hostname: "www.telecomarmenia.am" },
      { protocol: "https", hostname: "images.tcdn.com.br" },
      { protocol: "https", hostname: "static.jazp.com" },
      { protocol: "https", hostname: "www.cameraelectronic.com.au" },
      { protocol: "https", hostname: "bizweb.dktcdn.net" }
    ]
  }
};
export default nextConfig;