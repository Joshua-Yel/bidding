"use client";
import { createElement, useState } from "react";
import { Flag } from "lucide-react";
import { DropdownMenu } from "@/components/ui";
import { ReportButton } from "@/components/report-button";

export function ReportActionsMenu({ listingId, sellerId }: { listingId: string; sellerId?: string }) {
 const [open,setOpen]=useState(false);
 return <DropdownMenu.Root open={open} onOpenChange={setOpen}>
  <DropdownMenu.Trigger asChild><button type="button" className="report-menu-trigger"><Flag size={14}/>Report</button></DropdownMenu.Trigger>
  <DropdownMenu.Content align="end" className="report-menu-content">
   <div className="report-menu-label">Report an issue</div>
   {createElement(ReportButton,{targetType:"LISTING",targetId:listingId,label:"Report listing"})}
   {sellerId ? createElement(ReportButton,{targetType:"USER",targetId:sellerId,label:"Report seller"}) : null}
  </DropdownMenu.Content>
 </DropdownMenu.Root>;
}
