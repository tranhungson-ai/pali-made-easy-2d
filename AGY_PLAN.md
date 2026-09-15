# AGY_PLAN.md — deploy infrastructure for Pali Made Easy (web export + Vercel + Cloud Run)

Planner: ZCode (session 2026-09-15). Worker implements this file literally.
Everything below is the contract; the worker cannot see the planner's conversation.

## Baseline

- **Not a git repo** (`git status` → `fatal: not a git repository`). There is no
  HEAD SHA and no diff view; `changed_paths` must be built from the files you
  created yourself.
- Editor: Godot 4.7.2-stable is **OPEN** on this project (`res://scenes/ui/MainMenu.tscn`
  was the last scene opened by the planner). Do **not** launch, kill, or script the
  Godot editor, and do **not** invoke `hera` in any form — scene/project mutations
  belong to the planner.
- Protected dirty paths (pre-existing, never touch): `root_probe3.txt`, `.tmp_pdf/`,
  `.godot/` (engine cache).
- Export templates for Godot 4.7.2 are installed **by the planner** at
  `D:\Project\tools\godot\editor_data\export_templates\4.7.2.stable\` — outside this
  tree; do not read or modify anything under `D:\Project\tools\`.

## Goal

File-level deploy infrastructure is finished: (1) a Godot "Web" export preset, so a
later `--headless --export-release "Web" build/web` run produces a static web build;
(2) a `vercel.json` that serves that build with cross-origin isolation headers and
correct MIME; (3) a Node.js/TypeScript Cloud Run backend (save sync + leaderboard,
Google ID-token auth) that typechecks and answers 401 to unauthenticated writes;
(4) a `scripts/autoload/cloud_sync.gd` ready for the planner to register as an
autoload; (5) a human-gated deploy checklist. **Out of reach for this dispatch:**
actually running the export, `vercel`/`gcloud` login or deploy, registering the
autoload — those are human/planner steps listed in `deploy/README.md`.

## Allowed scope

- `export_presets.cfg` (new)
- `vercel.json` (new)
- `backend/**` — `package.json`, `package-lock.json`, `tsconfig.json`, `src/**`,
  `.env.example`, `dist/**` (build output)
- `scripts/autoload/cloud_sync.gd` (new)
- `deploy/README.md` (new)

## Forbidden scope

- `scenes/**`, `project.godot`, `resources/**`, `addons/**`, `data/**`,
  `scripts/**` **except** `scripts/autoload/cloud_sync.gd` — the editor holds the
  project open; scene and autoload changes go through hera (planner).
- `tools/**`, `MANIFEST.txt`, `RESTORE.md`, `.agents/**`, `AGENTS.md`, `.gitignore`.
- `node_modules/**` anywhere **outside** `backend/`.

## Execution envelope

- The tree was **not clean** at baseline (protected dirty paths above). Do not
  clean or "fix" anything outside allowed scope.
- Authority: touch only allowed scope. **No commit** — and since this is not a git
  repo, never run `git init`. Never stash/reset/merge/force-push/clean.
- Do not launch the Godot editor or any Godot binary; do not call `hera`;
  do not run `vercel`, `gcloud`, or `firebase` (interactive auth is human-gated).
- Network use: `npm install` inside `backend/` only.

## Tasks

### T1 — `export_presets.cfg`
- **Behaviour:** a Godot export preset named `Web` exists at repo root so the
  planner's `--export-release "Web" build/web` run emits a static web build
  (threads-enabled) once templates are installed.
- **Direction:** Godot 4.x `export_presets.cfg` is a ConfigFile INI: `[preset.0]`
  (`_visible=true`, `name="Web"`, `platform="Web"`, `run_path=""`,
  `run/main_scene=""`… keep minimal) and `[preset.0.options]` with at minimum:
  `variant/thread_support=true`, `vram_texture_compression/for_desktop=true`,
  `vram_texture_compression/for_mobile=false`, `html/title="Pali Made Easy"`,
  `html/canvas_resize_policy=2`, `html/export_icon=true`. Leave every other key at
  Godot defaults (omitted = default). Reference for style: this project's viewport
  is 1280×720, stretch `canvas_items`/`expand` (read `project.godot` read-only).
- **Files:** `D:\Project\Godot-Game\export_presets.cfg`
- **Focused verification:** `python -c "t=open(r'D:\Project\Godot-Game\export_presets.cfg',encoding='utf-8').read(); assert 'name=\"Web\"' in t and 'platform=\"Web\"' in t and 'variant/thread_support=true' in t; print('T1 OK')"` — fails (AssertionError) if the preset or the thread flag is missing.

### T2 — `vercel.json`
- **Behaviour:** when the static web build is served by Vercel, every response
  carries `Cross-Origin-Opener-Policy: same-origin` and
  `Cross-Origin-Embedder-Policy: require-corp`, so SharedArrayBuffer/threads work;
  `.wasm`/`.pck` fetches are not broken by MIME surprises.
- **Direction:** repo-root `vercel.json` with a `"headers"` array: one entry,
  `"source": "/(.*)"` (catch-all), containing the two header objects above. Add
  entries scoping `*.wasm` and `*.pck` with `Content-Type` values
  `application/wasm` and `application/octet-stream` respectively (extra entries
  must not shadow the catch-all). JSON only — no comments.
- **Files:** `D:\Project\Godot-Game\vercel.json`
- **Focused verification:** `python -c "import json; d=json.load(open(r'D:\Project\Godot-Game\vercel.json',encoding='utf-8')); h=d['headers']; assert any(x['source']=='/(.*)' and {hh['key'].lower() for hh in x['headers']}>={'cross-origin-opener-policy','cross-origin-embedder-policy'} for x in h), h; print('T2 OK')"`

### T3 — `backend/` Cloud Run service
- **Behaviour:** `GET /health` → 200 JSON. `POST /save` with `Authorization: Bearer
  <Google ID token>` upserts the caller's save document; the same call **without**
  (or with an invalid) token → HTTP **401** and no write. `GET /save` → the caller's
  save. `GET /leaderboard?top=20` → players sorted by `punna_total` desc, then
  `lessons_completed` desc (no auth required to *read* the leaderboard).
- **Direction:** Express + TypeScript. Verify tokens with `jose`: JWKS
  `https://www.googleapis.com/oauth2/v3/certs`, issuer `https://accounts.google.com`,
  audience from env `GOOGLE_CLIENT_ID`. Firestore through `firebase-admin`, but
  **lazily initialized** — nothing may instantiate Firestore at module load, so the
  unauthenticated smoke test works with zero GCP credentials. Sort/paging: keep
  leaderboard in-memory sort over Firestore docs (personal game scale). CORS: only
  the origin in env `CORS_ORIGIN` gets CORS headers; requests from other origins
  are rejected. Port: `process.env.PORT ?? 8080`. `package.json` scripts: `build`
  (`tsc`), `start` (`node dist/index.js`), `typecheck` (`tsc --noEmit`).
  `tsconfig.json`: `strict: true`, `module: NodeNext`, `target: ES2022`,
  outDir `dist`. `.env.example` documents `GOOGLE_CLIENT_ID`, `CORS_ORIGIN`,
  `GCP_PROJECT_ID`. Firebase project provisioning is human-gated (T5) — the code
  only needs it at runtime, not for the smoke test.
- **Files:** `D:\Project\Godot-Game\backend\package.json`, `backend\tsconfig.json`,
  `backend\src\index.ts`, `backend\src\auth.ts`, `backend\src\store.ts`,
  `backend\src\routes.ts`, `backend\.env.example`
- **Focused verification:** from `D:\Project\Godot-Game\backend`:
  `npm install` → exit 0; `npm run build` → exit 0; start `node dist/index.js`,
  then `curl -is -X POST http://127.0.0.1:8080/save -H "Content-Type: application/json" -d "{}"`
  → first line `HTTP/1.1 401` (or `HTTP/1.0 401`); stop the server afterwards.
  `curl` exists on this Windows box (`C:\Windows\System32\curl.exe`).

### T4 — `scripts/autoload/cloud_sync.gd`
- **Behaviour:** autoload-ready script (extends Node) that can sign in with a
  Google ID token, push the local save to the backend, and pull it back —
  **local-first**: `SaveSystem` (see `scripts/autoload/save_system.gd`, style
  reference — tabs, `##` doc comment, typed GDScript) remains the single writer of
  the local save; cloud is a sync layer only. Conflict rule: compare `updated_at`
  (server) against a locally tracked `last_synced_at`; apply a remote payload only
  when it is newer AND passes the safety gate.
- **Direction:** hard safety gate before applying any remote payload: it must be a
  Dictionary with `schema_version == 1` **and** a non-empty `punna` key — otherwise
  ignore it and emit a warning signal; **never** call `SaveSystem.save_game` with an
  empty/invalid remote payload (data-loss guard). API base: `const API_BASE := "http://127.0.0.1:8080"`
  overridable by env `PALI_API_BASE` (read once in `_ready` via
  `OS.get_environment`). Networking with `HTTPRequest` nodes created on demand,
  non-blocking. Signals: `signed_in(uid: String)`, `sync_state_changed(state: String)`
  with states `"offline"|"syncing"|"synced"|"conflict"|"error"`. Public API:
  `sign_in_with_id_token(id_token: String) -> void` (sends `Authorization: Bearer`,
  expects JSON `{uid, ...}` — keep response shape `{"uid": ...}` for the backend to
  confirm), `push_save(data: Dictionary) -> void` (uses `GameState.to_dict()` data
  handed in by the caller; stamps nothing locally), `pull_save() -> void` (on
  success, applies payload through the gate and reports via
  `sync_state_changed("synced")`). Do **not** register the autoload in
  `project.godot`; do **not** edit `save_system.gd` or any other existing script.
- **Files:** `D:\Project\Godot-Game\scripts\autoload\cloud_sync.gd`
- **Focused verification:** none executable by the worker (the Godot-side validator
  runs through the open editor, which is planner territory). Instead: re-read the
  file once written and confirm it contains `extends Node`, `signal
  sync_state_changed`, the `schema_version == 1` gate, and no edits to other files.
  Planner runs `hera script validate` after DONE.

### T5 — `deploy/README.md`
- **Behaviour:** a checklist the human can follow verbatim to ship everything.
- **Direction:** document, in order: (a) web export — close the Godot editor, run
  `"D:\Project\tools\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path
  D:\Project\Godot-Game --export-release "Web" build\web`, reopen the editor;
  (b) Vercel — `vercel login`, then `vercel deploy --prod` (project name
  `pali-made-easy`); note the produced domain, needed as `CORS_ORIGIN`;
  (c) Google auth — enable Identity Platform / Firebase Authentication with the
  Google provider in the GCP project, create an OAuth web client, set its origin to
  the Vercel domain, note the client id as `GOOGLE_CLIENT_ID`;
  (d) Cloud Run — `gcloud services enable run.googleapis.com
  firestore.googleapis.com identitytoolkit.googleapis.com`, `gcloud firestore
  databases create --location=asia-southeast1` (skip if one exists),
  `gcloud run deploy pali-api --source backend --region asia-southeast1
  --set-env-vars CORS_ORIGIN=<vercel-domain>,GOOGLE_CLIENT_ID=<client-id>`;
  (e) client env — set `PALI_API_BASE` (e.g. via a small line in
  `scripts/autoload/cloud_sync.gd`'s env override) to the Cloud Run URL. Include
  expected failure modes (401 without token = backend healthy; COOP/COEP missing =
  vercel.json not deployed).
- **Files:** `D:\Project\Godot-Game\deploy\README.md`
- **Focused verification:** file exists and contains the strings `vercel login`,
  `gcloud run deploy`, `--export-release`, `CORS_ORIGIN`.

## Acceptance

| Requirement | Instrument | Counterexample | Observed red |
| --- | --- | --- | --- |
| Export preset "Web" exists, thread support on | T1 focused-verification python assert | A preset named `Web` with `variant/thread_support=false`: export still succeeds, but the game breaks on Vercel without isolation headers — plausible wrong impl that runs and passes | (worker fills) |
| vercel.json: COOP+COEP on every route | T2 focused-verification python assert | Headers attached only to `source: "/"` — server fine locally, WASM fails on Vercel because `/index.js` and `/index.wasm` miss the headers | (worker fills) |
| Backend typechecks | `npx tsc --noEmit` exit 0 from `backend/` | Shipping hand-written JS in `src/` with no `tsconfig` — server runs, gate fails | (worker fills) |
| Unauthenticated `POST /save` → 401, no write | smoke curl in T3/T5 gates | `/save` that parses JSON and echoes 200 without auth — server runs, smoke goes red | (worker fills) |
| `cloud_sync.gd` parses + guards data | planner: `hera script validate` (post-DONE) + diff review | A `pull_save` that blindly calls `SaveSystem.save_game(remote)` — valid GDScript, game keeps running, silently wipes progress on an empty payload | (worker fills) |
| `deploy/README.md` complete | string checks in T5 | README exists but omits the Google provider enable step — first `gcloud run deploy` fails with auth error | human reader of the diff: VAN_BEAN |

## Stop conditions

- **NEEDS_REPLAN** (return `blockers`, one precise statement per item): an
  `export_presets.cfg` already exists with incompatible presets; the repo contains
  files the contract assumed absent; work outside allowed scope becomes necessary
  (autoload registration, scene edits, hera, Godot/vercel/gcloud invocation);
  anything in the contract is ambiguous enough to require a decision.
- **BLOCKED** (preserve the candidate; no revert, no commit): npm registry
  unreachable; Node/npm missing (`node --version` fails; expect Node ≥ 20);
  verification keeps failing after 2 fix attempts.

## Closure gates

Run exactly these, from the stated directories:

1. `D:\Project\Godot-Game` — `python -c "import json; json.load(open('vercel.json'))"` → exit 0
2. `D:\Project\Godot-Game` — `python -c "import json; json.load(open('backend/package.json'))"` → exit 0
3. `D:\Project\Godot-Game\backend` — `npm install` → exit 0
4. `D:\Project\Godot-Game\backend` — `npm run build && npx tsc --noEmit` → exit 0
5. `D:\Project\Godot-Game\backend` — start `node dist/index.js`, curl
   `POST http://127.0.0.1:8080/save` with no auth → HTTP 401; stop the server
6. `D:\Project\Godot-Game` — the five files from Allowed scope exist on disk

Report `git_state` as `not a git repo (verified via: git status → fatal: not a git
repository)` and name that check in any "nothing left" residue claim.

## RULES (binding)

1. Follow the plan literally. No redesign, rename, refactor, or "improvement"
   beyond it. Record any deviation in `deviations` as it happens; an empty
   list means none.
2. The contract contradicts the code, is ambiguous, or work outside the
   allowed scope becomes necessary: STOP, return `NEEDS_REPLAN`, one precise
   statement per item in `blockers`. Do not improvise an alternative.
3. Environment, dependency, or authority blocks you, or verification fails
   after at most 2 fix attempts: return `BLOCKED` with the failing output in
   `summary`; preserve the candidate (no revert, no commit).
4. Never stash, reset, merge, force-push, or clean. Touch only allowed scope.
   Commit only if the execution envelope authorizes it.
5. A residue claim of nothing left must name the check that returned empty
   (e.g. `git status --porcelain` output). Fill `git_state` and `residue`.
