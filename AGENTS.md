# Pali Made Easy — 2D build (baseline)

This is the **2D** game: the original flat presentation, no 3D wrapper.

- Repo: `tranhungson-ai/pali-made-easy-2d`
- Deployed at: https://pali-made-easy.vercel.app
- Backend: Cloud Run `pali-api`
  (`https://pali-api-742310641350.asia-southeast1.run.app`),
  Firestore collection `saves` (the code default; no env override)

The **3D** game is maintained separately in `tranhungson-ai/pali-made-easy`
(working copy at `/home/orca/pali-made-easy`), deployed at
https://pali-made-easy-3d.vercel.app with Cloud Run `pali-api-3d` and Firestore
collection `saves_3d`.

The two builds share lesson data and gameplay code, but never merge branches
across repos and never push one repo's `main` to the other's remote. Player
saves are kept in separate Firestore collections on purpose.

<!-- dely:begin -->
## Dely

Bounded or Architectural work invokes `dely:delivery`; Spike starts no
delivery run.

| Phase | Harness | Model | Effort |
| --- | --- | --- | --- |
| `implement` | Antigravity CLI | gemini-3.8-flash-high | high |
| `review` | Claude Code | cline-free5 | high |
<!-- dely:end -->
