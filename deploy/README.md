# Pali Made Easy — Deployment Guide & Checklist

This document provides the step-by-step human-gated checklist to build, export, and deploy the web frontend to Vercel and the backend API to Google Cloud Run.

---

## 1. Web Export (Godot 4.7.2)

1. **Close the Godot editor** so that project files and caches are flushed cleanly to disk.
2. In a terminal, run the headless export command:
   ```powershell
   "D:\Project\tools\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path D:\Project\Godot-Game --export-release "Web" build\web
   ```
   *Note*: Ensure `build\web` directory exists or is created by the exporter. This produces `build\web\index.html`, `index.js`, `index.pck`, `index.wasm`, and associated assets.
3. Reopen the Godot editor if continuing local development.

---

## 2. Frontend Deployment (Vercel)

1. Authenticate with Vercel CLI:
   ```bash
   vercel login
   ```
2. Deploy the static web export to production (set project name `pali-made-easy` when prompted, or link to project):
   ```bash
   vercel deploy --prod
   ```
3. Record the generated production domain (e.g. `https://pali-made-easy.vercel.app`).
   *This domain is required as the `CORS_ORIGIN` for the backend.*

---

## 3. Google Authentication & OAuth Configuration

1. In the Google Cloud Console for your GCP project (or Firebase Console):
   - Enable **Identity Platform** / **Firebase Authentication**.
   - Enable the **Google** sign-in provider under Sign-in method.
2. Navigate to **APIs & Services > Credentials**:
   - Create an **OAuth 2.0 Client ID** (Application type: *Web application*).
   - Add the Vercel production URL to **Authorized JavaScript origins** (e.g. `https://pali-made-easy.vercel.app`).
   - Add the OAuth redirect URI if using redirect flows.
3. Copy the Client ID; this will be your `GOOGLE_CLIENT_ID`.

---

## 4. Backend Deployment (Cloud Run + Firestore)

1. Enable required Google Cloud services:
   ```bash
   gcloud services enable run.googleapis.com firestore.googleapis.com identitytoolkit.googleapis.com
   ```
2. Provision Firestore in Native mode (skip if already provisioned in the project):
   ```bash
   gcloud firestore databases create --location=asia-southeast1
   ```
3. Deploy the backend service from the `backend/` directory:
   ```bash
   gcloud run deploy pali-api --source backend --region asia-southeast1 --set-env-vars CORS_ORIGIN=<vercel-domain>,GOOGLE_CLIENT_ID=<client-id>
   ```

   **If you touch the LLM grading env vars, use `--env-vars-file <yaml>`
   instead of `--set-env-vars`.** `GRADE_LLM_OR_MODELS` holds a comma-separated
   model list, and gcloud splits that flag on commas — passing it inline
   silently produces two junk variables and the OpenRouter tier never runs.
   The file flag replaces the whole environment, so list every variable in it,
   and delete the file afterwards: it holds secrets.

   The grading chain is OpenCode GO → qwen → OpenRouter → local verdict, and
   each tier needs **both** its key and its model variable set — a key alone is
   a tier that silently never fires. `GRADE_LLM_MUSE_MODEL` was removed: it was
   set on Cloud Run for a tier the code never read.
4. Note the Cloud Run service URL (e.g. `https://pali-api-xyz-as.a.run.app`).

---

## 5. Client Environment Configuration

1. In the client, set `PALI_API_BASE` to the Cloud Run URL (e.g. `https://pali-api-xyz-as.a.run.app`).
   - For local development, set environment variable `PALI_API_BASE="http://127.0.0.1:8080"`.
   - For production, `cloud_sync.gd` reads `OS.get_environment("PALI_API_BASE")` at startup.

---

## 6. Expected Failure Modes & Troubleshooting

- **HTTP 401 on unauthenticated `/save`**:
  Expected behavior! The backend requires a valid Google ID token in the `Authorization: Bearer <token>` header for save sync. A 401 response confirms the auth barrier is working correctly.
- **SharedArrayBuffer / Threading errors in browser console**:
  If the web build fails with `SharedArrayBuffer is not defined`, verify that `vercel.json` is deployed and that the response headers include:
  - `Cross-Origin-Opener-Policy: same-origin`
  - `Cross-Origin-Embedder-Policy: require-corp`
- **WASM / PCK MIME type errors**:
  Ensure `.wasm` files are served as `application/wasm` and `.pck` files as `application/octet-stream` (configured in `vercel.json`).
- **CORS errors**:
  Verify that the `CORS_ORIGIN` environment variable on Cloud Run matches the exact Vercel frontend URL (including `https://` protocol and no trailing slash).
