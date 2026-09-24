#!/usr/bin/env python3
"""Playwright regression probe for Godot Web IME delete bridging (A1..A5).
Validates browser-faithful delete bridging without gesture state.
"""

import argparse
import json
import os
import sys
import time
from playwright.sync_api import sync_playwright

DEFAULT_OUT = os.path.join(os.path.dirname(__file__), "probe_result.txt")


def safe_print(msg: str) -> None:
    ascii_msg = str(msg).encode("ascii", errors="replace").decode("ascii")
    print(ascii_msg, flush=True)


class ProbeLogger:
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


def clear_input(page) -> None:
    for _ in range(10):
        text = page.evaluate("window.__kb ? window.__kb.text : ''")
        if not text:
            break
        page.evaluate("""() => {
            var a = document.querySelector('div.ime');
            if (a) {
                a.dispatchEvent(new InputEvent('beforeinput', {bubbles: true, cancelable: true, inputType: 'deleteWordBackward'}));
                a.dispatchEvent(new InputEvent('input', {bubbles: true, inputType: 'deleteWordBackward'}));
            }
        }""")
        time.sleep(0.1)


def run_probe(url: str, out_path: str, timeout_sec: int) -> int:
    logger = ProbeLogger(out_path)
    logger.log("START_PROBE", f"url={url}")
    results = {}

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

            logger.log("NAVIGATE", url)
            page.goto(url)
            page.wait_for_function("window.__kb !== undefined", timeout=timeout_sec * 1000)
            time.sleep(1.0)

            # Tap centered LineEdit to focus and summon div.ime
            page.touchscreen.tap(206, 116)
            time.sleep(0.6)
            cdp = ctx.new_cdp_session(page)

            # =================================================================
            # Row A1: Empty-host delete
            # Requirement: Engine receives exactly 1 Backspace (from "ab" -> "a").
            # Rejects: Implementation that bridges only when host is non-empty.
            # =================================================================
            clear_input(page)
            cdp.send("Input.insertText", {"text": "ab"})
            time.sleep(0.4)
            kb_init_a1 = page.evaluate("window.__kb")
            if kb_init_a1.get("text") != "ab":
                safe_print(f"Setup error for A1: expected 'ab', got {kb_init_a1.get('text')}")
                return 1

            ev_info_a1 = page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return null;
                a.textContent = '';
                var ev = new InputEvent('beforeinput', {bubbles: true, cancelable: true, inputType: 'deleteContentBackward'});
                a.dispatchEvent(ev);
                if (!ev.defaultPrevented) {
                    a.dispatchEvent(new InputEvent('input', {bubbles: true, inputType: 'deleteContentBackward'}));
                }
                return { defaultPrevented: ev.defaultPrevented };
            })()""")
            time.sleep(0.4)

            kb_after_a1 = page.evaluate("window.__kb")
            text_a1 = kb_after_a1.get("text", "")
            a1_passed = (text_a1 == "a" and ev_info_a1 and ev_info_a1.get("defaultPrevented") is True)
            results["A1_empty_host_delete"] = a1_passed
            logger.log(
                f"{'PASS' if a1_passed else 'FAIL'} A1_empty_host_delete",
                {"initial": "ab", "expected": "a", "actual": text_a1, "prevented": ev_info_a1.get("defaultPrevented") if ev_info_a1 else False}
            )

            # =================================================================
            # Row A2: Populated-host delete
            # Requirement: Engine receives exactly 1 Backspace, host is empty afterwards.
            # Rejects: Implementation bridging both phases without preventDefault (receives 2).
            # =================================================================
            clear_input(page)
            cdp.send("Input.insertText", {"text": "ab"})
            time.sleep(0.4)
            kb_init_a2 = page.evaluate("window.__kb")
            if kb_init_a2.get("text") != "ab":
                safe_print(f"Setup error for A2: expected 'ab', got {kb_init_a2.get('text')}")
                return 1

            ev_info_a2 = page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return null;
                a.textContent = 'z';
                var ev = new InputEvent('beforeinput', {bubbles: true, cancelable: true, inputType: 'deleteContentBackward'});
                a.dispatchEvent(ev);
                if (!ev.defaultPrevented) {
                    a.dispatchEvent(new InputEvent('input', {bubbles: true, inputType: 'deleteContentBackward'}));
                }
                return {
                    defaultPrevented: ev.defaultPrevented,
                    hostTextAfter: a.textContent
                };
            })()""")
            time.sleep(0.4)

            kb_after_a2 = page.evaluate("window.__kb")
            text_a2 = kb_after_a2.get("text", "")
            host_empty_a2 = (ev_info_a2 and ev_info_a2.get("hostTextAfter") == "")
            prevented_a2 = (ev_info_a2 and ev_info_a2.get("defaultPrevented") is True)
            a2_passed = (text_a2 == "a" and host_empty_a2 and prevented_a2)
            results["A2_populated_host_delete"] = a2_passed
            logger.log(
                f"{'PASS' if a2_passed else 'FAIL'} A2_populated_host_delete",
                {"initial": "ab", "expected": "a", "actual": text_a2, "host_empty": host_empty_a2, "prevented": prevented_a2}
            )

            # =================================================================
            # Row A3: Independent input delete (no beforeinput)
            # Scenario: A previous populated beforeinput delete emitted no input.
            # Then an independent input delete arrives.
            # Requirement: Engine receives exactly 1 Backspace for the independent input delete.
            # Rejects: 9b30e5e where stale deleteHandledInBeforeInput flag swallows the input delete.
            # =================================================================
            clear_input(page)
            cdp.send("Input.insertText", {"text": "ab"})
            time.sleep(0.4)
            kb_init_a3 = page.evaluate("window.__kb")
            if kb_init_a3.get("text") != "ab":
                safe_print(f"Setup error for A3: expected 'ab', got {kb_init_a3.get('text')}")
                return 1

            # Prior populated beforeinput delete (real browser produces no input)
            page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return;
                a.textContent = 'z';
                a.dispatchEvent(new InputEvent('beforeinput', {bubbles: true, cancelable: true, inputType: 'deleteContentBackward'}));
            })()""")
            time.sleep(0.3)
            kb_a3_mid = page.evaluate("window.__kb")
            text_a3_mid = kb_a3_mid.get("text", "")

            # Now an independent input delete arrives (no beforeinput)
            page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return;
                a.dispatchEvent(new InputEvent('input', {bubbles: true, inputType: 'deleteContentBackward'}));
            })()""")
            time.sleep(0.4)

            kb_after_a3 = page.evaluate("window.__kb")
            text_a3 = kb_after_a3.get("text", "")
            # Initial "ab" -> after prior delete "a" -> after independent input delete ""
            a3_passed = (text_a3_mid == "a" and text_a3 == "")
            results["A3_independent_input_delete"] = a3_passed
            logger.log(
                f"{'PASS' if a3_passed else 'FAIL'} A3_independent_input_delete",
                {"initial": "ab", "after_prior": text_a3_mid, "after_input_only": text_a3, "expected": ""}
            )

            # =================================================================
            # Row A4: Browser-faithful chain: populated beforeinput (no input) + empty-host delete
            # Gesture 1: Populated beforeinput delete (browser-faithful: no input follows).
            # Gesture 2: Empty-host delete arriving via input.
            # Requirement: Engine receives exactly 2 deletions (from "abc" -> "ab" -> "a").
            # Rejects: 9b30e5e where stale flag swallows Gesture 2's input.
            # =================================================================
            clear_input(page)
            cdp.send("Input.insertText", {"text": "abc"})
            time.sleep(0.4)
            kb_init_a4 = page.evaluate("window.__kb")
            if kb_init_a4.get("text") != "abc":
                safe_print(f"Setup error for A4: expected 'abc', got {kb_init_a4.get('text')}")
                return 1

            # Gesture 1: Populated beforeinput delete (browser-faithful, no input follows)
            page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return;
                a.textContent = 'z';
                a.dispatchEvent(new InputEvent('beforeinput', {bubbles: true, cancelable: true, inputType: 'deleteContentBackward'}));
            })()""")
            time.sleep(0.3)
            kb_a4_g1 = page.evaluate("window.__kb")
            text_a4_g1 = kb_a4_g1.get("text", "")

            # Gesture 2: Empty-host delete arriving via input
            page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return;
                a.textContent = '';
                a.dispatchEvent(new InputEvent('input', {bubbles: true, inputType: 'deleteContentBackward'}));
            })()""")
            time.sleep(0.4)

            kb_after_a4 = page.evaluate("window.__kb")
            text_a4 = kb_after_a4.get("text", "")
            a4_passed = (text_a4_g1 == "ab" and text_a4 == "a")
            results["A4_browser_faithful_chain"] = a4_passed
            logger.log(
                f"{'PASS' if a4_passed else 'FAIL'} A4_browser_faithful_chain",
                {"initial": "abc", "after_g1": text_a4_g1, "after_g2": text_a4, "expected": "a"}
            )

            # =================================================================
            # Row A5: Two gestures in a row with focusin between them
            # Gesture 1: Populated-host beforeinput delete.
            # In a browser faithful implementation, preventDefault() prevents browser
            # from emitting input.
            # If not prevented (e.g. 9b30e5e), browser emits input; an intervening focusin
            # clears the flag prematurely and causes double deletion.
            # Gesture 2: regular delete.
            # Requirement: Engine receives exactly 2 deletions (from "abc" -> "ab" -> "a").
            # Rejects: 9b30e5e where focusin resets flag prematurely causing duplicate deletion.
            # =================================================================
            clear_input(page)
            cdp.send("Input.insertText", {"text": "abc"})
            time.sleep(0.4)
            kb_init_a5 = page.evaluate("window.__kb")
            if kb_init_a5.get("text") != "abc":
                safe_print(f"Setup error for A5: expected 'abc', got {kb_init_a5.get('text')}")
                return 1

            # Gesture 1: beforeinput -> focusin -> (input if not prevented by shim)
            page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return;
                a.textContent = 'z';
                var ev = new InputEvent('beforeinput', {bubbles: true, cancelable: true, inputType: 'deleteContentBackward'});
                a.dispatchEvent(ev);
                a.dispatchEvent(new FocusEvent('focusin', {bubbles: true}));
                if (!ev.defaultPrevented) {
                    a.dispatchEvent(new InputEvent('input', {bubbles: true, inputType: 'deleteContentBackward'}));
                }
            })()""")
            time.sleep(0.3)
            kb_a5_g1 = page.evaluate("window.__kb")
            text_a5_g1 = kb_a5_g1.get("text", "")

            # Gesture 2: second delete gesture
            page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return;
                a.textContent = '';
                var ev = new InputEvent('beforeinput', {bubbles: true, cancelable: true, inputType: 'deleteContentBackward'});
                a.dispatchEvent(ev);
                if (!ev.defaultPrevented) {
                    a.dispatchEvent(new InputEvent('input', {bubbles: true, inputType: 'deleteContentBackward'}));
                }
            })()""")
            time.sleep(0.4)

            kb_after_a5 = page.evaluate("window.__kb")
            text_a5 = kb_after_a5.get("text", "")
            a5_passed = (text_a5_g1 == "ab" and text_a5 == "a")
            results["A5_focusin_between_gestures"] = a5_passed
            logger.log(
                f"{'PASS' if a5_passed else 'FAIL'} A5_focusin_between_gestures",
                {"initial": "abc", "after_g1": text_a5_g1, "after_g2": text_a5, "expected": "a"}
            )

            browser.close()

    except Exception as e:
        logger.log("EXCEPTION", str(e))
        logger.close()
        safe_print(f"Probe execution failed: {e}")
        return 1

    logger.close()

    all_pass = all(results.values())
    safe_print(f"PROBE SUMMARY: {sum(results.values())}/{len(results)} passed")
    for name, ok in results.items():
        safe_print(f"  {name}: {'PASS' if ok else 'FAIL'}")

    return 0 if all_pass else 1


def main() -> None:
    parser = argparse.ArgumentParser(description="Web IME QA late-delete race probe")
    parser.add_argument("--port", type=int, default=8060, help="Port to test (default 8060)")
    parser.add_argument("--url", default=None, help="Custom URL (overrides --port)")
    parser.add_argument("--out", default=DEFAULT_OUT, help="Path for UTF-8 result output")
    parser.add_argument("--timeout", type=int, default=30, help="Timeout in seconds")
    args = parser.parse_args()

    target_url = args.url or f"http://127.0.0.1:{args.port}/index.html"
    sys.exit(run_probe(target_url, args.out, args.timeout))


if __name__ == "__main__":
    main()
