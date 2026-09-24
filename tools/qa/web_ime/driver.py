#!/usr/bin/env python3
"""Playwright test driver for Godot Web IME bridge and boot verification."""

import argparse
import json
import os
import sys
import time
from playwright.sync_api import sync_playwright

DEFAULT_OUT = os.path.join(os.path.dirname(__file__), "kb_result.txt")
DEFAULT_SHOT = os.path.join(os.path.dirname(__file__), "kb_shot.png")


def safe_print(msg: str) -> None:
    ascii_msg = str(msg).encode("ascii", errors="replace").decode("ascii")
    print(ascii_msg, flush=True)


class DriverLogger:
    def __init__(self, out_path: str):
        self.out_file = open(out_path, "w", encoding="utf-8")

    def log(self, label: str, val: any = "") -> None:
        if isinstance(val, (dict, list)):
            val_str = json.dumps(val, ensure_ascii=False)
        else:
            val_str = str(val)
        self.out_file.write(f"{label}: {val_str}\n")
        self.out_file.flush()
        safe_print(f"{label}: {val_str[:200]}")

    def close(self) -> None:
        self.out_file.close()


def fire_input(page, input_type: str, data: str = None) -> str:
    return page.evaluate("""([it, d]) => {
        var a = document.querySelector('div.ime');
        if (!a) return 'no-ime';
        var ev = new InputEvent('beforeinput', {bubbles: true, cancelable: true, inputType: it, data: d});
        a.dispatchEvent(ev);
        if (!ev.defaultPrevented) {
            a.dispatchEvent(new InputEvent('input', {bubbles: true, inputType: it, data: d}));
        }
        return 'fired';
    }""", [input_type, data])


def run_ime_test(url: str, expect_mode: str, out_path: str, shot_path: str, timeout_sec: int) -> int:
    logger = DriverLogger(out_path)
    logger.log("START_TEST", f"url={url}, expect={expect_mode}")
    page_errors = []
    checks = {}

    def record_check(name: str, passed: bool, detail: any) -> None:
        checks[name] = passed
        logger.log(f"{'PASS' if passed else 'FAIL'} {name}", detail)

    try:
        with sync_playwright() as p:
            browser = p.chromium.launch()
            ctx = browser.new_context(
                viewport={"width": 412, "height": 915},
                device_scale_factor=2.625,
                is_mobile=True,
                has_touch=True,
                user_agent=(
                    "Mozilla/5.0 (Linux; Android 14; Pixel 7) AppleWebKit/537.36 "
                    "(KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36"
                ),
            )
            page = ctx.new_page()
            page.on("pageerror", lambda e: page_errors.append(str(e)))

            logger.log("NAVIGATE", url)
            page.goto(url)
            page.wait_for_function("window.__kb !== undefined", timeout=timeout_sec * 1000)
            time.sleep(1.0)

            # Tap centered LineEdit to focus and spawn div.ime
            page.touchscreen.tap(206, 116)
            time.sleep(0.6)
            kb = page.evaluate("window.__kb")
            record_check("focus_after_tap", bool(kb.get("focus")), kb)

            cdp = ctx.new_cdp_session(page)

            # A) insertText — mobile commit path
            cdp.send("Input.insertText", {"text": "Buddho"})
            time.sleep(0.5)
            kb = page.evaluate("window.__kb")
            record_check("A_insertText", kb.get("text") == "Buddho", kb)

            # A2) insertText with diacritics
            cdp.send("Input.insertText", {"text": " vihāraṃ"})
            time.sleep(0.5)
            kb = page.evaluate("window.__kb")
            record_check("A2_insertText_diacritics", kb.get("text") == "Buddho vihāraṃ", kb)

            # B) composition path: must not double-insert
            pre_b = kb.get("text", "")
            page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return;
                a.dispatchEvent(new CompositionEvent('compositionstart', {bubbles: true, data: ''}));
                a.dispatchEvent(new CompositionEvent('compositionupdate', {bubbles: true, data: 'sa'}));
                a.dispatchEvent(new CompositionEvent('compositionend', {bubbles: true, data: 'sách'}));
                a.dispatchEvent(new InputEvent('input', {bubbles: true, inputType: 'insertCompositionText', data: 'sách'}));
            })()""")
            time.sleep(0.5)
            kb = page.evaluate("window.__kb")
            # In stock, pre_b is "" so expected is "sách"
            # In shim, pre_b is "Buddho vihāraṃ" so expected is "Buddho vihāraṃsách"
            # Mutation (composing guard missing) will double-insert or drop
            record_check("B_composition_no_double", kb.get("text") == pre_b + "sách", kb)

            # D) backspace mobile
            pre_d = kb.get("text", "")
            fire_input(page, "deleteContentBackward")
            time.sleep(0.5)
            kb = page.evaluate("window.__kb")
            expected_d = pre_d[:-1] if pre_d else ""
            record_check("D_backspace", (len(pre_d) > 0 and kb.get("text") == expected_d), kb)

            # W) delete word backward
            pre_w = kb.get("text", "")
            fire_input(page, "deleteWordBackward")
            time.sleep(0.5)
            kb = page.evaluate("window.__kb")
            record_check("W_deleteWord", (len(pre_w) > 0 and len(kb.get("text", "")) < len(pre_w)), kb)

            # E) Enter -> text_submitted
            fire_input(page, "insertParagraph")
            time.sleep(0.5)
            kb = page.evaluate("window.__kb")
            sub = kb.get("submitted", "")
            cur = kb.get("text", "")
            record_check("E_enter_submits", (bool(sub) and sub == cur), kb)

            # Post-Enter teardown and next insert: engine retains text across submit
            # Re-tap to activate div.ime after submit rebuild (as driver line 139 / F does)
            page.touchscreen.tap(206, 116)
            time.sleep(0.5)
            cdp.send("Input.insertText", {"text": "x"})
            time.sleep(0.5)
            kb_enter_insert = page.evaluate("window.__kb")
            host_enter_insert = page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                return a ? (a.textContent || '') : '';
            })()""")
            engine_enter_insert = kb_enter_insert.get("text", "")
            # The host must not drift from the engine:
            # It must not hold orphaned/stale text different from engine.
            # Host must either be empty (stateless shim) or exactly match engine.
            post_enter_pass = (
                (host_enter_insert == "" or host_enter_insert == engine_enter_insert)
                and "x" in engine_enter_insert
            )
            record_check("post_enter_no_drift", post_enter_pass, {
                "engine": engine_enter_insert,
                "host": host_enter_insert,
                "submitted": kb_enter_insert.get("submitted", "")
            })

            # F) insertFromPaste (re-tap to activate div.ime after submit rebuild, then fresh div query)
            page.touchscreen.tap(206, 116)
            time.sleep(0.5)
            page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return;
                a.textContent = 'pasted';
                a.dispatchEvent(new InputEvent('input', {bubbles: true, inputType: 'insertFromPaste'}));
            })()""")
            time.sleep(0.5)
            kb = page.evaluate("window.__kb")
            record_check("F_paste", "pasted" in kb.get("text", ""), kb)

            # Post-clear test: external clear via canvas key event (select all + backspace)
            page.evaluate("""() => {
                var tgt = document.getElementById('canvas');
                if (!tgt) return;
                tgt.dispatchEvent(new KeyboardEvent('keydown', {key: 'a', code: 'KeyA', ctrlKey: true, bubbles: true}));
                tgt.dispatchEvent(new KeyboardEvent('keyup', {key: 'a', code: 'KeyA', ctrlKey: true, bubbles: true}));
                tgt.dispatchEvent(new KeyboardEvent('keydown', {key: 'Backspace', code: 'Backspace', keyCode: 8, which: 8, bubbles: true}));
                tgt.dispatchEvent(new KeyboardEvent('keyup', {key: 'Backspace', code: 'Backspace', keyCode: 8, which: 8, bubbles: true}));
            }""")
            time.sleep(0.4)
            cdp.send("Input.insertText", {"text": "x"})
            time.sleep(0.5)
            kb_post_clear = page.evaluate("window.__kb")
            host_post_clear = page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                return a ? (a.textContent || '') : '';
            })()""")
            engine_post_clear = kb_post_clear.get("text", "")
            # Engine must be 'x'. Host must not hold stale pre-clear text (e.g. 'pasted', 'Buddho').
            # Host must either be empty (stateless shim) or equal to engine.
            post_clear_pass = (
                engine_post_clear == "x"
                and (host_post_clear == "" or host_post_clear == engine_post_clear)
            )
            record_check("post_clear_no_drift", post_clear_pass, {
                "engine": engine_post_clear,
                "host": host_post_clear
            })

            # --- G suite: device-flow checks (v3) ---

            # Reset LineEdit to empty for G-checks
            for _ in range(10):
                if not page.evaluate("window.__kb ? window.__kb.text : ''"):
                    break
                fire_input(page, "deleteWordBackward")
                time.sleep(0.1)

            # G1) Telex undo with beforeinput-only delete on EMPTY host
            cdp.send("Input.insertText", {"text": "a"})
            time.sleep(0.4)
            page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return;
                a.textContent = '';
                a.dispatchEvent(new InputEvent('beforeinput', {bubbles: true, cancelable: true, inputType: 'deleteContentBackward'}));
            })()""")
            time.sleep(0.4)
            cdp.send("Input.insertText", {"text": "â"})
            time.sleep(0.5)
            kb = page.evaluate("window.__kb")
            record_check("G1_telex_undo_empty_host", kb.get("text") == "â", kb)

            # G2) Host attributes preventing sentence-context drift
            g2_info = page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return {ok: false, reason: 'no-ime'};
                var autocap = a.getAttribute('autocapitalize') || a.autocapitalize || '';
                var autocor = a.getAttribute('autocorrect') || '';
                var spell = a.getAttribute('spellcheck') || '';
                var text = a.textContent || '';
                return {
                    autocapitalize: autocap,
                    autocorrect: autocor,
                    spellcheck: spell,
                    text: text,
                    kbText: window.__kb ? window.__kb.text : ''
                };
            })()""")
            g2_pass = bool(
                g2_info.get("autocapitalize") == "none"
                and g2_info.get("autocorrect") == "off"
                and str(g2_info.get("spellcheck")).lower() in ("false", "off")
                and (g2_info.get("text") == "" or g2_info.get("text") == g2_info.get("kbText"))
            )
            record_check("G2_ime_host_attributes", g2_pass, g2_info)

            # G3a) Tone mark case: 'a' + delete + 'à' => 'à'
            for _ in range(5):
                if not page.evaluate("window.__kb ? window.__kb.text : ''"):
                    break
                fire_input(page, "deleteWordBackward")
                time.sleep(0.1)

            cdp.send("Input.insertText", {"text": "a"})
            time.sleep(0.4)
            page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return;
                a.textContent = '';
                a.dispatchEvent(new InputEvent('beforeinput', {bubbles: true, cancelable: true, inputType: 'deleteContentBackward'}));
            })()""")
            time.sleep(0.4)
            cdp.send("Input.insertText", {"text": "à"})
            time.sleep(0.5)
            kb = page.evaluate("window.__kb")
            record_check("G3_tone_mark", kb.get("text") == "à", kb)

            # G3b) No double-delete on non-empty host
            cdp.send("Input.insertText", {"text": "b"})
            time.sleep(0.5)
            kb_before_del = page.evaluate("window.__kb")
            text_before_del = kb_before_del.get("text", "")

            del_flow_res = page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return {ok: false, reason: 'no-ime'};
                a.textContent = 'àb';
                var ev1 = new InputEvent('beforeinput', {bubbles: true, cancelable: true, inputType: 'deleteContentBackward'});
                a.dispatchEvent(ev1);
                var defaultPrevented = ev1.defaultPrevented;
                if (!defaultPrevented) {
                    a.textContent = 'à';
                    var ev2 = new InputEvent('input', {bubbles: true, inputType: 'deleteContentBackward'});
                    a.dispatchEvent(ev2);
                }
                return {
                    defaultPrevented: defaultPrevented
                };
            })()""")
            time.sleep(0.5)
            kb_after_del = page.evaluate("window.__kb")
            text_after_del = kb_after_del.get("text", "")

            expected_after = text_before_del[:-1] if text_before_del else ""
            no_double_del = bool(
                del_flow_res.get("defaultPrevented", False) is True
                and text_after_del == expected_after
                and len(text_after_del) == len(text_before_del) - 1
            )
            record_check("G3_no_double_delete", no_double_del, {
                "before": text_before_del,
                "after": text_after_del,
                "expected": expected_after,
                "prevented": del_flow_res.get("defaultPrevented")
            })

            if shot_path:
                try:
                    page.screenshot(path=shot_path)
                    logger.log("SCREENSHOT", shot_path)
                except Exception as e:
                    logger.log("SCREENSHOT_ERROR", str(e))

            browser.close()

    except Exception as e:
        logger.log("EXCEPTION", str(e))
        logger.close()
        safe_print(f"Driver execution failed with error: {e}")
        return 1

    logger.log("PAGE_ERRORS", page_errors)
    logger.close()

    # Evaluate against expectation
    # 13 behaviour checks: A, A2, B, D, W, E, post_enter, F, post_clear, G1, G2, G3a, G3b
    behaviour_checks = [
        "A_insertText", "A2_insertText_diacritics", "B_composition_no_double",
        "D_backspace", "W_deleteWord", "E_enter_submits", "post_enter_no_drift",
        "F_paste", "post_clear_no_drift",
        "G1_telex_undo_empty_host", "G2_ime_host_attributes", "G3_tone_mark", "G3_no_double_delete"
    ]
    dropped_checks = [
        "A_insertText", "A2_insertText_diacritics", "D_backspace",
        "W_deleteWord", "E_enter_submits", "post_enter_no_drift",
        "F_paste", "post_clear_no_drift",
        "G1_telex_undo_empty_host", "G2_ime_host_attributes", "G3_tone_mark"
    ]

    pass_count = sum(1 for k in behaviour_checks if checks.get(k))
    total_behaviour = len(behaviour_checks)

    safe_print(f"RESULTS: {pass_count}/{total_behaviour} behaviour checks passed")
    for k in behaviour_checks:
        safe_print(f"  {k}: {'PASS' if checks.get(k) else 'FAIL'}")

    if expect_mode == "stock":
        # Asserts dropped checks FAIL (bug present)
        bug_present = all(not checks.get(k, False) for k in dropped_checks)
        if bug_present:
            safe_print(f"VERDICT PASS: Stock export dropped all direct input events as expected ({pass_count}/{total_behaviour} pass, bug baseline confirmed)")
            return 0
        else:
            safe_print("VERDICT FAIL: Stock expectation violated: some input events unexpectedly passed")
            return 1

    elif expect_mode == "shim":
        # Asserts all pass
        all_passed = checks.get("focus_after_tap", False) and all(checks.get(k, False) for k in behaviour_checks)
        if all_passed:
            safe_print(f"VERDICT PASS: Shim export passed all {total_behaviour} behaviour checks + focus")
            return 0
        else:
            failed = [k for k in behaviour_checks if not checks.get(k)]
            safe_print(f"VERDICT FAIL: Shim expectation violated: failed assertions {failed}")
            return 1

    else:
        safe_print(f"Unknown expect mode: {expect_mode}")
        return 1


def run_boot_check(url: str, timeout_sec: int) -> int:
    safe_print(f"Starting boot check for: {url}")
    page_errors = []

    try:
        with sync_playwright() as p:
            browser = p.chromium.launch()
            ctx = browser.new_context(
                viewport={"width": 1280, "height": 720},
            )
            page = ctx.new_page()
            page.on("pageerror", lambda e: page_errors.append(str(e)))

            page.goto(url)
            # Wait for canvas element
            page.wait_for_selector("#canvas", timeout=timeout_sec * 1000)
            # Give the engine 12 seconds to initialize scene and scripts
            time.sleep(12.0)

            browser.close()
    except Exception as e:
        safe_print(f"BOOT CHECK EXCEPTION: {e}")
        return 1

    if page_errors:
        safe_print(f"BOOT CHECK FAILED: {len(page_errors)} page errors encountered:")
        for err in page_errors:
            safe_print(f"  {err[:200]}")
        return 1

    safe_print("BOOT CHECK PASS: Game booted with zero page errors")
    return 0


def main() -> None:
    parser = argparse.ArgumentParser(description="Web IME QA Playwright driver")
    parser.add_argument("--expect", choices=["stock", "shim"], help="Expected outcome mode: stock or shim")
    parser.add_argument("--port", type=int, default=8060, help="Port to test (default 8060)")
    parser.add_argument("--url", default=None, help="Custom URL (overrides --port)")
    parser.add_argument("--out", default=DEFAULT_OUT, help="Path for UTF-8 result output")
    parser.add_argument("--shot", default=DEFAULT_SHOT, help="Path for screenshot")
    parser.add_argument("--timeout", type=int, default=90, help="Timeout in seconds")
    parser.add_argument("--boot-check", action="store_true", help="Run clean boot check instead of IME assertions")
    args = parser.parse_args()

    target_url = args.url or f"http://127.0.0.1:{args.port}/index.html"

    if args.boot_check:
        code = run_boot_check(target_url, args.timeout)
    else:
        if not args.expect:
            safe_print("Error: --expect [stock|shim] is required for IME tests")
            sys.exit(1)
        code = run_ime_test(target_url, args.expect, args.out, args.shot, args.timeout)

    sys.exit(code)


if __name__ == "__main__":
    main()
