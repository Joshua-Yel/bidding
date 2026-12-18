"use client";

import Image, { type ImageProps } from "next/image";
import { useState } from "react";

const FALLBACK_IMAGE = "https://i.etsystatic.com/61775415/r/il/22a429/8321436575/il_800x800.8321436575_ip6a.jpg";

type Props = Omit<ImageProps, "src"> & { src: string };

export function ResilientImage({ src, alt, ...props }: Props) {
  const [currentSrc, setCurrentSrc] = useState(src);
  return <Image {...props} src={currentSrc} alt={alt} onError={() => {
    if (currentSrc !== FALLBACK_IMAGE) setCurrentSrc(FALLBACK_IMAGE);
  }} />;
}
