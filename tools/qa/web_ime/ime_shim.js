/* IME bridge shim cho Godot 4.7 web export (mobile) - v3.2 browser-faithful remediation.
 * Godot chỉ bridge composition events từ div.ime vào LineEdit; các bàn phím
 * mobile commit text qua input events (insertText/deleteContentBackward/
 * insertParagraph...) bị bỏ rơi.
 * Shim v3.2 browser-faithful remediation (no gesture state):
 *   (a) Browser-faithful deletion: trong trình duyệt thật, beforeinput delete
 *       (deleteContentBackward) là cancelable; nếu gọi preventDefault(), browser
 *       không thay đổi DOM và không phát sinh sự kiện input cho cử chỉ đó.
 *       Do đó:
 *       - beforeinput delete: LUÔN LUÔN e.preventDefault(), synthKey(...), clear host.
 *         Áp dụng đồng nhất cho cả empty host và populated host.
 *       - input delete: LUÔN LUÔN synthKey(...), clear host.
 *   (b) Không lưu trạng thái cử chỉ (no gesture state): loại bỏ hoàn toàn
 *       deleteHandledInBeforeInput, không dùng cờ, không dùng window thời gian,
 *       không setTimeout hay Date.now(). Sau preventDefault(), không có input
 *       nào thuộc về cử chỉ đã bridge; mọi input delete đến đều là cử chỉ độc lập.
 *   (c) Stateless host discipline: div.ime luôn được reset rỗng (textContent = '').
 *   (d) Host attributes: áp dụng autocapitalize="none", autocorrect="off", spellcheck="false",
 *       autocomplete="off" lên div.ime để ngăn sentence-context drift từ bàn phím ảo.
 * Không đụng engine, không fork; nhúng qua html/head_include của export preset.
 */
(function () {
	if (window.__godotImeShim) return;
	window.__godotImeShim = true;
	var composing = false;
	var syntheticComposition = false;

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
		if (isImeTarget(e.target)) applyHostAttributes(e.target);
	}, true);
	document.addEventListener('touchstart', function (e) {
		if (isImeTarget(e.target)) applyHostAttributes(e.target);
	}, true);

	document.addEventListener('compositionstart', function () {
		if (syntheticComposition) return;
		composing = true;
	}, true);
	document.addEventListener('compositionend', function (e) {
		if (syntheticComposition) return;
		composing = false;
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

	/* Bridge deletions in beforeinput: always preventDefault, synthKey, clear host */
	document.addEventListener('beforeinput', function (e) {
		if (composing || !isImeTarget(e.target)) return;
		applyHostAttributes(e.target);
		var it = e.inputType || '';
		var isDel = (it === 'deleteContentBackward' || it === 'deleteWordBackward' ||
		             it === 'deleteContentForward' || it === 'deleteWordForward');
		if (!isDel) return;

		e.preventDefault();
		if (it === 'deleteContentBackward') { synthKey('Backspace', 'Backspace', 8); }
		else if (it === 'deleteWordBackward') { synthKey('Backspace', 'Backspace', 8, { ctrlKey: true }); }
		else if (it === 'deleteContentForward') { synthKey('Delete', 'Delete', 46); }
		else if (it === 'deleteWordForward') { synthKey('Delete', 'Delete', 46, { ctrlKey: true }); }
		e.target.textContent = '';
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
			/* Independent input delete: always synthKey and clear host */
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
