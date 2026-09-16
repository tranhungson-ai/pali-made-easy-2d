# Hệ thiết kế parchment v2: một nguồn token duy nhất, có light và dark

## Context

Game dùng chung một hệ thiết kế với dự án `notebooklm-debate` — cùng font
(Literata + Be Vietnam Pro), cùng chủ đề, và trùng khít các token `--surface`,
`--surface-2`, `--ink`, `--ink-soft`, `--ink-faint`, `--line`, `--line-strong`,
`--kim`, `--son`, `--vo-trung`. Hai file của game tự khai báo nguồn gốc này:

- `scripts/ui/main_menu.gd:16` — *"Front-page palette, after the notebooklm-debate parchment design."*
- `scripts/ui/menu_art.gd:3` — *"Front-page backdrop, after the notebooklm-debate design, «trang nghiêm»"*

Nhưng game đang ở **bản cũ** của hệ đó, và ở ba chỗ lệch nhau:

| Chỗ | Hiện trạng đo được |
|---|---|
| `main_menu.gd:20`, `menu_art.gd:7` | `--ground` = `#E4C9A6`; bản mới là `#F6E7D7` |
| `menu_art.gd:13-16` `FLAG_COLORS` | `#3D7BD9 #F5C518 #E0445C #FFFFFF #F08A3C` — tông gốc |
| `journal.gd:27` | nền `Color(0.09, 0.10, 0.13)`, chữ trắng mặc định; không set font |
| `drill_host.gd:60`, `memory_drill.gd:58`, `table_drill.gd:68`, `vocab_drill.gd:80` | nền `Color(0.10, 0.10, 0.13)` v.v. |
| `main_theme.tres` | chỉ có `default_font` + `default_font_size = 16` |

Về dải cờ: `notebooklm-debate` đã **cố ý** sửa tông, và ghi lý do ngay trong
token của nó — *"Đỏ và cam vẫn đậm hơn tông gốc: ở tông gốc chúng chìm vào nền
đất nung."* Game đang dùng đúng tông gốc đã bị bỏ.

Token còn bị **khai báo lặp ở bốn file** (`main_menu.gd`, `menu_art.gd`,
`world.gd`, `player.gd`), nên `menu_art.gd` giữ bản sao `GROUND`/`KIM`/`SON`
của `main_menu.gd`.

### Ràng buộc đo được: font

Pali cần Unicode **Latin Extended Additional**. Đo bằng engine
(`Font.has_char`, đúng bộ 51 ký tự của `scripts/tests/font_audit.gd`):

| Font | Kết quả | Thiếu |
|---|---|---|
| `pali_font.tres` (SystemFont Segoe UI) | OK | — |
| Literata SemiBold / Italic | thiếu 1 | `‟` |
| **Be Vietnam Pro Regular / SemiBold** | **thiếu 7** | **`ṅ ṭ ḍ ṇ ḷ ṃ`** + `‟` |

`resources/theme/README.md` đã cảnh báo đúng ca này: font thiếu nhóm thứ hai sẽ
render Pali thành ô tofu và *"destroys the whole point of a Pali learning game"*.
Be Vietnam Pro là font sans chủ đạo của `notebooklm-debate`; bên đó là app tranh
biện tiếng Việt nên không lộ. Game thì toàn chữ Pali.

### Ràng buộc đo được: dark mode

`DisplayServer.is_dark_mode()` **tồn tại** trong Godot 4.7 (ClassDB xác nhận),
và **an toàn khi gọi headless** — trả `false`, không crash, exit 0.
`DisplayServer.get_color_scheme()` không tồn tại.

## Decision

Game dùng **một nguồn token duy nhất** cho light và dark, và menu, journal, bốn
drill đều đọc từ đó.

1. **Một module token** là nguồn duy nhất cho cả hai chế độ. Nó phải đọc được
   từ hai loại nơi tiêu thụ: `Control` (qua theme override) và code vẽ
   procedural (`menu_art.gd` dùng `draw_rect` / `draw_polyline`).
2. **Light** theo đúng token của bản mới: `--ground #F6E7D7`, dải cờ
   `--nila #1F4E8C`, `--pita #D9A521`, `--lohita #B02440`, `--odata #FFFFFF`,
   `--manjittha #C25C1C`, thêm `--ok #2A6B45` / `--bad #96201F`. Các token còn
   lại giữ nguyên giá trị đang dùng vì đã khớp.
3. **Dark** là một bảng token đầy đủ (không chỉ đổi nền): `#1A110C`, `#241811`,
   `#2E2017`, mực `#F5E7D8`, `#BFA28B`, `#907563`, đường `#3D2A1E`, `#543A28`,
   cờ `#6FA3E8`, `#EFC44E`, `#E4667C`, `#F5E7D8`, `#F0954A`, `#DCB45C`,
   `#E0704F`, `--ok #6FC79A`, `--bad #E58585`. Chế độ chọn theo
   `DisplayServer.is_dark_mode()`.
4. **Typography theo vai trò, không theo sở thích.** Chữ Pali (given, answer,
   vocabulary, table cell) dùng **Literata**; chữ Việt/UI (nút, nhãn, tiêu đề
   tiếng Việt) dùng **Be Vietnam Pro**. Ký tự `‟` mà Literata thiếu được phủ
   bằng fallback Segoe UI.
5. **Journal và bốn drill rời nền tối** sang hệ parchment, ở cả hai chế độ.

## Alternatives considered

- **Bê nguyên Be Vietnam Pro như `notebooklm-debate`.** Loại: đo được thiếu sáu
  ký tự Pali, sẽ thành ô tofu. Đây là lý do yêu cầu "giống giao diện kia" không
  thể áp nguyên xi.
- **Giữ SystemFont Segoe UI cho mọi chữ Pali.** Loại: an toàn nhất nhưng mất cặp
  serif + sans đặc trưng của hệ đích ở đúng phần nội dung là trọng tâm của game.
- **Chỉ sửa giá trị tại chỗ, không tách token.** Loại: dark mode sẽ phải sửa
  bốn nơi trở lên, và tái diễn đúng tình trạng lệch tông đang có.
- **Dùng Godot `Theme` resource làm nguồn duy nhất.** Loại một phần: Theme phủ
  tốt `Control`, nhưng `menu_art.gd` vẽ bằng `draw_rect`/`draw_polyline` nên
  không đọc được Theme. Module token phải phục vụ cả hai.
- **Bỏ hẳn Be Vietnam Pro, dùng Literata cho tất cả.** Loại: mất cặp serif+sans
  của hệ đích, và Literata vẫn thiếu `‟`.

## Consequences

- Đổi màu về sau chỉ còn một chỗ.
- `scripts/tests/font_audit.gd` và `qa_probe.gd` hiện **chỉ kiểm tra
  `pali_font.tres`** theo đường dẫn cố định. Thêm Literata/BVP vào game mà không
  mở rộng instrument thì gate vẫn xanh dù chữ Pali hỏng. Việc mở rộng này **nằm
  trong** phạm vi quyết định này, không phải việc phụ.
- **Không kỳ vọng cải thiện:** bố cục, chuỗi hiển thị, và bảng màu cảnh quan
  ngoài trời. Quyết định này không hứa gì về chúng.
- Chữ trên nền mới cần được kiểm tương phản; đổi nền mà giữ nguyên màu chữ là
  cách hỏng phổ biến nhất của loại việc này.

## Non-goals

- Không đổi bố cục, kích thước, vị trí, hay chuỗi hiển thị.
- Không đụng bảng màu cảnh quan: `world.gd:23` (`0.16,0.20,0.14`),
  `place_art.gd:37` (`0.15,0.23,0.19`), `player.gd`.
- Không bundle font libre, không đổi `pali_font.tres` khỏi SystemFont.
- Không làm cơ chế chuyển theme bằng tay trong game — chỉ theo hệ thống.

## Deferred

- **Bật/tắt dark mode trong game (nút gạt).** Kích hoạt khi: có người chơi phản
  hồi rằng họ muốn khác cài đặt hệ thống. Module token đã tách sẵn nên khi đó chỉ
  là thêm một nguồn chọn chế độ.
- **Bundle font libre khi phát hành.** Kích hoạt khi: dự án được phát hành ra
  ngoài phạm vi cá nhân — `resources/theme/README.md` đã nêu điều kiện này từ
  trước (Segoe UI là font hệ thống, không được phân phối kèm).
