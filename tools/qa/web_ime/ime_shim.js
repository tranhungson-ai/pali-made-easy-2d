/* IME bridge shim cho Godot 4.7 web export (mobile) - v8 beforeinput-only delete bridging.
 * Godot chỉ bridge composition events từ div.ime vào LineEdit; các bàn phím
 * mobile commit text qua input events (insertText/deleteContentBackward/
 * insertParagraph...) bị bỏ rơi.
 * Shim v8:
 *   Layer 1: Host accumulates full text. Insert appends data; delete trims count.
 *            Caret is kept at end so GBoard sees full word context for Telex substitution.
 *   Layer 2: Game publishes window.__imeEngineText via JavaScriptBridge.
 *            Shim self-corrects against window.__imeEngineText if divergent after settle.
 *   Delete bridging: beforeinput bridges delete exclusively and prevents default.
 *            Input delete echoes are dropped entirely; independent input deletes increment
 *            telemetry counter without bridging.
 * Telemetry overlay: gated behind ?imelog=1 (surfaces independent-del counter).
 * Host retention diagnostic: gated behind ?imekeep=1 (now production default in v4/v5).
 * Bare contenteditable diagnostic: gated behind ?imeshim=0 (Diagnostic 3: completely disable shim bridging).
 * Không đụng engine, không fork; nhúng qua html/head_include của export preset.
 */
(function () {
	if (window.__godotImeShim) return;
	window.__godotImeShim = true;
	var composing = false;
	var syntheticComposition = false;
	var independentInputDeleteCount = 0;
	var observedInputDeleteTypes = [];
	if (typeof window !== 'undefined') {
		window.__imeIndependentInputDeleteCount = 0;
		window.__imeObservedDeleteTypes = observedInputDeleteTypes;
	}
	var obsBeforeInputDeleteSeen = false;
	var obsLastBeforeInputDeleteTime = 0;
	var imelog = (typeof location !== 'undefined' && location.search && location.search.indexOf('imelog=1') !== -1);
	var imekeep = (typeof location !== 'undefined' && location.search && location.search.indexOf('imekeep=1') !== -1);
	var noShim = (typeof location !== 'undefined' && location.search && location.search.indexOf('imeshim=0') !== -1);

	var overlay = null;
	var logLines = [];
	var BS = String.fromCharCode(92);
	var lastHostPoll = null;
	var hostBeforeInput = '';
	var lastGestureTime = 0;
	var GESTURE_SETTLE_MS = 120;

	function toAscii(s) {
		if (s == null) return '';
		s = String(s);
		var out = '';
		for (var i = 0; i < s.length; i++) {
			var c = s.charCodeAt(i);
			if (c >= 32 && c <= 126) {
				out += s.charAt(i);
			} else if (c === 10) {
				out += BS + 'n';
			} else if (c === 13) {
				out += BS + 'r';
			} else if (c === 9) {
				out += BS + 't';
			} else if (c < 256) {
				var h = c.toString(16);
				out += BS + 'x' + (h.length === 1 ? '0' + h : h);
			} else {
				var u = c.toString(16);
				while (u.length < 4) u = '0' + u;
				out += BS + 'u' + u;
			}
		}
		return out;
	}

	function updateOverlay() {
		if (!overlay) return;
		var typesStr = observedInputDeleteTypes.length > 0 ? (' types=' + observedInputDeleteTypes.join(',')) : '';
		var hdr = '[independent-del: ' + independentInputDeleteCount + typesStr + ']';
		overlay.textContent = hdr + String.fromCharCode(10) + logLines.join(String.fromCharCode(10));
	}

	function appendLog(line) {
		if (!overlay) return;
		logLines.push(line);
		while (logLines.length > 40) logLines.shift();
		updateOverlay();
	}

	function logEvent(firstLine) {
		appendLog(firstLine);
		var eng = (typeof window !== 'undefined' && window.__kb && typeof window.__kb.text !== 'undefined') ? toAscii(window.__kb.text) : '<no __kb>';
		appendLog('engine=' + eng);
	}

	function getTargetRangesStr(e) {
		if (!e || typeof e.getTargetRanges !== 'function') return '<none>';
		try {
			var ranges = e.getTargetRanges();
			if (ranges && ranges.length > 0) {
				var parts = [];
				for (var ri = 0; ri < ranges.length; ri++) {
					parts.push(ranges[ri].startOffset + ':' + ranges[ri].endOffset);
				}
				return parts.join(',');
			}
			return '[]';
		} catch (ex) {
			return '<err>';
		}
	}

	function getDeleteCount(e) {
		if (e && typeof e.getTargetRanges === 'function') {
			try {
				var ranges = e.getTargetRanges();
				if (ranges && ranges.length > 0) {
					var count = 0;
					for (var i = 0; i < ranges.length; i++) {
						var r = ranges[i];
						var diff = (typeof r.endOffset === 'number' && typeof r.startOffset === 'number')
							? (r.endOffset - r.startOffset) : 0;
						if (diff > 0) count += diff;
					}
					return count;
				}
			} catch (ex) {}
		}
		return 1;
	}

	function setHostCaretAtEnd(target) {
		if (!target) return;
		try {
			var sel = (typeof window !== 'undefined' && window.getSelection) ? window.getSelection() : null;
			if (!sel) return;
			var range = document.createRange();
			range.selectNodeContents(target);
			range.collapse(false);
			sel.removeAllRanges();
			sel.addRange(range);
		} catch (ex) {}
	}

	function updateHostAfterDelete(target, count) {
		if (!target) return;
		var cur = target.textContent || '';
		if (cur.length > 0) {
			target.textContent = cur.slice(0, Math.max(0, cur.length - count));
			setHostCaretAtEnd(target);
			hostBeforeInput = target.textContent;
		}
	}

	function syncWithEngine() {
		if (noShim || composing || syntheticComposition) return;
		if (typeof window === 'undefined' || typeof window.__imeEngineText === 'undefined' || window.__imeEngineText === null) {
			return;
		}
		if (Date.now() - lastGestureTime < GESTURE_SETTLE_MS) {
			return;
		}
		var ime = document.querySelector('div.ime, [contenteditable]');
		if (!ime) return;
		var engText = String(window.__imeEngineText);
		var curText = ime.textContent || '';
		if (curText !== engText) {
			ime.textContent = engText;
			setHostCaretAtEnd(ime);
			hostBeforeInput = engText;
			if (imelog) {
				logEvent('[host-sync] prev=' + toAscii(curText) + ' eng=' + toAscii(engText));
			}
		}
	}
	setInterval(syncWithEngine, 50);

	if (imelog) {
		overlay = document.createElement('pre');
		overlay.id = '__ime_overlay';
		overlay.setAttribute('style', 'position:fixed;top:0;left:0;z-index:2147483647;pointer-events:none;background:rgba(0,0,0,0.85);color:#39ff14;font-family:monospace;font-size:10px;line-height:1.2;margin:0;padding:4px;max-width:96vw;max-height:45vh;overflow:hidden;white-space:pre-wrap;word-break:break-all;');
		var readyTag = '[imelog=1';
		if (noShim) readyTag += ' imeshim=0';
		if (imekeep) readyTag += ' imekeep=1 (prod default)';
		readyTag += '] ready';
		appendLog(readyTag);

		function mountOverlay() {
			var root = document.body || document.documentElement;
			if (root && !document.getElementById('__ime_overlay')) {
				root.appendChild(overlay);
			}
		}
		if (document.body || document.documentElement) {
			mountOverlay();
		}
		if (document.readyState === 'loading') {
			document.addEventListener('DOMContentLoaded', mountOverlay);
		}

		/* Polling 250ms: detect background textContent changes on host */
		setInterval(function () {
			var ime = document.querySelector('div.ime, [contenteditable]');
			if (!ime) return;
			var cur = ime.textContent || '';
			if (lastHostPoll !== null && cur !== lastHostPoll) {
				logEvent('[host-changed] h=' + toAscii(cur) + ' prev=' + toAscii(lastHostPoll));
			}
			lastHostPoll = cur;
		}, 250);

		/* Repaint overlay and log independent delete telemetry asynchronously outside event loop */
		var lastLoggedDelCount = 0;
		var lastOverlayDelCount = -1;
		var lastOverlayTypesLen = -1;
		setInterval(function () {
			if (independentInputDeleteCount !== lastLoggedDelCount) {
				var delTypes = observedInputDeleteTypes.join(',');
				logEvent('[independent-del] COUNT=' + independentInputDeleteCount + (delTypes ? ' types=' + toAscii(delTypes) : ''));
				lastLoggedDelCount = independentInputDeleteCount;
			}
			if (independentInputDeleteCount !== lastOverlayDelCount || observedInputDeleteTypes.length !== lastOverlayTypesLen) {
				lastOverlayDelCount = independentInputDeleteCount;
				lastOverlayTypesLen = observedInputDeleteTypes.length;
				updateOverlay();
			}
		}, 100);
	}

	function isImeTarget(t) {
		if (!t || !t.classList) return false;
		return t.classList.contains('ime') || t.isContentEditable === true;
	}

	function applyHostAttributes(t) {
		if (noShim) return;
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

	var eventTarget = (typeof window !== 'undefined' ? window : document);
	eventTarget.addEventListener('focusin', function (e) {
		obsBeforeInputDeleteSeen = false;
		obsLastBeforeInputDeleteTime = 0;
		if (isImeTarget(e.target)) applyHostAttributes(e.target);
	}, true);
	eventTarget.addEventListener('focusout', function (e) {
		obsBeforeInputDeleteSeen = false;
		obsLastBeforeInputDeleteTime = 0;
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
		if (noShim) return;
		if (e && e.target) {
			applyHostAttributes(e.target);
		}
	}, true);

	if (imelog) {
		var compEvs = ['compositionstart', 'compositionupdate', 'compositionend'];
		for (var ci = 0; ci < compEvs.length; ci++) {
			(function (evName) {
				document.addEventListener(evName, function (e) {
					if (!isImeTarget(e.target)) return;
					var src = syntheticComposition ? 'shim' : 'browser';
					var cData = typeof e.data !== 'undefined' ? toAscii(e.data) : '<none>';
					var cHostPre = toAscii((e.target && e.target.textContent) || '');
					var targetEl = e.target;
					setTimeout(function () {
						var cHostPost = toAscii((targetEl && targetEl.textContent) || '');
						logEvent('[' + evName + '] src=' + src + ' d=' + cData + ' hPre=' + cHostPre + ' hPost=' + cHostPost);
					}, 0);
				}, true);
			})(compEvs[ci]);
		}
	}

	function synthKey(key, code, keyCode, extra) {
		if (imelog) {
			var modStr = '';
			if (extra) {
				for (var m in extra) {
					if (extra[m]) modStr += ' ' + m + '=' + extra[m];
				}
			}
			logEvent('[synthKey(shim)] key=' + toAscii(key) + ' code=' + toAscii(code) + (modStr || ' nomod'));
		}
		var o = { key: key, code: code, keyCode: keyCode, which: keyCode, bubbles: true, cancelable: true };
		if (extra) { for (var k in extra) { o[k] = extra[k]; } }
		var tgt = document.getElementById('canvas') || document.body || document;
		tgt.dispatchEvent(new KeyboardEvent('keydown', o));
		tgt.dispatchEvent(new KeyboardEvent('keyup', o));
	}

	function dispatchBackspaceCount(count, extra) {
		for (var i = 0; i < count; i++) {
			synthKey('Backspace', 'Backspace', 8, extra);
		}
	}

	/* Observer: capture-phase listeners on window for independent delete telemetry.
	 * Only observes, never intervenes (no preventDefault, no dispatch, no DOM mutation).
	 * Registered on window in capture phase so no upstream listener can stopPropagation before them.
	 * No guards: not composing, not isImeTarget, not noShim, no type whitelist.
	 */
	eventTarget.addEventListener('beforeinput', function (e) {
		var it = (e && e.inputType) ? String(e.inputType) : '';
		if (it.indexOf('delete') !== -1) {
			obsBeforeInputDeleteSeen = true;
			obsLastBeforeInputDeleteTime = Date.now();
		} else {
			obsBeforeInputDeleteSeen = false;
			obsLastBeforeInputDeleteTime = 0;
		}
	}, true);

	eventTarget.addEventListener('input', function (e) {
		var it = (e && e.inputType) ? String(e.inputType) : '';
		if (it.indexOf('delete') !== -1) {
			var isPaired = obsBeforeInputDeleteSeen && (Date.now() - obsLastBeforeInputDeleteTime < 1000);
			obsBeforeInputDeleteSeen = false;
			obsLastBeforeInputDeleteTime = 0;
			if (!isPaired) {
				independentInputDeleteCount++;
				if (observedInputDeleteTypes.indexOf(it) === -1) {
					observedInputDeleteTypes.push(it);
				}
				if (typeof window !== 'undefined') {
					window.__imeIndependentInputDeleteCount = independentInputDeleteCount;
					window.__imeObservedDeleteTypes = observedInputDeleteTypes;
				}
			}
		} else {
			obsBeforeInputDeleteSeen = false;
			obsLastBeforeInputDeleteTime = 0;
		}
	}, true);

	/* Bridge deletions in beforeinput: always preventDefault, synthKey, update host (unless noShim) */
	document.addEventListener('beforeinput', function (e) {
		if (isImeTarget(e.target)) {
			hostBeforeInput = e.target.textContent || '';
		}
		if (imelog && isImeTarget(e.target)) {
			var biTarget = e.target;
			var biType = toAscii(e.inputType || '');
			var biData = typeof e.data !== 'undefined' ? toAscii(e.data) : '<none>';
			var biHostPre = toAscii(biTarget.textContent || '');
			var biTr = getTargetRangesStr(e);
			setTimeout(function () {
				var dp = e.defaultPrevented ? 'true' : 'false';
				var biHostPost = toAscii(biTarget.textContent || '');
				logEvent('[beforeinput] ' + biType + ' d=' + biData + ' hPre=' + biHostPre + ' hPost=' + biHostPost + ' tr=' + biTr + ' dp=' + dp);
			}, 0);
		}
		if (noShim) return;
		if (!isImeTarget(e.target)) return;
		applyHostAttributes(e.target);
		var it = e.inputType || '';
		var isDel = (it === 'deleteContentBackward' || it === 'deleteWordBackward' ||
		             it === 'deleteContentForward' || it === 'deleteWordForward');
		if (!isDel) {
			return;
		}

		lastGestureTime = Date.now();
		if (composing) return;

		e.preventDefault();
		if (it === 'deleteContentBackward') {
			var delCount = getDeleteCount(e);
			dispatchBackspaceCount(delCount);
			updateHostAfterDelete(e.target, delCount);
		} else if (it === 'deleteWordBackward') {
			synthKey('Backspace', 'Backspace', 8, { ctrlKey: true });
			if (e.target) {
				e.target.textContent = '';
				setHostCaretAtEnd(e.target);
				hostBeforeInput = '';
			}
		} else if (it === 'deleteContentForward') {
			synthKey('Delete', 'Delete', 46);
			updateHostAfterDelete(e.target, 1);
		} else if (it === 'deleteWordForward') {
			synthKey('Delete', 'Delete', 46, { ctrlKey: true });
			if (e.target) {
				e.target.textContent = '';
				setHostCaretAtEnd(e.target);
				hostBeforeInput = '';
			}
		}
	}, true);

	/* Bridge input events & retain full engine text (unless noShim) */
	document.addEventListener('input', function (e) {
		if (imelog && isImeTarget(e.target)) {
			var inTarget = e.target;
			var inType = toAscii(e.inputType || '');
			var inData = typeof e.data !== 'undefined' ? toAscii(e.data) : '<none>';
			var inHostPre = toAscii(inTarget.textContent || '');
			var inTr = getTargetRangesStr(e);
			setTimeout(function () {
				var inHostPost = toAscii(inTarget.textContent || '');
				logEvent('[input] ' + inType + ' d=' + inData + ' hPre=' + inHostPre + ' hPost=' + inHostPost + ' tr=' + inTr);
			}, 0);
		}
		if (noShim) return;
		if (!isImeTarget(e.target)) return;

		var it = e.inputType || '';
		var isDel = (it === 'deleteContentBackward' || it === 'deleteWordBackward' ||
		             it === 'deleteContentForward' || it === 'deleteWordForward');
		if (isDel) {
			return;
		}

		if (composing) return;
		applyHostAttributes(e.target);
		if (it.indexOf('insertCompositionText') === 0) return; /* Godot tự xử */

		lastGestureTime = Date.now();

		if (it === 'insertParagraph' || it === 'insertLineBreak') {
			synthKey('Enter', 'Enter', 13);
			if (e.target) {
				e.target.textContent = '';
				setHostCaretAtEnd(e.target);
				hostBeforeInput = '';
			}
			return;
		}

		if (it.indexOf('insert') === 0) {
			var data = e.data || (e.target.textContent || '');
			if (!data) return;
			syntheticComposition = true;
			try {
				e.target.dispatchEvent(new CompositionEvent('compositionstart', { bubbles: true, data: '' }));
				e.target.dispatchEvent(new CompositionEvent('compositionupdate', { bubbles: true, data: data }));
				e.target.dispatchEvent(new CompositionEvent('compositionend', { bubbles: true, data: data }));
			} finally {
				syntheticComposition = false;
				if (e.target) {
					/* Layer 1 host accumulation */
					var curHost = e.target.textContent || '';
					if (curHost.length > hostBeforeInput.length && curHost.slice(curHost.length - data.length) === data) {
						/* Browser naturally accumulated */
					} else {
						curHost = hostBeforeInput + data;
						e.target.textContent = curHost;
					}
					setHostCaretAtEnd(e.target);
					hostBeforeInput = curHost;
				}
			}
		}
	}, true);
})();
