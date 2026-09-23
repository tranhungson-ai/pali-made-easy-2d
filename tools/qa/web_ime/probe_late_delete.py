#!/usr/bin/env python3
"""Playwright regression probe for late-input double-delete race (A1) and
consecutive empty-host delete gestures (A2).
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
            # Row A1: beforeinput delete on empty host, then late input delete
            # Requirement: Engine receives exactly 1 Backspace (from "ab" -> "a").
            # Flaw in HEAD bda13ea: setTimeout(0) resets flag, late input causes
            # a second synthetic Backspace ("ab" -> "").
            # =================================================================
            clear_input(page)
            cdp.send("Input.insertText", {"text": "ab"})
            time.sleep(0.4)
            kb_init_a1 = page.evaluate("window.__kb")
            if kb_init_a1.get("text") != "ab":
                safe_print(f"Setup error for A1: expected 'ab', got {kb_init_a1.get('text')}")
                return 1

            # Dispatch beforeinput delete on empty host
            page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return;
                a.textContent = '';
                a.dispatchEvent(new InputEvent('beforeinput', {bubbles: true, cancelable: true, inputType: 'deleteContentBackward'}));
            })()""")

            # Macrotask delay: exceeds setTimeout(..., 0)
            time.sleep(0.1)

            # Dispatch late input delete
            page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return;
                a.dispatchEvent(new InputEvent('input', {bubbles: true, inputType: 'deleteContentBackward'}));
            })()""")
            time.sleep(0.4)

            kb_after_a1 = page.evaluate("window.__kb")
            text_a1 = kb_after_a1.get("text", "")
            # Exactly 1 delete: "ab" -> "a"
            a1_passed = (text_a1 == "a")
            results["A1_late_input_single_delete"] = a1_passed
            logger.log(
                f"{'PASS' if a1_passed else 'FAIL'} A1_late_input_single_delete",
                {"initial": "ab", "expected": "a", "actual": text_a1, "deletions_observed": 2 - len(text_a1)}
            )

            # =================================================================
            # Row A2: Two consecutive empty-host delete gestures
            # Requirement: Engine receives exactly 2 Backspaces (from "abc" -> "a").
            # Reject: permanent / swallow-once flag that drops a genuine delete.
            # =================================================================
            clear_input(page)
            cdp.send("Input.insertText", {"text": "abc"})
            time.sleep(0.4)
            kb_init_a2 = page.evaluate("window.__kb")
            if kb_init_a2.get("text") != "abc":
                safe_print(f"Setup error for A2: expected 'abc', got {kb_init_a2.get('text')}")
                return 1

            # Gesture 1 (with late input)
            page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return;
                a.textContent = '';
                a.dispatchEvent(new InputEvent('beforeinput', {bubbles: true, cancelable: true, inputType: 'deleteContentBackward'}));
            })()""")
            time.sleep(0.1)
            page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return;
                a.dispatchEvent(new InputEvent('input', {bubbles: true, inputType: 'deleteContentBackward'}));
            })()""")
            time.sleep(0.3)
            kb_g1 = page.evaluate("window.__kb")
            text_g1 = kb_g1.get("text", "")

            # Gesture 2 (with late input)
            page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return;
                a.textContent = '';
                a.dispatchEvent(new InputEvent('beforeinput', {bubbles: true, cancelable: true, inputType: 'deleteContentBackward'}));
            })()""")
            time.sleep(0.1)
            page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return;
                a.dispatchEvent(new InputEvent('input', {bubbles: true, inputType: 'deleteContentBackward'}));
            })()""")
            time.sleep(0.3)
            kb_g2 = page.evaluate("window.__kb")
            text_g2 = kb_g2.get("text", "")

            # Expected: Gesture 1 produced 1 Backspace ("ab"), Gesture 2 produced 1 Backspace ("a")
            a2_passed = (text_g1 == "ab" and text_g2 == "a")
            results["A2_two_consecutive_deletes"] = a2_passed
            logger.log(
                f"{'PASS' if a2_passed else 'FAIL'} A2_two_consecutive_deletes",
                {"initial": "abc", "after_g1": text_g1, "after_g2": text_g2, "expected": "a"}
            )

            # =================================================================
            # Row A2 Counterexample: Reject permanent swallow-once flag
            # Round 1 has NO input event (standard browser empty-host behavior).
            # Round 2 is a non-empty host delete relying on input listener.
            # A permanent swallow-once flag set in Round 1 would swallow Round 2's
            # input event, losing a real keystroke (only 1 delete reaches engine).
            # =================================================================
            clear_input(page)
            cdp.send("Input.insertText", {"text": "abc"})
            time.sleep(0.4)

            # Round 1: empty-host beforeinput ONLY (no input event follows)
            page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return;
                a.textContent = '';
                a.dispatchEvent(new InputEvent('beforeinput', {bubbles: true, cancelable: true, inputType: 'deleteContentBackward'}));
            })()""")
            time.sleep(0.3)
            kb_ce_r1 = page.evaluate("window.__kb")
            text_ce_r1 = kb_ce_r1.get("text", "")

            # Round 2: non-empty host delete (beforeinput does not preventDefault, input bridges)
            page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return;
                a.textContent = 'z';
                var ev1 = new InputEvent('beforeinput', {bubbles: true, cancelable: true, inputType: 'deleteContentBackward'});
                a.dispatchEvent(ev1);
                a.textContent = '';
                var ev2 = new InputEvent('input', {bubbles: true, inputType: 'deleteContentBackward'});
                a.dispatchEvent(ev2);
            })()""")
            time.sleep(0.3)
            kb_ce_r2 = page.evaluate("window.__kb")
            text_ce_r2 = kb_ce_r2.get("text", "")

            ce_passed = (text_ce_r1 == "ab" and text_ce_r2 == "a")
            results["A2_reject_swallow_once_flag"] = ce_passed
            logger.log(
                f"{'PASS' if ce_passed else 'FAIL'} A2_reject_swallow_once_flag",
                {"initial": "abc", "after_r1": text_ce_r1, "after_r2": text_ce_r2, "expected": "a"}
            )

            # =================================================================
            # Row R1: Blocking 1: genuine input-only delete still deletes once
            # Requirement: Engine receives exactly 1 Backspace (from "ab" -> "a").
            # Flaw in cafedf4: pendingNonEmptyDelete is false when no beforeinput
            # preceded this input event, swallowing the deletion completely.
            # =================================================================
            clear_input(page)
            cdp.send("Input.insertText", {"text": "ab"})
            time.sleep(0.4)
            kb_init_r1 = page.evaluate("window.__kb")
            if kb_init_r1.get("text") != "ab":
                safe_print(f"Setup error for R1: expected 'ab', got {kb_init_r1.get('text')}")
                return 1

            page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return;
                a.dispatchEvent(new InputEvent('input', {bubbles: true, inputType: 'deleteContentBackward'}));
            })()""")
            time.sleep(0.4)

            kb_after_r1 = page.evaluate("window.__kb")
            text_r1 = kb_after_r1.get("text", "")
            r1_passed = (text_r1 == "a")
            results["R1_input_only_delete"] = r1_passed
            logger.log(
                f"{'PASS' if r1_passed else 'FAIL'} R1_input_only_delete",
                {"initial": "ab", "expected": "a", "actual": text_r1, "deletions_observed": 2 - len(text_r1)}
            )

            # =================================================================
            # Row R2: Blocking 2: interleaved insert does not cause later delete to be swallowed
            # Requirement: Insert is preserved and delete still reaches the engine.
            # Flaw in cafedf4: An interleaved insert resets pendingNonEmptyDelete to false,
            # so the subsequent input delete is swallowed.
            # =================================================================
            clear_input(page)
            cdp.send("Input.insertText", {"text": "ab"})
            time.sleep(0.4)
            kb_init_r2 = page.evaluate("window.__kb")
            if kb_init_r2.get("text") != "ab":
                safe_print(f"Setup error for R2: expected 'ab', got {kb_init_r2.get('text')}")
                return 1

            # Populated beforeinput delete
            page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return;
                a.textContent = 'z';
                a.dispatchEvent(new InputEvent('beforeinput', {bubbles: true, cancelable: true, inputType: 'deleteContentBackward'}));
            })()""")
            time.sleep(0.1)

            # Interleaved insert: adds 'x'
            page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return;
                a.dispatchEvent(new InputEvent('input', {bubbles: true, inputType: 'insertText', data: 'x'}));
            })()""")
            time.sleep(0.1)

            # Delete input event corresponding to the beforeinput delete
            page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return;
                a.dispatchEvent(new InputEvent('input', {bubbles: true, inputType: 'deleteContentBackward'}));
            })()""")
            time.sleep(0.4)

            kb_after_r2 = page.evaluate("window.__kb")
            text_r2 = kb_after_r2.get("text", "")
            # Deletion: "ab" -> "a", insert 'x' -> "ax"
            # In cafedf4, deletion was swallowed so actual is "abx"
            r2_passed = (text_r2 == "ax")
            results["R2_interleaved_insert_delete"] = r2_passed
            logger.log(
                f"{'PASS' if r2_passed else 'FAIL'} R2_interleaved_insert_delete",
                {"initial": "ab", "expected": "ax", "actual": text_r2}
            )

            # =================================================================
            # Row R3: Important 3: populated beforeinput with no input plus a later
            # empty-host delete loses nothing (expected 'a' after 2 deletions, got 'ab' in cafedf4).
            # Gesture 1: populated beforeinput delete with missing input (intended to delete 'c')
            # Gesture 2: empty-host delete (intended to delete 'b')
            # In cafedf4: Gesture 1 deletion is lost, empty-host delete removes 'c'
            # leaving 'ab' (one deletion lost: got 'ab', expected 'a').
            # =================================================================
            clear_input(page)
            cdp.send("Input.insertText", {"text": "abc"})
            time.sleep(0.4)
            kb_init_r3 = page.evaluate("window.__kb")
            if kb_init_r3.get("text") != "abc":
                safe_print(f"Setup error for R3: expected 'abc', got {kb_init_r3.get('text')}")
                return 1

            # Gesture 1: populated beforeinput delete with missing input
            page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return;
                a.textContent = 'c';
                a.dispatchEvent(new InputEvent('beforeinput', {bubbles: true, cancelable: true, inputType: 'deleteContentBackward'}));
            })()""")
            time.sleep(0.1)

            # Gesture 2: empty-host delete with late input
            page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return;
                a.textContent = '';
                a.dispatchEvent(new InputEvent('beforeinput', {bubbles: true, cancelable: true, inputType: 'deleteContentBackward'}));
                a.dispatchEvent(new InputEvent('input', {bubbles: true, inputType: 'deleteContentBackward'}));
            })()""")
            time.sleep(0.4)

            kb_after_r3 = page.evaluate("window.__kb")
            text_r3 = kb_after_r3.get("text", "")
            # Both gestures should bridge: "abc" -> "ab" -> "a"
            # In cafedf4: gesture 1 lost, only gesture 2 bridges -> "ab" (one deletion lost)
            r3_passed = (text_r3 == "a")
            results["R3_missing_input_empty_host_delete"] = r3_passed
            logger.log(
                f"{'PASS' if r3_passed else 'FAIL'} R3_missing_input_empty_host_delete",
                {"initial": "abc", "expected": "a", "actual": text_r3, "deletions_observed": 3 - len(text_r3)}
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
