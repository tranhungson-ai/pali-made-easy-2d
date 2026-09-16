# Hướng Dẫn Restore Hera Agent Godot Sau Khi Cài Lại Windows

> **Vị trí dữ liệu chính:** `D:\Project\` (tools + game + skills)
> **Vị trí backup:** `D:\Project\Hera-Backup\<timestamp>\`
> **Phiên bản:** 1.0

---

## Điểm quan trọng nhất

**Toàn bộ thứ cần thiết nằm trên ổ `D:`.** Sau khi cài lại Windows:

- Godot portable: `D:\Project\tools\godot\` — không cần cài đặt, chỉ chạy file `.exe`.
- hera CLI: `D:\Project\tools\hera\hera.exe` — không cần cài đặt.
- Project game: `D:\Project\Godot-Game\` — kèm `addons\hera_agent_godot\` và `.agents\skills\`.
- Skill cho DSH: `D:\Project\Godot-Game\.agents\skills\hera-godot\`.

Nghĩa là nếu ổ `D:` còn nguyên, bạn **không phải cài lại gì cả** — chỉ cần cài DSH và mở phiên ở
`D:\Project\Godot-Game`. Phần restore dưới đây dành cho trường hợp ổ `D:` bị mất/hỏng và bạn phải
phục hồi từ `Hera-Backup`.

---

## ⚠️ CẢNH BÁO BẢO MẬT

Nếu bạn bật `HERA_AGENT_GODOT_TOKEN` (tuỳ chọn), file `C:\Users\<user>\.hera-agent-godot\token`
chứa **token dạng plaintext** và có thể nằm trong thư mục backup. **Không chia sẻ** thư mục backup
qua email, cloud public hay USB công cộng.

---

## Yêu cầu trước khi restore

- [ ] Windows mới đã cài, user Windows là `VAN_BEAN` (hoặc xem [Lưu ý về username](#lưu-ý-về-username))
- [ ] Ổ `D:` còn dữ liệu, hoặc có bản `Hera-Backup\<timestamp>\`
- [ ] Internet (chỉ cần khi phải tải lại Godot 86 MB)
- [ ] DSH Desktop đã cài và mở được

---

## Lưu ý về username

Tài liệu này giả định user Windows là `VAN_BEAN`. Nếu tên mới khác, đổi:

- `C:\Users\VAN_BEAN` → `C:\Users\<TEN_MOI>`

Các file có **đường dẫn tuyệt đối** cần sửa sau khi copy:

- `D:\Project\tools\godot\Open-Project.cmd` — đường dẫn `--path` tới project
- `.agents\skills\hera-godot\SKILL.md` — biến `$hera` và đường dẫn project
- `D:\Project\Hera-Backup\backup-hera.ps1` — tham số `-SourceProject`, `-SourceTools`

---

## Cách A — ổ `D:` còn nguyên (thường gặp nhất)

Không cần restore gì. Chỉ cần:

```powershell
# 1. Mo lai DSH session voi workspace = D:\Project\Godot-Game

# 2. Mo Godot editor
& "D:\Project\tools\godot\Open-Project.cmd"

# 3. Trong phien DSH moi, xac minh
& "D:\Project\tools\hera\hera.exe" status
```

Nếu bước 3 báo `no editor`: mở **Project Settings → Plugins** và bật **Hera Agent Godot**.

---

## Cách B — phục hồi từ `Hera-Backup`

### Bước B1: Chạy lại setup (khuyến nghị)

Script setup tự tải lại Godot/hera/addon từ GitHub với SHA256 đã ghim, nên nó luôn cho ra bản sạch:

```powershell
pwsh -ExecutionPolicy Bypass -File "C:\Users\VAN_BEAN\Deepseek Harness\tools\hera-godot\setup-hera.ps1"
```

Nếu không còn thư mục workspace C: (script gốc), lấy từ backup:

```powershell
pwsh -ExecutionPolicy Bypass -File "D:\Project\Hera-Backup\<timestamp>\scripts\setup-hera.ps1"
```

### Bước B2: Khôi phục project game từ backup

```powershell
$backup = "D:\Project\Hera-Backup\<timestamp>"
robocopy "$backup\Godot-Game" "D:\Project\Godot-Game" /E /R:1 /W:1 /NP
```

### Bước B3: Khôi phục hera CLI

```powershell
robocopy "D:\Project\Hera-Backup\<timestamp>\tools-hera" "D:\Project\tools\hera" /E /R:1 /W:1 /NP
```

### Bước B4: Khôi phục token (chỉ khi bạn có bật)

```powershell
# Xem MANIFEST.txt de biet co token hay khong. KHONG in gia tri token ra man hinh.
$dst = "$env:USERPROFILE\.hera-agent-godot"
New-Item -ItemType Directory -Force -Path $dst | Out-Null
Copy-Item "D:\Project\Hera-Backup\<timestamp>\dot-hera-agent-godot\token" $dst -Force
```

> Thư mục `~\.hera-agent-godot\instances\` **không cần** restore — addon tự tạo lại heartbeat
> mỗi lần bạn mở Godot editor.

### Bước B5: Đối chiếu SHA256

```powershell
Get-Content "D:\Project\Hera-Backup\<timestamp>\MANIFEST.txt" | Select-String "sha256"
```

---

## Checklist xác minh

- [ ] `D:\Project\tools\hera\hera.exe version` → `1.1.0`
- [ ] `D:\Project\tools\godot\` có `Godot_v4.7.2-stable_win64.exe` và bản `.console.exe`
- [ ] `D:\Project\Godot-Game\project.godot` tồn tại và có `[editor_plugins]`
- [ ] `D:\Project\Godot-Game\addons\hera_agent_godot\plugin.cfg` tồn tại
- [ ] `D:\Project\Godot-Game\.agents\skills\hera-godot\SKILL.md` tồn tại, frontmatter có `name: hera-godot`
- [ ] Mở phiên DSH mới ở `D:\Project\Godot-Game` → skill `hera-godot` xuất hiện trong catalog
- [ ] Mở Godot → `hera status` thấy editor → `hera smoke --skip-game` pass
- [ ] `hera output --type error` sạch sau khi chạy thử một scene

Chạy kiểm tra tự động:

```powershell
pwsh -ExecutionPolicy Bypass -File "C:\Users\VAN_BEAN\Deepseek Harness\tools\hera-godot\verify-hera.ps1"
```

---

## Troubleshooting

### ❌ `hera status` báo `no editor`

**Nguyên nhân:** Godot chưa mở, hoặc addon chưa bật, hoặc Godot được mở từ một shell bị sandbox
(khi đó addon không ghi được heartbeat).

**Fix:**
1. Mở Godot bằng `Open-Project.cmd` (từ Explorer hoặc `cmd` thường — **không** chạy trong shell của agent).
2. Bật addon ở **Project Settings → Plugins**.
3. `hera instances` — nếu thấy `stale` thì đó là heartbeat hết hạn, không phải "không có editor".

### ❌ `hera` báo lỗi quyền ghi `~\.hera-agent-godot`

Phiên DSH đang bị sandbox giới hạn ghi trong workspace. Chạy lệnh đó một lần với quyền rộng hơn
(agent sẽ xin phê duyệt), hoặc chạy `hera` từ terminal thường của bạn.

### ❌ Setup báo `SHA256 lệch`

File tải hỏng hoặc bị proxy can thiệp. Chạy lại:

```powershell
node "C:\Users\VAN_BEAN\Deepseek Harness\tools\hera-godot\fetch-cache.mjs" --force
```

### ❌ Godot mở nhưng không thấy addon trong danh sách Plugins

Kiểm tra `D:\Project\Godot-Game\addons\hera_agent_godot\plugin.cfg` có tồn tại không. Nếu không,
giải nén lại `hera-agent-godot-addon.zip` vào `D:\Project\Godot-Game\`.

### ❌ Editor data nằm ở `%APPDATA%` thay vì trên ổ D:

Self-contained mode chưa hoạt động với build này. Xem mục `self-contained` trong `MANIFEST.txt`.
Không ảnh hưởng chức năng — chỉ là editor settings nằm trên `C:` và sẽ mất khi cài lại Windows.

---

## Cấu trúc dữ liệu

```
D:\Project\
├── tools\
│   ├── godot\
│   │   ├── Godot_v4.7.2-stable_win64.exe
│   │   ├── Godot_v4.7.2-stable_win64.console.exe
│   │   ├── Open-Project.cmd
│   │   └── editor_data\          # chi khi self-contained mode hoat dong
│   └── hera\
│       └── hera.exe
├── Godot-Game\
│   ├── project.godot
│   ├── addons\hera_agent_godot\
│   ├── scenes\boot\Boot.tscn
│   ├── scripts\main.gd
│   └── .agents\skills\
│       ├── hera-godot\
│       └── hera-godot-ui-theme-qa\
└── Hera-Backup\
    ├── backup-hera.ps1
    ├── RESTORE.md
    └── <YYYY-MM-DD_HHMM>\
        ├── Godot-Game\
        ├── tools-hera\
        ├── dot-hera-agent-godot\
        ├── scripts\
        ├── MANIFEST.txt
        └── RESTORE.md
```

---

**Tài liệu được tạo:** bởi `setup-hera.ps1`
