extends RefCounted

const DesignTokens := preload("res://scripts/ui/design_tokens.gd")

## Font glyph audit by typography role.
##
## Pali needs characters from Latin Extended Additional (ṭ ḍ ṇ ḷ ṃ ṅ). If the
## font assigned to the Pali role lacks them, the game shows tofu boxes and the
## language content becomes unreadable.
##
## UI and display roles require Vietnamese diacritics to render Vietnamese text.
##
## This script asks the *engine* whether the font assigned to each typography
## role by DesignTokens can render every character we depend on, rather than
## trusting the font's documentation.
##
## Run through the live editor:
##   hera eval 'load("res://scripts/tests/font_audit.gd").new().audit()'

const ROLES: Array[String] = [
	DesignTokens.ROLE_PALI,
	DesignTokens.ROLE_UI,
	DesignTokens.ROLE_DISPLAY,
]

## Every character the textbook content uses: the full Pali alphabet the book
## teaches (front matter, page 11) plus the „ ‟ quotation marks it prints.
const PALI_ALPHABET := "aāiīuūeo" \
	+ "k kh g gh ṅ " \
	+ "c ch j jh ñ " \
	+ "ṭ h ḍ h ṇ " \
	+ "t th d dh n " \
	+ "p ph b bh m " \
	+ "y v r l s h ḷ ṃ"

const QUOTE_MARKS := "„‟"

## Vietnamese characters with diacritics (lowercase and uppercase) required
## for UI and display roles.
const VI_CHARACTERS := (
	"àáảãạăằắẳẵặâầấẩẫậèéẻẽẹêềếểễệìíỉĩịòóỏõọôồốổỗộơờớởỡợùúủũụưừứửữựỳýỷỹỵđ"
	+ "ÀÁẢÃẠĂẰẮẲẴẶÂẦẤẨẪẬÈÉẺẼẸÊỀẾỂỄỆÌÍỈĨỊÒÓỎÕỌÔỒỐỔỖỘƠỜỚỞỠỢÙÚỦŨỤƯỪỨỬỮỰỲÝỶỸỴĐ"
)


func expected_chars(role: String = DesignTokens.ROLE_PALI) -> String:
	match role:
		DesignTokens.ROLE_PALI:
			## The alphabet string is written with spaces for readability; strip them.
			var out := ""
			for ch in PALI_ALPHABET:
				if ch != " ":
					out += ch
			return out + QUOTE_MARKS
		DesignTokens.ROLE_UI, DesignTokens.ROLE_DISPLAY:
			return VI_CHARACTERS
		_:
			return ""


func audit_role(role: String) -> Dictionary:
	var font_regular: Font = DesignTokens.get_font(role, false)
	var font_bold: Font = DesignTokens.get_font(role, true)
	if font_regular == null:
		return {
			"ok": false,
			"role": role,
			"resolved_font": "?",
			"checked": 0,
			"missing": "",
			"missing_list": [],
			"missing_formatted": "",
			"error": "could not load regular font for role '%s'" % role,
		}

	var target_chars := expected_chars(role)
	var missing := ""
	var missing_list: Array[String] = []
	var checked := 0

	for ch in target_chars:
		checked += 1
		var code := ch.unicode_at(0)
		var ok_reg := font_regular.has_char(code)
		var ok_bold := font_bold.has_char(code) if font_bold != null else true
		if not ok_reg or not ok_bold:
			if not missing_list.has(ch):
				missing_list.append(ch)
				missing += ch

	var font_name := font_regular.get_font_name()
	if font_bold != null and font_bold != font_regular:
		var bold_name := font_bold.get_font_name()
		if bold_name != font_name and not bold_name.is_empty():
			font_name = "%s / %s" % [font_name, bold_name]

	return {
		"ok": missing.is_empty(),
		"role": role,
		"resolved_font": font_name,
		"checked": checked,
		"missing": missing,
		"missing_list": missing_list,
		"missing_formatted": " ".join(missing_list),
	}


func audit() -> Dictionary:
	var roles_result := {}
	var all_ok := true
	var total_checked := 0
	var failing_roles: Array[String] = []
	var summary_missing: Array[String] = []
	var resolved_fonts: Array[String] = []

	for role in ROLES:
		var r_audit := audit_role(role)
		roles_result[role] = r_audit
		total_checked += int(r_audit.get("checked", 0))
		if not bool(r_audit.get("ok", false)):
			all_ok = false
			failing_roles.append(role)
			var m_str: String = r_audit.get("missing_formatted", "")
			if m_str.is_empty():
				m_str = r_audit.get("missing", "")
			summary_missing.append("role '%s' missing: %s" % [role, m_str])
		var rf: String = r_audit.get("resolved_font", "")
		if not rf.is_empty() and not resolved_fonts.has(rf):
			resolved_fonts.append(rf)

	var report_str := ""
	if all_ok:
		report_str = "ok=true (pali: ok, ui: ok, display: ok)"
	else:
		report_str = "ok=false - " + "; ".join(summary_missing)

	return {
		"ok": all_ok,
		"roles": roles_result,
		"failing_roles": failing_roles,
		"checked": total_checked,
		"missing": "; ".join(summary_missing) if not all_ok else "",
		"resolved_font": ", ".join(resolved_fonts),
		"report": report_str,
	}
