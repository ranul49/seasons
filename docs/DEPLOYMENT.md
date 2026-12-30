# Deploying the Seasons WebSocket Server (H.12)

This guide covers deploying `apps/server` so friends can join room codes (e.g. `FARM-101`) from mobile or Chrome over **`wss://` (TLS)**, with **no secrets stored in the repository**.

---

## 1. Hosting Options Compared

| Option | Cost | Accounts Needed | WebSocket / TLS (`wss://`) | Pros & Cons |
|---|---|---|---|---|
| **1. Fly.io** *(Recommended for WebSockets)* | **Free tier / Pay-as-you-go** (~$0–$3/mo for 1 shared-cpu-1x 256MB VM when active; scales to zero on idle) | GitHub + Fly.io account (card required for verification, no charge inside free allowance) | Built-in `wss://your-app.fly.dev` TLS termination | Always-friendly to long-lived stateful WebSockets; easy `fly launch` from `apps/server/Dockerfile`. |
| **2. Render (Web Service)** | **Free tier** ($0/mo, spins down after 15m idle) or **Starter** ($7/mo always-on) | GitHub + Render account | Built-in `wss://your-app.onrender.com` TLS termination | Zero CLI setup via dashboard; free tier sleeps when idle (30–50s cold wake). |
| **3. Google Cloud Run** | **Pay-per-use** (generous free tier: 2M requests + 180k vCPU-sec/mo; ~$0–$5/mo for casual play) | Google Cloud account + billing enabled | Built-in `wss://your-service-hash.run.app` TLS termination | Scales cleanly with request-based billing; max WebSocket connection timeout is 60 min (handled by `reconnect_seat` + `seatToken`). |

---

## 2. Security & Reliability Checklist (Built into `apps/server`)

- **`wss://` (TLS):** Handled automatically at the hosting provider's edge proxy (`fly.dev`, `onrender.com`, `run.app`) forwarding plain `ws://` to container port `8080` (`PORT` env var). Clients connect to `wss://<your-domain>`.
- **Rate Limiting:** Per-socket sliding window (`maxMessagesPerSecond = 25` by default) drops bursts with `Rate limit exceeded. Slow down.`.
- **Input Validation:** Frame type check (rejects binary frames), 64 KB max message size, strict JSON object check, enum validation (`GameMode`, `PlayerToken`), turn-ownership check, and player-id spoofing prevention on `PlaceBid`, `PassAuction`, `AcceptTrade`, and `RejectTrade`.
- **Seat Tokens:** Each human seat receives a 128-bit `Random.secure()` hex `seatToken` on `room_joined` (never broadcast to other players). Reconnecting via `reconnect_seat` requires the matching `seatToken` and rejects hijacking while the original socket is active.
- **Room Limits:** `MAX_ROOMS` env var (default `100`) caps concurrent rooms; each room caps at `8` seats; started rooms with all humans disconnected auto-clean after `emptyRoomTtl` (`5` minutes).
- **Logging:** Timestamped UTC logs via `stdout` (collected automatically by Fly.io, Render, and Cloud Run).
- **No Secrets in Repo:** All configuration uses environment variables (`HOST`, `PORT`, `MAX_ROOMS`, `TURN_TIMEOUT_MS`). Never commit API keys, TLS private keys, or `.env` files.

---

## 3. Step-by-Step Deployment (Example: Fly.io)

1. **Install Fly CLI (`flyctl`)** and sign in:
   ```bash
   fly auth login
   ```
2. **Initialize from repo root** (using `apps/server/Dockerfile`):
   ```bash
   fly launch --dockerfile apps/server/Dockerfile --no-deploy
   ```
3. **Review generated `fly.toml`** (do not commit personal org/secrets):
   - Ensure `internal_port = 8080`
   - Ensure `force_https = true`
   - Health check path `/health`
4. **Deploy:**
   ```bash
   fly deploy --dockerfile apps/server/Dockerfile
   ```
5. **Verify:**
   - Open `https://<your-app>.fly.dev/health` -> should return `{"status":"ok","rooms":0}`.
   - In the Seasons app (**Online Room**), set server URL to `wss://<your-app>.fly.dev`, create a room, and share the `FARM-101` code with friends.

---

## 4. Local Docker Verification

```bash
docker build -f apps/server/Dockerfile -t seasons-server .
docker run --rm -p 8080:8080 -e MAX_ROOMS=100 -e TURN_TIMEOUT_MS=45000 seasons-server
curl http://localhost:8080/health
```
