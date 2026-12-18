"use client";

import Image, { type ImageProps } from "next/image";
import { useState } from "react";

const FALLBACK_IMAGE = "https://images.unsplash.com/photo-1523170335258-f5ed11844a49?w=900&q=85";

type Props = Omit<ImageProps, "src"> & { src: string };

export function ResilientImage({ src, alt, ...props }: Props) {
  const [currentSrc, setCurrentSrc] = useState(src);
  return <Image {...props} src={currentSrc} alt={alt} onError={() => {
    if (currentSrc !== FALLBACK_IMAGE) setCurrentSrc(FALLBACK_IMAGE);
  }} />;
}
