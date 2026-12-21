"use client";

import * as React from "react";
import * as DropdownMenuPrimitive from "@radix-ui/react-dropdown-menu";
import * as DialogPrimitive from "@radix-ui/react-dialog";
import * as TabsPrimitive from "@radix-ui/react-tabs";
import * as TooltipPrimitive from "@radix-ui/react-tooltip";
import * as PopoverPrimitive from "@radix-ui/react-popover";
import * as ToastPrimitive from "@radix-ui/react-toast";
import * as AvatarPrimitive from "@radix-ui/react-avatar";
import { ChevronRight, LoaderCircle } from "lucide-react";

type ButtonVariant = "primary" | "dark" | "secondary" | "ghost" | "danger";
type ButtonSize = "sm" | "md" | "lg";
export type ButtonProps = React.ButtonHTMLAttributes<HTMLButtonElement> & {
  variant?: ButtonVariant;
  size?: ButtonSize;
  loading?: boolean;
};
const buttonVariants: Record<ButtonVariant, string> = {
  primary: "ui-button ui-button-primary",
  dark: "ui-button ui-button-dark",
  secondary: "ui-button ui-button-secondary",
  ghost: "ui-button ui-button-ghost",
  danger: "ui-button ui-button-danger",
};
const buttonSizes: Record<ButtonSize, string> = {
  sm: "ui-button-sm",
  md: "ui-button-md",
  lg: "ui-button-lg",
};
export const Button = React.forwardRef<HTMLButtonElement, ButtonProps>(function Button({ variant = "dark", size = "md", loading = false, disabled, className = "", children, ...props }, ref) {
  return <button ref={ref} className={`${buttonVariants[variant]} ${buttonSizes[size]} ${className}`} disabled={disabled || loading} aria-busy={loading || undefined} {...props}>
    {loading && <LoaderCircle className="ui-spin" size={15} aria-hidden="true" />}{children}
  </button>;
});

export const Input = React.forwardRef<HTMLInputElement, React.InputHTMLAttributes<HTMLInputElement>>(function Input({ className = "", ...props }, ref) {
  return <input ref={ref} className={`ui-input ${className}`} {...props} />;
});
export const Textarea = React.forwardRef<HTMLTextAreaElement, React.TextareaHTMLAttributes<HTMLTextAreaElement>>(function Textarea({ className = "", ...props }, ref) {
  return <textarea ref={ref} className={`ui-textarea ${className}`} {...props} />;
});
export const Select = React.forwardRef<HTMLSelectElement, React.SelectHTMLAttributes<HTMLSelectElement>>(function Select({ className = "", ...props }, ref) {
  return <select ref={ref} className={`ui-select ${className}`} {...props} />;
});
export function Field({ label, htmlFor, help, error, children, required }: { label: string; htmlFor: string; help?: string; error?: string; required?: boolean; children: React.ReactNode }) {
  const helpId = help ? `${htmlFor}-help` : undefined;
  const errorId = error ? `${htmlFor}-error` : undefined;
  return <div className="ui-field"><label className="ui-label" htmlFor={htmlFor}>{label}{required && <span aria-hidden="true"> *</span>}</label>{children}{help && <p className="ui-help" id={helpId}>{help}</p>}{error && <p className="ui-error" id={errorId} role="alert">{error}</p>}</div>;
}

export function Badge({ children, tone = "neutral", className = "" }: { children: React.ReactNode; tone?: "neutral" | "brand" | "success" | "warning" | "danger" | "info"; className?: string }) {
  return <span className={`ui-badge ui-badge-${tone} ${className}`}>{children}</span>;
}
export type StatusDomain = "listing" | "auction" | "order" | "offer" | "payment" | "shipment" | "report" | "shipping_quote";
const statusMap: Record<StatusDomain, Record<string, { label: string; tone: "neutral" | "brand" | "success" | "warning" | "danger" | "info" }>> = {
  listing: {
    DRAFT: { label: "Draft", tone: "neutral" }, PENDING_REVIEW: { label: "Pending review", tone: "warning" }, SCHEDULED: { label: "Scheduled", tone: "info" }, ACTIVE: { label: "Active", tone: "success" }, ENDED: { label: "Ended", tone: "neutral" }, SOLD: { label: "Sold", tone: "success" }, UNSOLD: { label: "Unsold", tone: "neutral" }, REJECTED: { label: "Rejected", tone: "danger" }, REMOVED: { label: "Removed", tone: "danger" }, ARCHIVED: { label: "Archived", tone: "neutral" },
  },
  auction: {
    SCHEDULED: { label: "Scheduled", tone: "info" }, ACTIVE: { label: "Live", tone: "success" }, AWAITING_PAYMENT: { label: "Awaiting payment", tone: "warning" }, PAYMENT_COMPLETED: { label: "Payment completed", tone: "success" }, FULFILLMENT: { label: "Fulfillment", tone: "info" }, COMPLETED: { label: "Completed", tone: "success" }, RESOLUTION_REQUIRED: { label: "Resolution required", tone: "warning" }, NO_SALE: { label: "No sale", tone: "neutral" }, CANCELLED: { label: "Cancelled", tone: "danger" },
  },
  order: {
    PENDING_PAYMENT: { label: "Payment due", tone: "warning" }, PAID: { label: "Paid", tone: "success" }, PREPARING: { label: "Preparing", tone: "info" }, SHIPPED: { label: "Shipped", tone: "info" }, DELIVERED: { label: "Delivered", tone: "success" }, COMPLETED: { label: "Completed", tone: "success" }, CANCELLED: { label: "Cancelled", tone: "danger" }, PAYMENT_EXPIRED: { label: "Payment expired", tone: "danger" }, DISPUTED: { label: "Disputed", tone: "warning" },
  },
  offer: { PENDING: { label: "Pending", tone: "warning" }, ACCEPTED: { label: "Accepted", tone: "success" }, DECLINED: { label: "Declined", tone: "danger" }, COUNTERED: { label: "Counteroffer", tone: "info" }, EXPIRED: { label: "Expired", tone: "neutral" }, WITHDRAWN: { label: "Withdrawn", tone: "neutral" }, CONVERTED_TO_ORDER: { label: "Converted to order", tone: "success" } },
  payment: { PENDING: { label: "Pending", tone: "warning" }, AUTHORIZED: { label: "Authorized", tone: "info" }, CAPTURED: { label: "Paid", tone: "success" }, FAILED: { label: "Failed", tone: "danger" }, REFUNDED: { label: "Refunded", tone: "neutral" } },
  shipment: { PREPARING: { label: "Preparing", tone: "info" }, SHIPPED: { label: "Shipped", tone: "info" }, DELIVERED: { label: "Delivered", tone: "success" }, COMPLETED: { label: "Completed", tone: "success" }, CANCELLED: { label: "Cancelled", tone: "danger" }, PICKUP: { label: "Pickup", tone: "info" } },
  report: { OPEN: { label: "New report", tone: "warning" }, REVIEWING: { label: "Under review", tone: "info" }, ACTIONED: { label: "Actioned", tone: "success" }, DISMISSED: { label: "Dismissed", tone: "neutral" } },
  shipping_quote: { NOT_REQUIRED: { label: "No quote required", tone: "neutral" }, REQUESTED: { label: "Quote requested", tone: "warning" }, QUOTED: { label: "Quote ready", tone: "info" }, ACCEPTED: { label: "Quote accepted", tone: "success" } },
};
export function StatusPill({ domain, status }: { domain: StatusDomain; status: string }) {
  const entry = statusMap[domain][status];
  return <Badge tone={entry?.tone ?? "neutral"}>{entry?.label ?? "Status unavailable"}</Badge>;
}

export function Card({ children, className = "" }: { children: React.ReactNode; className?: string }) { return <section className={`ui-card ${className}`}>{children}</section>; }
export function Section({ title, description, action, children, className = "" }: { title?: string; description?: string; action?: React.ReactNode; children: React.ReactNode; className?: string }) {
  return <section className={`ui-section ${className}`}>{(title || description || action) && <header className="ui-section-header"><div>{title && <h2>{title}</h2>}{description && <p>{description}</p>}</div>{action}</header>}{children}</section>;
}
export function PageHeader({ eyebrow, title, description, actions }: { eyebrow?: string; title: string; description?: string; actions?: React.ReactNode }) {
  return <header className="ui-page-header"><div>{eyebrow && <span className="ui-eyebrow">{eyebrow}</span>}<h1>{title}</h1>{description && <p>{description}</p>}</div>{actions && <div className="ui-page-actions">{actions}</div>}</header>;
}
export function EmptyState({ icon, title, body, action }: { icon?: React.ReactNode; title: string; body: string; action?: React.ReactNode }) {
  return <div className="ui-empty-state">{icon && <span className="ui-empty-icon">{icon}</span>}<h2>{title}</h2><p>{body}</p>{action}</div>;
}
export function Skeleton({ className = "" }: { className?: string }) { return <span className={`ui-skeleton ${className}`} aria-hidden="true" />; }
export function Price({ amountMinor, currency = "PHP", className = "", compact = false }: { amountMinor: number; currency?: string; className?: string; compact?: boolean }) {
  const amount = amountMinor / 100;
  const formatted = new Intl.NumberFormat("en-PH", { style: "currency", currency, minimumFractionDigits: 2, maximumFractionDigits: 2, notation: compact ? "compact" : "standard" }).format(amount);
  return <span className={`ui-price tabular-nums ${className}`}>{formatted}</span>;
}
export function Countdown({ endsAt, className = "" }: { endsAt: string; className?: string }) {
  const [now, setNow] = React.useState(() => Date.now());
  const [announced, setAnnounced] = React.useState(false);
  React.useEffect(() => { const timer = window.setInterval(() => setNow(Date.now()), 1000); return () => window.clearInterval(timer); }, []);
  const remaining = Math.max(0, new Date(endsAt).getTime() - now);
  const seconds = Math.floor(remaining / 1000);
  const hours = Math.floor(seconds / 3600);
  const minutes = Math.floor((seconds % 3600) / 60);
  const secs = seconds % 60;
  React.useEffect(() => { if (remaining <= 60_000 && remaining > 0 && !announced) { setAnnounced(true); } }, [remaining, announced]);
  return <span className={`ui-countdown tabular-nums ${className}`} aria-live="off"><span>{hours > 0 ? `${hours}h ` : ""}{minutes}m {secs.toString().padStart(2, "0")}s</span>{announced && remaining <= 60_000 && remaining > 0 && <span className="sr-only" aria-live="polite">Auction ends in less than one minute.</span>}</span>;
}
export function Stat({ label, value, hint, icon }: { label: string; value: React.ReactNode; hint?: string; icon?: React.ReactNode }) {
  return <Card className="ui-stat"><div className="ui-stat-top"><span>{label}</span>{icon && <span className="ui-stat-icon">{icon}</span>}</div><strong className="tabular-nums">{value}</strong>{hint && <small>{hint}</small>}</Card>;
}

export const Tabs = {
  Root: TabsPrimitive.Root,
  List: React.forwardRef<React.ElementRef<typeof TabsPrimitive.List>, React.ComponentPropsWithoutRef<typeof TabsPrimitive.List>>(function List({ className = "", ...props }, ref) { return <TabsPrimitive.List ref={ref} className={`ui-tabs-list ${className}`} {...props} />; }),
  Trigger: React.forwardRef<React.ElementRef<typeof TabsPrimitive.Trigger>, React.ComponentPropsWithoutRef<typeof TabsPrimitive.Trigger>>(function Trigger({ className = "", ...props }, ref) { return <TabsPrimitive.Trigger ref={ref} className={`ui-tabs-trigger ${className}`} {...props} />; }),
  Content: React.forwardRef<React.ElementRef<typeof TabsPrimitive.Content>, React.ComponentPropsWithoutRef<typeof TabsPrimitive.Content>>(function Content({ className = "", ...props }, ref) { return <TabsPrimitive.Content ref={ref} className={`ui-tabs-content ${className}`} {...props} />; }),
};
export const DropdownMenu = {
  Root: DropdownMenuPrimitive.Root, Trigger: DropdownMenuPrimitive.Trigger, Portal: DropdownMenuPrimitive.Portal, Group: DropdownMenuPrimitive.Group, RadioGroup: DropdownMenuPrimitive.RadioGroup,
  Item: React.forwardRef<React.ElementRef<typeof DropdownMenuPrimitive.Item>, React.ComponentPropsWithoutRef<typeof DropdownMenuPrimitive.Item>>(function Item({ className = "", ...props }, ref) { return <DropdownMenuPrimitive.Item ref={ref} className={`ui-menu-item ${className}`} {...props} />; }),
  Content: React.forwardRef<React.ElementRef<typeof DropdownMenuPrimitive.Content>, React.ComponentPropsWithoutRef<typeof DropdownMenuPrimitive.Content>>(function Content({ className = "", sideOffset = 8, ...props }, ref) { return <DropdownMenuPrimitive.Portal><DropdownMenuPrimitive.Content ref={ref} sideOffset={sideOffset} className={`ui-menu-content ${className}`} {...props} /></DropdownMenuPrimitive.Portal>; }),
  Separator: DropdownMenuPrimitive.Separator,
};
export const Dialog = {
  Root: DialogPrimitive.Root, Trigger: DialogPrimitive.Trigger, Close: DialogPrimitive.Close, Portal: DialogPrimitive.Portal,
  Content: React.forwardRef<React.ElementRef<typeof DialogPrimitive.Content>, React.ComponentPropsWithoutRef<typeof DialogPrimitive.Content>>(function Content({ className = "", children, ...props }, ref) { return <DialogPrimitive.Portal><DialogPrimitive.Overlay className="ui-dialog-overlay" /><DialogPrimitive.Content ref={ref} className={`ui-dialog-content ${className}`} {...props}>{children}</DialogPrimitive.Content></DialogPrimitive.Portal>; }),
  Title: DialogPrimitive.Title, Description: DialogPrimitive.Description,
};
export const Popover = { Root: PopoverPrimitive.Root, Trigger: PopoverPrimitive.Trigger, Anchor: PopoverPrimitive.Anchor, Portal: PopoverPrimitive.Portal, Content: React.forwardRef<React.ElementRef<typeof PopoverPrimitive.Content>, React.ComponentPropsWithoutRef<typeof PopoverPrimitive.Content>>(function Content({ className = "", sideOffset = 8, ...props }, ref) { return <PopoverPrimitive.Portal><PopoverPrimitive.Content ref={ref} sideOffset={sideOffset} className={`ui-popover-content ${className}`} {...props} /></PopoverPrimitive.Portal>; }) };
export const Tooltip = { Provider: TooltipPrimitive.Provider, Root: TooltipPrimitive.Root, Trigger: TooltipPrimitive.Trigger, Portal: TooltipPrimitive.Portal, Content: React.forwardRef<React.ElementRef<typeof TooltipPrimitive.Content>, React.ComponentPropsWithoutRef<typeof TooltipPrimitive.Content>>(function Content({ className = "", sideOffset = 6, ...props }, ref) { return <TooltipPrimitive.Portal><TooltipPrimitive.Content ref={ref} sideOffset={sideOffset} className={`ui-tooltip-content ${className}`} {...props} /></TooltipPrimitive.Portal>; }) };
export const Avatar = { Root: AvatarPrimitive.Root, Image: AvatarPrimitive.Image, Fallback: React.forwardRef<React.ElementRef<typeof AvatarPrimitive.Fallback>, React.ComponentPropsWithoutRef<typeof AvatarPrimitive.Fallback>>(function Fallback({ className = "", ...props }, ref) { return <AvatarPrimitive.Fallback ref={ref} className={`ui-avatar-fallback ${className}`} {...props} />; }) };
export function ToastProvider({ children }: { children: React.ReactNode }) { return <ToastPrimitive.Provider swipeDirection="right">{children}<ToastPrimitive.Viewport className="ui-toast-viewport" /></ToastPrimitive.Provider>; }
export function Toast({ title, description, open, onOpenChange }: { title: string; description?: string; open: boolean; onOpenChange: (open: boolean) => void }) {
  return <ToastPrimitive.Root className="ui-toast" open={open} onOpenChange={onOpenChange}><ToastPrimitive.Title className="ui-toast-title">{title}</ToastPrimitive.Title>{description && <ToastPrimitive.Description className="ui-toast-description">{description}</ToastPrimitive.Description>}<ToastPrimitive.Close className="ui-toast-close" aria-label="Dismiss">×</ToastPrimitive.Close></ToastPrimitive.Root>;
}
export function Breadcrumb({ items }: { items: { label: string; href?: string }[] }) {
  return <nav className="ui-breadcrumb" aria-label="Breadcrumb"><ol>{items.map((item, index) => <li key={item.label}>{item.href && index < items.length - 1 ? <a href={item.href}>{item.label}</a> : <span aria-current="page">{item.label}</span>}{index < items.length - 1 && <ChevronRight size={13} aria-hidden="true" />}</li>)}</ol></nav>;
}
