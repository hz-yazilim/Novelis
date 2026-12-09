import { withSupabase } from 'npm:@supabase/server@1';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, apikey, x-client-info, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

function json(body: Record<string, unknown>, status = 200) {
  return Response.json(body, { status, headers: corsHeaders });
}

function base64Url(bytes: Uint8Array): string {
  let binary = '';
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/=/g, '').replace(/\+/g, '-').replace(/\//g, '_');
}

function encodeJson(value: unknown): string {
  return base64Url(new TextEncoder().encode(JSON.stringify(value)));
}

async function getGoogleAccessToken(serviceAccount: {
  client_email: string;
  private_key: string;
  token_uri?: string;
}): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const header = encodeJson({ alg: 'RS256', typ: 'JWT' });
  const claims = encodeJson({
    iss: serviceAccount.client_email,
    scope: 'https://www.googleapis.com/auth/androidpublisher',
    aud: serviceAccount.token_uri ?? 'https://oauth2.googleapis.com/token',
    iat: now,
    exp: now + 3600,
  });
  const unsigned = header + '.' + claims;

  const pem = serviceAccount.private_key
    .replace(/-----BEGIN PRIVATE KEY-----/g, '')
    .replace(/-----END PRIVATE KEY-----/g, '')
    .replace(/\s/g, '');
  const keyBytes = Uint8Array.from(atob(pem), (character) =>
    character.charCodeAt(0),
  );
  const signingKey = await crypto.subtle.importKey(
    'pkcs8',
    keyBytes,
    {
      name: 'RSASSA-PKCS1-v1_5',
      hash: 'SHA-256',
    },
    false,
    ['sign'],
  );
  const signature = new Uint8Array(
    await crypto.subtle.sign(
      'RSASSA-PKCS1-v1_5',
      signingKey,
      new TextEncoder().encode(unsigned),
    ),
  );
  const assertion = unsigned + '.' + base64Url(signature);
  const tokenUri =
    serviceAccount.token_uri ?? 'https://oauth2.googleapis.com/token';

  const response = await fetch(tokenUri, {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion,
    }),
  });
  const payload = await response.json().catch(() => null);
  if (!response.ok || typeof payload?.access_token !== 'string') {
    throw new Error('Google Play access token could not be obtained.');
  }
  return payload.access_token;
}

async function sha256Hex(value: string): Promise<string> {
  const digest = new Uint8Array(
    await crypto.subtle.digest('SHA-256', new TextEncoder().encode(value)),
  );
  return Array.from(digest)
    .map((byte) => byte.toString(16).padStart(2, '0'))
    .join('');
}

const handleRequest = withSupabase(
  { auth: 'user' },
  async (request, ctx) => {
    if (request.method !== 'POST') {
      return json({ error: 'Method not allowed.' }, 405);
    }

    const serviceAccountJson = Deno.env.get('GOOGLE_PLAY_SERVICE_ACCOUNT_JSON');
    const packageName = Deno.env.get('GOOGLE_PLAY_PACKAGE_NAME');
    const monthlyId =
      Deno.env.get('NOVELIS_PRO_MONTHLY_PRODUCT_ID') ?? 'novelis_pro_monthly';
    const yearlyId =
      Deno.env.get('NOVELIS_PRO_YEARLY_PRODUCT_ID') ?? 'novelis_pro_yearly';

    if (!serviceAccountJson || !packageName) {
      return json({ error: 'Google Play verification is not configured.' }, 503);
    }

    let body: Record<string, unknown>;
    try {
      body = await request.json();
    } catch {
      return json({ error: 'Invalid JSON body.' }, 400);
    }

    const productId =
      typeof body.productId === 'string' ? body.productId : '';
    const purchaseToken =
      typeof body.purchaseToken === 'string' ? body.purchaseToken : '';
    const userId = ctx.userClaims?.id;

    if (!userId || ![monthlyId, yearlyId].includes(productId)) {
      return json({ error: 'Invalid user or subscription product.' }, 400);
    }
    if (purchaseToken.length < 20 || purchaseToken.length > 4096) {
      return json({ error: 'Invalid purchase token.' }, 400);
    }

    let serviceAccount: {
      client_email: string;
      private_key: string;
      token_uri?: string;
    };
    try {
      serviceAccount = JSON.parse(serviceAccountJson);
      if (!serviceAccount.client_email || !serviceAccount.private_key) {
        throw new Error('Service account fields are missing.');
      }
    } catch {
      return json({ error: 'Google Play service account secret is invalid.' }, 500);
    }

    try {
      const accessToken = await getGoogleAccessToken(serviceAccount);
      const verificationUrl =
        'https://androidpublisher.googleapis.com/androidpublisher/v3/applications/' +
        encodeURIComponent(packageName) +
        '/purchases/subscriptionsv2/tokens/' +
        encodeURIComponent(purchaseToken);

      const verificationResponse = await fetch(verificationUrl, {
        headers: { Authorization: 'Bearer ' + accessToken },
      });
      const purchase = await verificationResponse.json().catch(() => null);
      if (!verificationResponse.ok || !purchase) {
        console.error('Google Play subscription verification failed:', verificationResponse.status);
        return json({ error: 'Google Play could not verify this purchase.' }, 400);
      }

      const linkedAccountId =
        purchase.externalAccountIdentifiers?.obfuscatedExternalAccountId;
      if (linkedAccountId && linkedAccountId !== userId) {
        return json({ error: 'This purchase is linked to a different Novelis account.' }, 409);
      }

      const lineItems = Array.isArray(purchase.lineItems)
        ? purchase.lineItems
        : [];
      const matchingItems = lineItems.filter(
        (item: { productId?: string }) => item.productId === productId,
      );
      if (matchingItems.length === 0) {
        return json({ error: 'The purchase does not match this subscription product.' }, 400);
      }

      const expiryValues = matchingItems
        .map((item: { expiryTime?: string }) => item.expiryTime)
        .filter((value: unknown): value is string => typeof value === 'string');
      if (expiryValues.length === 0) {
        return json({ error: 'The subscription has no valid expiry date.' }, 400);
      }

      const expiryTime = expiryValues
        .map((value) => new Date(value))
        .sort((a, b) => b.getTime() - a.getTime())[0];
      const subscriptionState = purchase.subscriptionState as string;
      const validStates = new Set([
        'SUBSCRIPTION_STATE_ACTIVE',
        'SUBSCRIPTION_STATE_IN_GRACE_PERIOD',
        'SUBSCRIPTION_STATE_CANCELED',
      ]);
      if (
        !validStates.has(subscriptionState) ||
        !Number.isFinite(expiryTime.getTime()) ||
        expiryTime.getTime() <= Date.now()
      ) {
        return json({ error: 'The subscription is not currently entitled.' }, 403);
      }

      const tokenHash = await sha256Hex(purchaseToken);
      const { data: existing, error: lookupError } = await ctx.supabaseAdmin
        .from('novelis_entitlements')
        .select('owner_id')
        .eq('purchase_token_hash', tokenHash)
        .maybeSingle();

      if (lookupError) {
        console.error('Entitlement token lookup failed:', lookupError.message);
        return json({ error: 'Subscription ownership could not be checked.' }, 500);
      }
      if (existing && existing.owner_id !== userId) {
        return json({ error: 'This purchase is already linked to another account.' }, 409);
      }

      let acknowledged =
        purchase.acknowledgementState === 'ACKNOWLEDGEMENT_STATE_ACKNOWLEDGED';
      if (!acknowledged) {
        const acknowledgeUrl =
          'https://androidpublisher.googleapis.com/androidpublisher/v3/applications/' +
          encodeURIComponent(packageName) +
          '/purchases/subscriptions/' +
          encodeURIComponent(productId) +
          '/tokens/' +
          encodeURIComponent(purchaseToken) +
          ':acknowledge';
        const acknowledgeResponse = await fetch(acknowledgeUrl, {
          method: 'POST',
          headers: {
            Authorization: 'Bearer ' + accessToken,
            'Content-Type': 'application/json',
          },
          body: JSON.stringify({ developerPayload: 'Novelis account ' + userId }),
        });
        if (!acknowledgeResponse.ok) {
          console.error('Google Play acknowledgement failed:', acknowledgeResponse.status);
          return json({ error: 'Purchase was verified but could not be acknowledged.' }, 502);
        }
        acknowledged = true;
      }

      const autoRenew = matchingItems.some(
        (item: { autoRenewingPlan?: { autoRenewEnabled?: boolean } }) =>
          item.autoRenewingPlan?.autoRenewEnabled === true,
      );

      const { error: saveError } = await ctx.supabaseAdmin
        .from('novelis_entitlements')
        .upsert(
          {
            owner_id: userId,
            product_id: productId,
            purchase_token_hash: tokenHash,
            subscription_state: subscriptionState,
            expires_at: expiryTime.toISOString(),
            auto_renew: autoRenew,
            acknowledged,
            updated_at: new Date().toISOString(),
          },
          { onConflict: 'owner_id' },
        );

      if (saveError) {
        console.error('Entitlement save failed:', saveError.message);
        return json({ error: 'Verified subscription could not be saved.' }, 500);
      }

      return json({
        active: true,
        productId,
        expiresAt: expiryTime.toISOString(),
        autoRenew,
        acknowledged,
      });
    } catch (error) {
      console.error('Subscription verification exception:', error);
      return json({ error: 'Subscription verification is temporarily unavailable.' }, 502);
    }
  },
);

Deno.serve((request) => {
  if (request.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }
  return handleRequest(request);
});
