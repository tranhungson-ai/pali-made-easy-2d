/* IME bridge shim cho Godot 4.7 web export (mobile) - v3.
 * Godot chỉ bridge composition events từ div.ime vào LineEdit; các bàn phím
 * mobile commit text qua input events (insertText/deleteContentBackward/
 * insertParagraph...) bị bỏ rơi.
 * Shim v3:
 *   (a) Bridge deletions in beforeinput phase khi host RỖNG (browser no-op & drops input event).
 *       Khi host KHÔNG rỗng, để browser tự sửa DOM và xử lý ở pha input (không double-delete).
 *   (b) Shadow mirror: theo dõi chuỗi text, ghi ngược lại div.ime.textContent sau khi Godot
 *       xử lý xong (đặt caret ở cuối), không can thiệp khi composing === true.
 * Không đụng engine, không fork; nhúng qua html/head_include của export preset.
 */
(function () {
	if (window.__godotImeShim) return;
	window.__godotImeShim = true;
	var composing = false;
	var syntheticComposition = false;
	var shadow = '';

	document.addEventListener('compositionstart', function () {
		if (!syntheticComposition) composing = true;
	}, true);
	document.addEventListener('compositionend', function (e) {
		if (syntheticComposition) return;
		composing = false;
		if (e && e.data) {
			shadow += e.data;
			syncMirror(e.target);
		}
	}, true);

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

	function deleteWord(s) {
		var i = s.length;
		while (i > 0 && s.charAt(i - 1) === ' ') { i--; }
		while (i > 0 && s.charAt(i - 1) !== ' ') { i--; }
		return s.slice(0, i);
	}

	function applyDelete(it) {
		if (it === 'deleteContentBackward') {
			shadow = shadow.slice(0, -1);
		} else if (it === 'deleteWordBackward' || it === 'deleteWordForward') {
			shadow = deleteWord(shadow);
		} else if (it === 'deleteContentForward') {
			shadow = shadow.slice(0, -1);
		}
	}

	function syncMirror(target) {
		setTimeout(function () {
			if (composing) return;
			var tgt = target || document.querySelector('div.ime');
			if (!tgt) return;
			tgt.textContent = shadow;
			try {
				var sel = window.getSelection();
				if (sel) {
					var range = document.createRange();
					range.selectNodeContents(tgt);
					range.collapse(false);
					sel.removeAllRanges();
					sel.addRange(range);
				}
			} catch (err) {}
		}, 0);
	}

	/* (a) Bridge deletions in beforeinput when host is EMPTY */
	document.addEventListener('beforeinput', function (e) {
		if (composing || !isImeTarget(e.target)) return;
		var it = e.inputType || '';
		var isDel = (it === 'deleteContentBackward' || it === 'deleteWordBackward' ||
		             it === 'deleteContentForward' || it === 'deleteWordForward');
		if (!isDel) return;

		var hostText = e.target.textContent || '';
		if (hostText === '') {
			/* Browser will no-op and fire NO input event when host is empty.
			 * Call preventDefault() and dispatch synthetic key. */
			e.preventDefault();
			if (it === 'deleteContentBackward') { synthKey('Backspace', 'Backspace', 8); applyDelete(it); }
			else if (it === 'deleteWordBackward') { synthKey('Backspace', 'Backspace', 8, { ctrlKey: true }); applyDelete(it); }
			else if (it === 'deleteContentForward') { synthKey('Delete', 'Delete', 46); applyDelete(it); }
			else if (it === 'deleteWordForward') { synthKey('Delete', 'Delete', 46, { ctrlKey: true }); applyDelete(it); }
			syncMirror(e.target);
		}
		/* If host is not empty, do NOT preventDefault; browser fires input event and input listener handles it. */
	}, true);

	/* Bridge input events & shadow mirror writes */
	document.addEventListener('input', function (e) {
		if (composing || !isImeTarget(e.target)) return;
		var it = e.inputType || '';
		if (it.indexOf('insertCompositionText') === 0) return; /* Godot tự xử */

		if (it === 'deleteContentBackward') {
			synthKey('Backspace', 'Backspace', 8);
			applyDelete(it);
			syncMirror(e.target);
			return;
		}
		if (it === 'deleteWordBackward') {
			synthKey('Backspace', 'Backspace', 8, { ctrlKey: true });
			applyDelete(it);
			syncMirror(e.target);
			return;
		}
		if (it === 'deleteContentForward') {
			synthKey('Delete', 'Delete', 46);
			applyDelete(it);
			syncMirror(e.target);
			return;
		}
		if (it === 'deleteWordForward') {
			synthKey('Delete', 'Delete', 46, { ctrlKey: true });
			applyDelete(it);
			syncMirror(e.target);
			return;
		}
		if (it === 'insertParagraph' || it === 'insertLineBreak') {
			shadow = '';
			synthKey('Enter', 'Enter', 13);
			syncMirror(e.target);
			return;
		}
		if (it.indexOf('insert') === 0) {
			var data = e.data || (e.target.textContent || '');
			if (!data) return;
			shadow += data;
			e.target.textContent = '';
			syntheticComposition = true;
			try {
				e.target.dispatchEvent(new CompositionEvent('compositionstart', { bubbles: true, data: '' }));
				e.target.dispatchEvent(new CompositionEvent('compositionupdate', { bubbles: true, data: data }));
				e.target.dispatchEvent(new CompositionEvent('compositionend', { bubbles: true, data: data }));
			} finally {
				syntheticComposition = false;
			}
			syncMirror(e.target);
		}
	}, true);
})();
