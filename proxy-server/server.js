// proxy-server/server.js
// Journal Palace proxy server — keeps the HuggingFace API key off the device.
//
// Security layers:
//   1. PROXY_SECRET bearer token  — only your app can call /generate
//   2. Rate limiting               — 60/min, 500/day per IP
//   3. Input validation            — prompt length cap, provider/model allowlist
//   4. Startup validation          — crashes immediately if required env vars are missing
//   5. Memory hygiene              — rate-limit map pruned every 10 minutes
//
// Deploy to any Node.js host (Railway, Render, Fly.io).
// Set HF_API_KEY and PROXY_SECRET in your host's environment variables.

'use strict';

require('dotenv').config();

// ── Startup validation — fail fast if secrets are missing ────────────────────
const REQUIRED_ENV = ['HF_API_KEY', 'PROXY_SECRET'];
const missing = REQUIRED_ENV.filter(k => !process.env[k]);
if (missing.length > 0) {
    console.error(`[proxy] ❌ Missing required environment variable(s): ${missing.join(', ')}`);
    console.error('[proxy] Set them in .env (local) or your host\'s Variables dashboard (production).');
    process.exit(1);   // crash immediately — better than silent failure on first request
}

const express = require('express');
const fetch   = require('node-fetch');
const app     = express();

app.use(express.json({ limit: '1mb' }));

// ── Allowlist — only these provider/model combos are permitted ───────────────
// Prevents someone with the PROXY_SECRET from pointing your server at paid providers.
// Add more entries here if you swap models in Secrets.xcconfig.
const ALLOWED_REQUESTS = new Set([
    'hf-inference|stabilityai/stable-diffusion-3-medium-diffusers',
    'hf-inference|stabilityai/stable-diffusion-xl-base-1.0',
    'hf-inference|black-forest-labs/FLUX.1-schnell',
    'hf-inference|facebook/bart-large-cnn',   // summarization model
]);

// ── Prompt length cap ─────────────────────────────────────────────────────────
const MAX_PROMPT_CHARS = 2000;   // well above any real journal entry summary

// ── Rate limiting (per IP, in-memory) ────────────────────────────────────────
const rateLimitMap = new Map();
const RATE_PER_MINUTE = 60;
const RATE_PER_DAY    = 500;
const MS_MINUTE       = 60_000;
const MS_DAY          = 86_400_000;

// Prune stale entries every 10 minutes to prevent unbounded memory growth
setInterval(() => {
    const now = Date.now();
    for (const [ip, e] of rateLimitMap) {
        if (now > e.dayReset) rateLimitMap.delete(ip);
    }
}, 10 * 60_000);

function rateLimit(req, res, next) {
    const ip  = req.headers['x-forwarded-for']?.split(',')[0].trim() || req.socket.remoteAddress || 'unknown';
    const now = Date.now();
    let e = rateLimitMap.get(ip);

    if (!e) {
        e = { minuteCount: 0, minuteReset: now + MS_MINUTE, dayCount: 0, dayReset: now + MS_DAY };
    }
    if (now > e.minuteReset) { e.minuteCount = 0; e.minuteReset = now + MS_MINUTE; }
    if (now > e.dayReset)    { e.dayCount    = 0; e.dayReset    = now + MS_DAY;    }

    e.minuteCount++;
    e.dayCount++;
    rateLimitMap.set(ip, e);

    if (e.minuteCount > RATE_PER_MINUTE) {
        console.warn(`[proxy] Per-minute rate limit exceeded for IP ${ip}`);
        return res.status(429).json({ error: 'Too many requests. Please wait a moment.' });
    }
    if (e.dayCount > RATE_PER_DAY) {
        console.warn(`[proxy] Daily rate limit exceeded for IP ${ip}`);
        return res.status(429).json({ error: 'Daily limit reached. Please try again tomorrow.' });
    }
    next();
}

// ── Auth middleware ───────────────────────────────────────────────────────────
function requireSecret(req, res, next) {
    const authHeader = req.headers['authorization'] || '';
    const token      = authHeader.startsWith('Bearer ') ? authHeader.slice(7) : '';
    if (token !== process.env.PROXY_SECRET) {
        console.warn('[proxy] Unauthorized request');
        return res.status(401).json({ error: 'Unauthorized.' });
    }
    next();
}

// ── Health check ──────────────────────────────────────────────────────────────
app.get('/health', (_req, res) => {
    res.json({ status: 'ok', timestamp: new Date().toISOString() });
});

// ── Text summarization ────────────────────────────────────────────────────────
app.post('/summarize', rateLimit, requireSecret, async (req, res) => {
    const { text, emotion } = req.body;

    if (!text || typeof text !== 'string' || text.trim().length === 0) {
        return res.status(400).json({ error: 'Missing or empty text.' });
    }
    if (text.length > MAX_PROMPT_CHARS) {
        return res.status(400).json({ error: `Text too long (max ${MAX_PROMPT_CHARS} characters).` });
    }

    const modelID  = 'facebook/bart-large-cnn';
    const provider = 'hf-inference';
    const hfURL    = `https://router.huggingface.co/${provider}/models/${modelID}`;
    console.log(`[proxy] → summarize via ${hfURL}`);

    const contextualText = `This is a ${(emotion || 'neutral').toLowerCase()} journal entry. Summarize the key visual scenes, emotions, and memorable moments in 2-3 sentences: ${text.trim()}`;

    const body = JSON.stringify({
        inputs: contextualText,
        parameters: { max_length: 120, min_length: 40, do_sample: false }
    });

    let hfResponse;
    try {
        hfResponse = await fetch(hfURL, {
            method:  'POST',
            headers: {
                'Authorization': `Bearer ${process.env.HF_API_KEY}`,
                'Content-Type':  'application/json'
            },
            body,
            timeout: 60_000
        });
    } catch (networkErr) {
        console.error('[proxy] Summarization network error:', networkErr.message);
        return res.status(502).json({ error: `Network error: ${networkErr.message}` });
    }

    const statusCode = hfResponse.status;
    console.log(`[proxy] ← summarize HF status ${statusCode}`);

    if (statusCode !== 200) {
        const errText = await hfResponse.text();
        console.error(`[proxy] Summarization HF error: ${errText}`);
        return res.status(statusCode).json({ error: errText });
    }

    const json = await hfResponse.json();
    const summary = Array.isArray(json) ? json[0]?.summary_text : json?.summary_text;
    if (!summary) {
        return res.status(500).json({ error: 'Empty summary returned.' });
    }

    res.json({ summary });
});

// ── Image generation ──────────────────────────────────────────────────────────
app.post('/generate', rateLimit, requireSecret, async (req, res) => {
    const { prompt, modelID, provider } = req.body;

    // Input validation
    if (!prompt || typeof prompt !== 'string' || prompt.trim().length === 0) {
        return res.status(400).json({ error: 'Missing or empty prompt.' });
    }
    if (prompt.length > MAX_PROMPT_CHARS) {
        return res.status(400).json({ error: `Prompt too long (max ${MAX_PROMPT_CHARS} characters).` });
    }
    if (!modelID || typeof modelID !== 'string') {
        return res.status(400).json({ error: 'Missing modelID.' });
    }
    if (!provider || typeof provider !== 'string') {
        return res.status(400).json({ error: 'Missing provider.' });
    }

    // Allowlist check — reject unknown provider/model combos
    const combo = `${provider}|${modelID}`;
    if (!ALLOWED_REQUESTS.has(combo)) {
        console.warn(`[proxy] Blocked disallowed combo: ${combo}`);
        return res.status(403).json({ error: 'Model/provider not allowed.' });
    }

    const hfURL = `https://router.huggingface.co/${provider}/models/${modelID}`;
    console.log(`[proxy] → ${hfURL}`);

    const body = JSON.stringify({
        inputs: prompt.trim(),
        parameters: { num_inference_steps: 28, guidance_scale: 7.0 }
    });

    let hfResponse;
    try {
        hfResponse = await fetch(hfURL, {
            method:  'POST',
            headers: {
                'Authorization': `Bearer ${process.env.HF_API_KEY}`,
                'Content-Type':  'application/json'
            },
            body,
            timeout: 120_000
        });
    } catch (networkErr) {
        console.error('[proxy] Network error:', networkErr.message);
        return res.status(502).json({ error: `Network error: ${networkErr.message}` });
    }

    const statusCode = hfResponse.status;
    console.log(`[proxy] ← HF status ${statusCode}`);

    if (statusCode !== 200) {
        const errText = await hfResponse.text();
        console.error(`[proxy] HF error: ${errText}`);
        return res.status(statusCode).json({ error: errText });
    }

    const contentType = hfResponse.headers.get('content-type') || 'image/png';
    res.setHeader('Content-Type', contentType);
    hfResponse.body.pipe(res);
    hfResponse.body.on('error', (err) => {
        console.error('[proxy] Stream error:', err.message);
        if (!res.headersSent) res.status(500).json({ error: 'Stream error.' });
    });
});

// ── Global error handlers — prevent silent crashes ────────────────────────────
process.on('unhandledRejection', (reason) => {
    console.error('[proxy] Unhandled promise rejection:', reason);
});
process.on('uncaughtException', (err) => {
    console.error('[proxy] Uncaught exception:', err);
    process.exit(1);   // crash loudly so the host restarts the process
});

// ── Start ─────────────────────────────────────────────────────────────────────
const PORT = process.env.PORT || 3000;
app.listen(PORT, () => {
    console.log(`[proxy] Journal Palace proxy listening on port ${PORT}`);
});
