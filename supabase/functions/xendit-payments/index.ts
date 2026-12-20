import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type, x-callback-token",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

type Json = Record<string, unknown>;

function json(data: Json, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

function safeEqual(a: string, b: string) {
  const encoder = new TextEncoder();
  const left = encoder.encode(a);
  const right = encoder.encode(b);
  if (left.length !== right.length) return false;
  let diff = 0;
  for (let i = 0; i < left.length; i++) diff |= left[i] ^ right[i];
  return diff === 0;
}

function basicAuth(secret: string) {
  return `Basic ${btoa(`${secret}:`)}`;
}

async function xenditRequest(path: string, secret: string, init: RequestInit = {}) {
  const headers = new Headers(init.headers);
  headers.set("Authorization", basicAuth(secret));
  headers.set("Content-Type", "application/json");
  const response = await fetch(`https://api.xendit.co${path}`, {
    ...init,
    headers,
  });
  const body = await response.json().catch(() => ({}));
  if (!response.ok) {
    console.error("Xendit API request failed", response.status, body?.error_code ?? body?.message ?? "unknown");
    throw new Error("The payment provider could not process this request.");
  }
  return body as Json;
}

function asRecord(value: unknown): Json {
  return value && typeof value === "object" && !Array.isArray(value) ? value as Json : {};
}

function amountToMinor(value: unknown): number | null {
  const amount = Number(value);
  if (!Number.isFinite(amount) || amount <= 0) return null;
  const minor = Math.round(amount * 100);
  return Math.abs(amount * 100 - minor) < 0.000001 ? minor : null;
}

const uuidPattern = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

async function createSession(request: Request) {
  const url = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const secret = Deno.env.get("XENDIT_SECRET_KEY");
  const appBaseUrl = Deno.env.get("APP_BASE_URL")?.replace(/\/$/, "");
  if (!url || !serviceKey || !secret || !appBaseUrl) {
    return json({ error: "Payment service is not configured." }, 503);
  }

  let base: URL;
  try { base = new URL(appBaseUrl); } catch { return json({ error: "Invalid application base URL." }, 500); }
  if (base.protocol !== "https:" && base.hostname !== "localhost") {
    return json({ error: "Application base URL must use HTTPS." }, 500);
  }

  const authorization = request.headers.get("authorization") ?? "";
  const token = authorization.match(/^Bearer\s+(.+)$/i)?.[1];
  if (!token) return json({ error: "Authentication required." }, 401);

  const supabase = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const { data: authData, error: authError } = await supabase.auth.getUser(token);
  const user = authData.user;
  if (authError || !user) return json({ error: "Your session is invalid. Sign in again." }, 401);

  const body = await request.json().catch(() => ({}));
  const orderId = typeof body.orderId === "string" ? body.orderId : "";
  if (!uuidPattern.test(orderId)) return json({ error: "A valid order ID is required." }, 400);

  const { data: order, error: orderError } = await supabase
    .from("orders")
    .select("id,buyer_id,status,item_subtotal_minor,shipping_minor,shipping_quote_status,fulfillment_method,currency,payment_due_at,listing_id")
    .eq("id", orderId)
    .eq("buyer_id", user.id)
    .maybeSingle();

  if (orderError || !order) return json({ error: "Order not found." }, 404);
  if (order.status !== "PENDING_PAYMENT") return json({ error: "This order is not awaiting payment." }, 409);
  if (order.payment_due_at && new Date(order.payment_due_at).getTime() <= Date.now()) {
    return json({ error: "The payment deadline for this order has passed." }, 409);
  }
  if (order.currency !== "PHP") return json({ error: "Only PHP orders are currently supported." }, 409);
  if (!order.fulfillment_method) {
    return json({ error: "Choose shipping or pickup before payment." }, 409);
  }
  if (order.fulfillment_method === "SHIP" && order.shipping_quote_status !== "ACCEPTED") {
    return json({ error: "Accept the seller's shipping quote before payment." }, 409);
  }
  if (order.fulfillment_method === "PICKUP" && Number(order.shipping_minor) !== 0) {
    return json({ error: "Pickup orders cannot include a shipping charge." }, 409);
  }

  const amountMinor = Number(order.item_subtotal_minor) + Number(order.shipping_minor);
  if (!Number.isSafeInteger(amountMinor) || amountMinor <= 0) return json({ error: "The order total is invalid." }, 409);

  const { data: listing } = await supabase.from("listings").select("title").eq("id", order.listing_id).maybeSingle();
  const { data: existing, error: existingError } = await supabase
    .from("payments")
    .select("id,status,provider_reference,provider_payload")
    .eq("order_id", order.id)
    .eq("provider", "XENDIT")
    .in("status", ["PENDING", "AUTHORIZED", "CAPTURED"])
    .maybeSingle();

  if (existingError) return json({ error: "Could not check the existing payment attempt." }, 500);
  if (existing?.status === "CAPTURED") return json({ error: "This order has already been paid." }, 409);

  if (existing?.status === "PENDING") {
    const stored = asRecord(existing.provider_payload);
    const session = asRecord(stored.session);
    const link = typeof session.payment_link_url === "string" ? session.payment_link_url : "";
    const expiry = typeof session.expires_at === "string" ? Date.parse(session.expires_at) : 0;
    if (existing.provider_reference && link && expiry > Date.now()) {
      return json({ paymentUrl: link, reused: true });
    }
    if (!existing.provider_reference) {
      return json({ error: "A payment attempt is already being prepared. Please retry shortly." }, 409);
    }
    await supabase.from("payments").update({ status: "FAILED", updated_at: new Date().toISOString() }).eq("id", existing.id);
  }

  const paymentInsert = await supabase.from("payments").insert({
    order_id: order.id,
    provider: "XENDIT",
    status: "PENDING",
    amount_minor: amountMinor,
    currency: "PHP",
    idempotency_key: crypto.randomUUID(),
    provider_payload: {},
  }).select("id").single();

  if (paymentInsert.error || !paymentInsert.data) {
    console.error("Could not reserve payment attempt", paymentInsert.error?.code);
    return json({ error: "A payment attempt already exists. Refresh and try again." }, 409);
  }

  const now = new Date();
  const expiresAt = new Date(now.getTime() + 30 * 60 * 1000).toISOString();
  const referenceId = `order_${order.id}`;
  const successUrl = new URL("/account/orders", appBaseUrl);
  successUrl.searchParams.set("payment", "return");
  successUrl.searchParams.set("order_id", order.id);
  const cancelUrl = new URL("/account/orders", appBaseUrl);
  cancelUrl.searchParams.set("payment", "cancelled");
  cancelUrl.searchParams.set("order_id", order.id);

  try {
    const session = await xenditRequest("/sessions", secret, {
      method: "POST",
      body: JSON.stringify({
        reference_id: referenceId,
        session_type: "PAY",
        mode: "PAYMENT_LINK",
        amount: amountMinor / 100,
        currency: "PHP",
        country: "PH",
        capture_method: "AUTOMATIC",
        locale: "en",
        expires_at: expiresAt,
        description: `Marketplace order: ${String(listing?.title ?? "Purchase").slice(0, 180)}`,
        metadata: { order_id: order.id, platform: "philippine-bidding" },
        success_return_url: successUrl.toString(),
        cancel_return_url: cancelUrl.toString(),
      }),
    });

    const sessionId = typeof session.payment_session_id === "string" ? session.payment_session_id : "";
    const paymentUrl = typeof session.payment_link_url === "string" ? session.payment_link_url : "";
    if (!sessionId || !paymentUrl || session.status !== "ACTIVE") {
      throw new Error("Xendit did not return an active hosted checkout session.");
    }

    const { error: updateError } = await supabase.from("payments").update({
      provider_reference: sessionId,
      provider_payload: { session: {
        payment_session_id: sessionId,
        payment_link_url: paymentUrl,
        status: session.status,
        expires_at: typeof session.expires_at === "string" ? session.expires_at : expiresAt,
        reference_id: referenceId,
      }},
      updated_at: new Date().toISOString(),
    }).eq("id", paymentInsert.data.id);

    if (updateError) {
      console.error("Could not persist Xendit session reference", updateError.code);
      return json({ error: "Checkout was created but could not be linked to your order. Contact support before retrying." }, 500);
    }

    return json({ paymentUrl, reused: false });
  } catch (error) {
    await supabase.from("payments").update({
      status: "FAILED",
      provider_payload: { creation_error: error instanceof Error ? error.message : "unknown" },
      updated_at: new Date().toISOString(),
    }).eq("id", paymentInsert.data.id);
    return json({ error: error instanceof Error ? error.message : "Could not start checkout." }, 502);
  }
}

async function handleWebhook(request: Request) {
  const token = Deno.env.get("XENDIT_WEBHOOK_TOKEN");
  const secret = Deno.env.get("XENDIT_SECRET_KEY");
  const url = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!token || !secret || !url || !serviceKey) return json({ error: "Webhook is not configured." }, 503);

  const callbackToken = request.headers.get("x-callback-token") ?? "";
  if (!safeEqual(callbackToken, token)) return json({ error: "Unauthorized." }, 401);

  const payload = asRecord(await request.json().catch(() => ({})));
  const eventType = typeof payload.event === "string" ? payload.event : "";
  const data = asRecord(payload.data);
  const sessionId = typeof data.payment_session_id === "string"
    ? data.payment_session_id
    : typeof data.id === "string" ? data.id : "";
  const referenceId = typeof data.reference_id === "string" ? data.reference_id : "";
  const orderId = referenceId.startsWith("order_") ? referenceId.slice(6) : "";

  if (eventType !== "payment_session.completed" && eventType !== "payment_session.expired") {
    return json({ received: true, ignored: true });
  }
  // Xendit's dashboard test notifications may not reference a real marketplace
  // order. Acknowledge them without changing any order or payment state.
  if (!sessionId || !uuidPattern.test(orderId)) {
    return json({ received: true, ignored: true, reason: "unmatched_order_reference" });
  }

  const supabase = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const amountFromSession = amountToMinor(data.amount);
  const currencyFromSession = typeof data.currency === "string" ? data.currency : "";
  const sessionStatus = typeof data.status === "string" ? data.status : "";
  const paymentId = typeof data.payment_id === "string" ? data.payment_id : null;

  if (eventType === "payment_session.expired") {
    const eventKey = `payment_session.expired:${sessionId}`;
    const result = await supabase.rpc("finalize_xendit_payment", {
      p_event_key: eventKey,
      p_event_type: eventType,
      p_order_id: orderId,
      p_session_id: sessionId,
      p_payment_id: paymentId,
      p_outcome: "FAILED",
      p_amount_minor: amountFromSession ?? 0,
      p_currency: currencyFromSession || "PHP",
      p_payload: { event: eventType, payment_session_id: sessionId, status: sessionStatus },
    });
    if (result.error) {
      console.error("Could not process expired Xendit session", result.error.message);
      return json({ error: "Webhook processing failed." }, 500);
    }
    return json({ received: true, result: result.data });
  }

  if (sessionStatus !== "COMPLETED" || data.session_type !== "PAY" || !paymentId) {
    const result = await supabase.rpc("finalize_xendit_payment", {
      p_event_key: `payment_session.completed:${sessionId}:${paymentId ?? "missing"}`,
      p_event_type: eventType,
      p_order_id: orderId,
      p_session_id: sessionId,
      p_payment_id: paymentId,
      p_outcome: "REVIEW",
      p_amount_minor: amountFromSession ?? 0,
      p_currency: currencyFromSession || "PHP",
      p_payload: { event: eventType, payment_session_id: sessionId, payment_id: paymentId, status: sessionStatus },
    });
    if (result.error) return json({ error: "Webhook processing failed." }, 500);
    return json({ received: true, result: result.data });
  }

  try {
    const payment = await xenditRequest(`/v3/payments/${encodeURIComponent(paymentId)}`, secret, {
      method: "GET",
      headers: { "api-version": "2024-11-11" },
    });
    const amountMinor = amountToMinor(payment.request_amount);
    const paymentCurrency = typeof payment.currency === "string" ? payment.currency : "";
    const verified = payment.status === "SUCCEEDED"
      && payment.reference_id === referenceId
      && payment.payment_id === paymentId
      && paymentCurrency === "PHP"
      && currencyFromSession === "PHP"
      && amountMinor !== null
      && amountMinor === amountFromSession;

    const result = await supabase.rpc("finalize_xendit_payment", {
      p_event_key: `payment_session.completed:${sessionId}:${paymentId}`,
      p_event_type: eventType,
      p_order_id: orderId,
      p_session_id: sessionId,
      p_payment_id: paymentId,
      p_outcome: verified ? "CAPTURED" : "REVIEW",
      p_amount_minor: amountMinor ?? amountFromSession ?? 0,
      p_currency: paymentCurrency || currencyFromSession || "PHP",
      p_payload: {
        event: eventType,
        payment_session_id: sessionId,
        payment_id: paymentId,
        payment_request_id: payment.payment_request_id ?? null,
        reference_id: payment.reference_id ?? null,
        status: payment.status ?? null,
        request_amount: payment.request_amount ?? null,
        currency: paymentCurrency,
        channel_code: payment.channel_code ?? null,
      },
    });

    if (result.error) {
      console.error("Could not finalize Xendit payment", result.error.message);
      return json({ error: "Webhook processing failed." }, 500);
    }
    return json({ received: true, result: result.data });
  } catch (error) {
    console.error("Could not verify Xendit payment", error instanceof Error ? error.message : "unknown");
    return json({ error: "Payment verification failed." }, 502);
  }
}

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (request.method !== "POST") return json({ error: "Method not allowed." }, 405);

  const pathname = new URL(request.url).pathname;
  if (pathname.endsWith("/webhook")) return await handleWebhook(request);
  return await createSession(request);
});
