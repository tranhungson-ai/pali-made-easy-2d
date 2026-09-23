/* IME bridge shim cho Godot 4.7 web export (mobile).
 * Godot chỉ bridge composition events từ div.ime vào LineEdit; các bàn phím
 * mobile commit text qua input events (insertText/deleteContentBackward/
 * insertParagraph...) bị bỏ rơi. Shim này nghe input events (capture) và
 * phát lại thành sự kiện mà Godot hiểu:
 *   - insert*  → composition sequence trên chính div.ime
 *   - delete*  → synthetic Backspace/Delete keydown+keyup trên canvas
 *   - insertParagraph/insertLineBreak → synthetic Enter (ui_accept → text_submitted)
 * Không đụng engine, không fork; nhúng qua html/head_include của export preset.
 */
(function () {
	if (window.__godotImeShim) return;
	window.__godotImeShim = true;
	var composing = false;
	document.addEventListener('compositionstart', function () { composing = true; }, true);
	document.addEventListener('compositionend', function () { composing = false; }, true);

	function isImeTarget(t) {
		if (!t || !t.classList) return false;
		return t.classList.contains('ime') || t.isContentEditable === true;
	}
	function synthKey(key, code, keyCode, extra) {
		var o = { key: key, code: code, keyCode: keyCode, which: keyCode, bubbles: true, cancelable: true };
		if (extra) { for (var k in extra) { o[k] = extra[k]; } }
		var tgt = document.getElementById('canvas') || document.body || document;
		tgt.dispatchEvent(new KeyboardEvent('keydown', o));
		tgt.dispatchEvent(new KeyboardEvent('keyup', o));
	}
	document.addEventListener('input', function (e) {
		if (composing || !isImeTarget(e.target)) return;
		var it = e.inputType || '';
		if (it.indexOf('insertCompositionText') === 0) return; /* Godot tự xử */
		if (it === 'deleteContentBackward') { synthKey('Backspace', 'Backspace', 8); return; }
		if (it === 'deleteWordBackward') { synthKey('Backspace', 'Backspace', 8, { ctrlKey: true }); return; }
		if (it === 'deleteContentForward') { synthKey('Delete', 'Delete', 46); return; }
		if (it === 'deleteWordForward') { synthKey('Delete', 'Delete', 46, { ctrlKey: true }); return; }
		if (it === 'insertParagraph' || it === 'insertLineBreak') { synthKey('Enter', 'Enter', 13); return; }
		if (it.indexOf('insert') === 0) {
			var data = e.data || (e.target.textContent || '');
			if (!data) return;
			e.target.textContent = '';
			e.target.dispatchEvent(new CompositionEvent('compositionstart', { bubbles: true, data: '' }));
			e.target.dispatchEvent(new CompositionEvent('compositionupdate', { bubbles: true, data: data }));
			e.target.dispatchEvent(new CompositionEvent('compositionend', { bubbles: true, data: data }));
		}
	}, true);
})();
