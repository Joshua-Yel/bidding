"use client";

import Image, { type ImageProps } from "next/image";
import { useState } from "react";

const FALLBACK_IMAGE = "/images/products/watch.svg";

type Props = Omit<ImageProps, "src"> & { src: string };

export function ResilientImage({ src, alt, ...props }: Props) {
  const [currentSrc, setCurrentSrc] = useState(src);
  return <Image {...props} src={currentSrc} alt={alt} onError={() => {
    if (currentSrc !== FALLBACK_IMAGE) setCurrentSrc(FALLBACK_IMAGE);
  }} />;
}
