/* IME bridge shim cho Godot 4.7 web export (mobile) - v3.1 remediation.
 * Godot chỉ bridge composition events từ div.ime vào LineEdit; các bàn phím
 * mobile commit text qua input events (insertText/deleteContentBackward/
 * insertParagraph...) bị bỏ rơi.
 * Shim v3.1 remediation:
 *   (a) Bridge genuine deletions immediately in beforeinput phase (for both empty and non-empty host).
 *       Empty host: preventDefault() to avoid no-op browser drops.
 *       Non-empty host: do NOT preventDefault() to preserve DOM mutation & defaultPrevented=false flow.
 *       Event-scoped duplicate consumption: beforeinput sets deleteHandledInBeforeInput;
 *       the corresponding late input delete consumes the flag without any timer or state drift.
 *       Input-only genuine deletes find the flag false and are bridged directly.
 *   (b) Stateless host discipline: không duy trì shadow mirror để tránh stale drift
 *       khi engine thay đổi độc lập (external clear, submit retain). div.ime luôn được reset rỗng.
 *   (c) Host attributes: áp dụng autocapitalize="none", autocorrect="off", spellcheck="false",
 *       autocomplete="off" lên div.ime để ngăn sentence-context drift từ bàn phím ảo.
 * Không đụng engine, không fork; nhúng qua html/head_include của export preset.
 */
(function () {
	if (window.__godotImeShim) return;
	window.__godotImeShim = true;
	var composing = false;
	var syntheticComposition = false;
	var deleteHandledInBeforeInput = false;

	function isImeTarget(t) {
		if (!t || !t.classList) return false;
		return t.classList.contains('ime') || t.isContentEditable === true;
	}

	function applyHostAttributes(t) {
		if (!t || !t.setAttribute) return;
		t.setAttribute('autocapitalize', 'none');
		t.setAttribute('autocorrect', 'off');
		t.setAttribute('spellcheck', 'false');
		t.setAttribute('autocomplete', 'off');
	}

	if (typeof MutationObserver !== 'undefined') {
		var observer = new MutationObserver(function (mutations) {
			for (var i = 0; i < mutations.length; i++) {
				var m = mutations[i];
				if (m.type === 'childList') {
					for (var j = 0; j < m.addedNodes.length; j++) {
						var n = m.addedNodes[j];
						if (isImeTarget(n)) applyHostAttributes(n);
					}
				}
			}
		});
		if (document.documentElement) {
			observer.observe(document.documentElement, { childList: true, subtree: true });
		}
	}

	document.addEventListener('focusin', function (e) {
		deleteHandledInBeforeInput = false;
		if (isImeTarget(e.target)) applyHostAttributes(e.target);
	}, true);
	document.addEventListener('touchstart', function (e) {
		deleteHandledInBeforeInput = false;
		if (isImeTarget(e.target)) applyHostAttributes(e.target);
	}, true);

	document.addEventListener('compositionstart', function () {
		if (syntheticComposition) return;
		deleteHandledInBeforeInput = false;
		composing = true;
	}, true);
	document.addEventListener('compositionend', function (e) {
		if (syntheticComposition) return;
		composing = false;
		deleteHandledInBeforeInput = false;
		if (e && e.target) {
			applyHostAttributes(e.target);
			if (e.target.textContent) e.target.textContent = '';
		}
	}, true);

	function synthKey(key, code, keyCode, extra) {
		var o = { key: key, code: code, keyCode: keyCode, which: keyCode, bubbles: true, cancelable: true };
		if (extra) { for (var k in extra) { o[k] = extra[k]; } }
		var tgt = document.getElementById('canvas') || document.body || document;
		tgt.dispatchEvent(new KeyboardEvent('keydown', o));
		tgt.dispatchEvent(new KeyboardEvent('keyup', o));
	}

	/* Bridge deletions in beforeinput immediately for both empty and populated host */
	document.addEventListener('beforeinput', function (e) {
		if (composing || !isImeTarget(e.target)) return;
		applyHostAttributes(e.target);
		var it = e.inputType || '';
		var isDel = (it === 'deleteContentBackward' || it === 'deleteWordBackward' ||
		             it === 'deleteContentForward' || it === 'deleteWordForward');
		if (!isDel) return;

		var hostText = e.target.textContent || '';
		if (hostText === '') {
			/* Empty host: preventDefault to stop browser no-op */
			e.preventDefault();
		}
		deleteHandledInBeforeInput = true;
		if (it === 'deleteContentBackward') { synthKey('Backspace', 'Backspace', 8); }
		else if (it === 'deleteWordBackward') { synthKey('Backspace', 'Backspace', 8, { ctrlKey: true }); }
		else if (it === 'deleteContentForward') { synthKey('Delete', 'Delete', 46); }
		else if (it === 'deleteWordForward') { synthKey('Delete', 'Delete', 46, { ctrlKey: true }); }
	}, true);

	/* Bridge input events & enforce stateless host */
	document.addEventListener('input', function (e) {
		if (composing || !isImeTarget(e.target)) return;
		applyHostAttributes(e.target);
		var it = e.inputType || '';
		if (it.indexOf('insertCompositionText') === 0) return; /* Godot tự xử */

		var isDel = (it === 'deleteContentBackward' || it === 'deleteWordBackward' ||
		             it === 'deleteContentForward' || it === 'deleteWordForward');
		if (isDel) {
			if (deleteHandledInBeforeInput) {
				deleteHandledInBeforeInput = false;
				e.target.textContent = '';
				return;
			}
			/* Genuine input-only delete */
			if (it === 'deleteContentBackward') {
				synthKey('Backspace', 'Backspace', 8);
			} else if (it === 'deleteWordBackward') {
				synthKey('Backspace', 'Backspace', 8, { ctrlKey: true });
			} else if (it === 'deleteContentForward') {
				synthKey('Delete', 'Delete', 46);
			} else if (it === 'deleteWordForward') {
				synthKey('Delete', 'Delete', 46, { ctrlKey: true });
			}
			e.target.textContent = '';
			return;
		}

		if (it === 'insertParagraph' || it === 'insertLineBreak') {
			synthKey('Enter', 'Enter', 13);
			e.target.textContent = '';
			return;
		}
		if (it.indexOf('insert') === 0) {
			var data = e.data || (e.target.textContent || '');
			if (!data) return;
			e.target.textContent = '';
			syntheticComposition = true;
			try {
				e.target.dispatchEvent(new CompositionEvent('compositionstart', { bubbles: true, data: '' }));
				e.target.dispatchEvent(new CompositionEvent('compositionupdate', { bubbles: true, data: data }));
				e.target.dispatchEvent(new CompositionEvent('compositionend', { bubbles: true, data: data }));
			} finally {
				syntheticComposition = false;
				e.target.textContent = '';
			}
		}
	}, true);
})();
