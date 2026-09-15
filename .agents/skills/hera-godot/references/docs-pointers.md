# Hera command reference — pointers

Skill nay co tinh chat "nong" (≈1k token) de khong chiem context moi luot. Tai lieu day du
nam o upstream; tra cuu theo URL duoi day khi can, thay vi nhung het vao day.

Phien ban da cai: **hera CLI + addon `v1.1.0`**, Godot **4.7.2-stable**.

| Can gi | Tai lieu |
|---|---|
| Toan bo command surface (`status`, `scene`, `node`, `signal`, `resource`, `theme`, `game`, `qa`, `screenshot`, `batch`, `smoke`, ...) | https://github.com/NotNull92/hera-agent-godot/blob/v1.1.0/docs/COMMANDS.md |
| Kien truc CLI ↔ addon, giao thuc localhost, heartbeat | https://github.com/NotNull92/hera-agent-godot/blob/v1.1.0/docs/ARCHITECTURE.md |
| Hop dong JSON on dinh cua v1 (field nao duoc giu) | https://github.com/NotNull92/hera-agent-godot/blob/v1.1.0/docs/CONTRACT.md |
| Ma tran ho tro theo phien ban Godot | https://github.com/NotNull92/hera-agent-godot/blob/v1.1.0/docs/SUPPORT_MATRIX.md |
| Bao mat: bind 127.0.0.1, token chia se, threat model | https://github.com/NotNull92/hera-agent-godot/blob/v1.1.0/docs/SECURITY.md |
| C# /.NET (khong dung tren may nay) | https://github.com/NotNull92/hera-agent-godot/blob/v1.1.0/docs/CSHARP_SUPPORT.md |
| Do luong tiet kiem token (phuong phap + caveat) | https://github.com/NotNull92/hera-agent-godot/blob/v1.1.0/docs/LOW_TOKEN.md |
| CI khong nhin (headless, chi Godot 4.7) | https://github.com/NotNull92/hera-agent-godot/blob/v1.1.0/docs/HEADLESS_CI.md |

## Quy tac rut gon cho agent

- Copy goc cua `integrations/AGENTS.md` va skill `live-editor` duoc luu tai
  `..\upstream\` de doi chieu khi upstream doi. Chay `node sync-upstream-skills.mjs`
  de cap nhat lai (ghim theo tag).
- Neu `hera` bao mot field JSON ma ban khong biet: **khong doan** — tra `COMMANDS.md`
  hoac chay `& $hera <command> --help`, roi moi dung.
