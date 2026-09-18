extends RefCounted

## Vietnamese UI strings.
##
## The interface language is Vietnamese while the *content* stays Pali/English,
## exactly as the textbook prints it (e.g. "vasati (he) dwells").  Keeping every
## user-facing string in one dictionary means the UI can be translated later
## without hunting through scenes.
##
## Usage:
##   Strings.t(STRINGS.TITLE)
##   Strings.tf(STRINGS.PUNNA_TOTAL, [120])
##
## Deliberately a plain dictionary rather than Godot's CSV/gettext pipeline:
## one language, one file, no import step.  Switch to `tr()` + CSV when a second
## language is genuinely needed.

const TITLE := "title"
const SUBTITLE := "subtitle"
const START := "start"
const CONTINUE := "continue"
const QUIT := "quit"
const BACK := "back"

# --- HUD ---
const PUNNA_LABEL := "punna_label"
const PUNNA_TOTAL := "punna_total"
const QUEST_LABEL := "quest_label"
const LESSON_LABEL := "lesson_label"

# --- drills ---
const CHECK := "check"
const SKIP := "skip"
const NEXT := "next"
const HINT := "hint"
const REVEAL := "reveal"
const PRACTICE_MODE := "practice_mode"
const NO_KEY_NOTICE := "no_key_notice"
const YOUR_ANSWER := "your_answer"
const CORRECT := "correct"
const ALMOST := "almost"
const WRONG := "wrong"
const TYPING_HINT := "typing_hint"

# --- feedback ---
const FB_CORRECT := "fb_correct"
const FB_ALMOST := "fb_almost"
const FB_WRONG := "fb_wrong"

# --- merit (Puññaṃ) ---
const MERIT_EARNED := "merit_earned"
const MERIT_DANA := "merit_dana"
const MERIT_SILA := "merit_sila"
const MERIT_BHAVANA := "merit_bhavana"
const SHRINE_TITLE := "shrine_title"
const SHRINE_LOCKED := "shrine_locked"
const SHRINE_UNLOCK := "shrine_unlock"

# --- navigation / actions ---
const ACTION_INTERACT := "action_interact"
const ACTION_JOURNAL := "action_journal"
const ACTION_PAUSE := "action_pause"

# --- errors ---
const ERR_NO_CONTENT := "err_no_content"
const ERR_SAVE_FAILED := "err_save_failed"
const ERR_SAVE_LOAD_FAILED := "err_save_load_failed"

const STRINGS := {
	TITLE: "Pali Made Easy",
	SUBTITLE: "Hành trình học Pali",
	START: "Bắt đầu",
	CONTINUE: "Tiếp tục",
	QUIT: "Thoát",
	BACK: "Quay lại",

	PUNNA_LABEL: "Puññaṃ (Phước)",
	PUNNA_TOTAL: "Puññaṃ: {0}",
	QUEST_LABEL: "Nhiệm vụ",
	LESSON_LABEL: "Bài {0}",

	CHECK: "Kiểm tra",
	SKIP: "Bỏ qua",
	NEXT: "Tiếp",
	HINT: "Gợi ý",
	REVEAL: "Xem đáp án",
	PRACTICE_MODE: "Luyện tập",
	NO_KEY_NOTICE: "Bài này chưa có đáp án chuẩn — tự đối chiếu với đáp án.",
	YOUR_ANSWER: "Trả lời của bạn",
	CORRECT: "Đúng",
	ALMOST: "Gần đúng",
	WRONG: "Chưa đúng",
	TYPING_HINT: "Gõ câu trả lời bằng tiếng Pali…",

	FB_CORRECT: "Chính xác!",
	FB_ALMOST: "Đúng từ rồi, nhưng thiếu dấu: {0}",
	FB_WRONG: "Chưa đúng. Đáp án: {0}",

	MERIT_EARNED: "Nhận được {0} phước",
	MERIT_DANA: "Bố thí (dāna)",
	MERIT_SILA: "Giới hạnh (sīla)",
	MERIT_BHAVANA: "Tu tập (bhāvanā)",
	SHRINE_TITLE: "Điện thờ (Cetiya)",
	SHRINE_LOCKED: "Cần {0} phước để mở",
	SHRINE_UNLOCK: "Mở khóa",

	ACTION_INTERACT: "Nói chuyện / Tương tác",
	ACTION_JOURNAL: "Nhật ký",
	ACTION_PAUSE: "Tạm dừng",

	ERR_NO_CONTENT: "Không tìm thấy nội dung bài học trong data/lessons.",
	ERR_SAVE_FAILED: "Không lưu được tiến độ.",
	ERR_SAVE_LOAD_FAILED: "Không thể tải dữ liệu lưu. Bắt đầu bài học mới.",
}


static func t(key: String) -> String:
	return STRINGS.get(key, key)


## Minimal positional formatting: tf("{0} phước", [10]) -> "10 phước".
static func tf(key: String, args: Array) -> String:
	var s := t(key)
	for i in args.size():
		s = s.replace("{%d}" % i, str(args[i]))
	return s