# Journal Palace — Proxy Server

This server sits between the iOS app and HuggingFace.  
The **HF_API_KEY lives only here** — it is never bundled in the iOS app.

## How it works

```
iOS app  →  POST /generate { prompt, modelID, provider }
              ↓
        proxy-server  (holds HF_API_KEY in env var)
              ↓
        HuggingFace API
              ↓
        raw image bytes  →  back to iOS app
```

---

## Local development setup

### 1. Install Node.js (one-time)
Download from https://nodejs.org (LTS version) and install.

### 2. Install dependencies
```bash
cd proxy-server
npm ci
```

### 3. Create your .env file
```bash
cp .env.example .env
```
Open `.env` and replace `your_huggingface_api_key_here` with your real key. Set a unique PROXY_SECRET as well. The app must use the same proxy secret in its local configuration.

### 4. Run the server
```bash
node server.js
# or for auto-restart on changes:
npm run dev
```

The server starts on **http://localhost:3000**.

### 5. Verify it works
```bash
curl http://localhost:3000/health
# → {"status":"ok","timestamp":"..."}
```

---

## Deploy to production (Railway)

1. Go to https://railway.app and sign in with GitHub
2. Click **New Project → Deploy from GitHub repo**
3. Select this repo and set the **root directory** to `proxy-server`
4. In Railway's **Variables** tab, add:
   - HF_API_KEY = your Hugging Face API key
   - PROXY_SECRET = your shared development secret
5. Railway gives you a URL like `https://journal-palace-proxy.up.railway.app`
6. Open `Secrets.xcconfig` on your Mac and update:
   ```
   PROXY_URL = https:/$()/proxy.example.com
   ```
7. Set the matching PROXY_SECRET in the local Xcode configuration and rebuild the app.

> **Never** put your HF_API_KEY in `Secrets.xcconfig` for production.  
> `Secrets.xcconfig` is gitignored, but the compiled `Info.plist` ships with the app binary.  
> The proxy keeps the key completely off the device.

---

## Endpoints

| Method | Path | Description |
|---|---|---|
| GET | `/health` | Liveness check |
| POST | `/generate` | Generate image via HuggingFace |

### POST /generate

Request body (JSON):
```json
{
  "prompt":   "A museum painting representing happiness...",
  "modelID":  "stabilityai/stable-diffusion-3-medium-diffusers",
  "provider": "hf-inference"
}
```

Response: raw PNG image bytes (same format HuggingFace returns).
