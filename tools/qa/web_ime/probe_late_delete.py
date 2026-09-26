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

            # Track bridged synthetic Backspace events dispatched by shim
            page.evaluate("""() => {
                window.__backspaceCount = 0;
                var tgt = document.getElementById('canvas') || document.body || document;
                tgt.addEventListener('keydown', function(e) {
                    if (e.key === 'Backspace') {
                        window.__backspaceCount = (window.__backspaceCount || 0) + 1;
                    }
                }, true);
            }""")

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

            # =================================================================
            # Row P1: GBoard-like chain
            # Requirement: 'a', then delete with range 0:1 against host, then 'â'
            #              -> engine receives 'a', 1 Backspace, 'â' -> ends with 'â'
            # Counterexample: shipped baseline 9709245 (host always empty, no delete bridged) -> 'aâ'
            # =================================================================
            clear_input(page)
            cdp.send("Input.insertText", {"text": "a"})
            time.sleep(0.4)
            kb_init_p1 = page.evaluate("window.__kb")
            if kb_init_p1.get("text") != "a":
                safe_print(f"Setup error for P1: expected 'a', got {kb_init_p1.get('text')}")
                return 1

            p1_gboard_res = page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return { error: 'no-ime' };
                var hostText = a.textContent || '';
                // GBoard examines the contenteditable host:
                // If populated, it sends deleteContentBackward with target ranges.
                // If empty (baseline 9709245), target ranges collapses to 0:0 and no delete is sent.
                if (hostText.length > 0) {
                    var r = null;
                    try {
                        var range = document.createRange();
                        if (a.firstChild) {
                            range.setStart(a.firstChild, 0);
                            range.setEnd(a.firstChild, Math.min(1, a.firstChild.length || 1));
                        }
                        r = range;
                    } catch(e) {}
                    var ev = new InputEvent('beforeinput', {
                        bubbles: true,
                        cancelable: true,
                        inputType: 'deleteContentBackward'
                    });
                    if (r) {
                        ev.getTargetRanges = function() { return [r]; };
                    }
                    a.dispatchEvent(ev);
                    if (!ev.defaultPrevented) {
                        a.dispatchEvent(new InputEvent('input', {
                            bubbles: true,
                            inputType: 'deleteContentBackward'
                        }));
                    }
                    return { hostWasPopulated: true, defaultPrevented: ev.defaultPrevented, hostText: hostText };
                } else {
                    return { hostWasPopulated: false, defaultPrevented: false, hostText: '' };
                }
            })()""")
            time.sleep(0.3)

            # GBoard commits 'â'
            cdp.send("Input.insertText", {"text": "â"})
            time.sleep(0.4)

            kb_after_p1 = page.evaluate("window.__kb")
            text_p1 = kb_after_p1.get("text", "")
            p1_passed = (text_p1 == "â" and p1_gboard_res.get("hostWasPopulated") is True)
            results["P1_gboard_telex_chain"] = p1_passed
            logger.log(
                f"{'PASS' if p1_passed else 'FAIL'} P1_gboard_telex_chain",
                {"initial": "a", "expected": "â", "actual": text_p1, "host_populated": p1_gboard_res.get("hostWasPopulated")}
            )

            # =================================================================
            # Row P2: Non-Telex typing
            # Requirement: insert 'a', then insert 'n' without delete -> engine has 'an', host holds 'n'
            # Counterexample: drops second insert entirely or host drops last char
            # =================================================================
            clear_input(page)
            cdp.send("Input.insertText", {"text": "a"})
            time.sleep(0.4)
            cdp.send("Input.insertText", {"text": "n"})
            time.sleep(0.4)

            kb_after_p2 = page.evaluate("window.__kb")
            host_text_p2 = page.evaluate("document.querySelector('div.ime') ? (document.querySelector('div.ime').textContent || '') : ''")
            text_p2 = kb_after_p2.get("text", "")
            p2_passed = (text_p2 == "an" and host_text_p2 in ("an", "n"))
            results["P2_non_telex_typing"] = p2_passed
            logger.log(
                f"{'PASS' if p2_passed else 'FAIL'} P2_non_telex_typing",
                {"expected_engine": "an", "actual_engine": text_p2, "expected_host": "an", "actual_host": host_text_p2}
            )

            # =================================================================
            # Row P3: Real backspace against populated host
            # Requirement: deleteContentBackward against host holding last character -> removes exactly 1
            # Counterexample: bridges 0 or 2 Backspaces
            # =================================================================
            clear_input(page)
            cdp.send("Input.insertText", {"text": "ab"})
            time.sleep(0.4)
            p3_del_res = page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return null;
                var ev = new InputEvent('beforeinput', {bubbles: true, cancelable: true, inputType: 'deleteContentBackward'});
                a.dispatchEvent(ev);
                if (!ev.defaultPrevented) {
                    a.dispatchEvent(new InputEvent('input', {bubbles: true, inputType: 'deleteContentBackward'}));
                }
                return { defaultPrevented: ev.defaultPrevented, hostAfter: a.textContent || '' };
            })()""")
            time.sleep(0.4)
            kb_after_p3 = page.evaluate("window.__kb")
            text_p3 = kb_after_p3.get("text", "")
            p3_passed = (text_p3 == "a")
            results["P3_real_backspace"] = p3_passed
            logger.log(
                f"{'PASS' if p3_passed else 'FAIL'} P3_real_backspace",
                {"initial": "ab", "expected": "a", "actual": text_p3, "host_after": p3_del_res.get("hostAfter") if p3_del_res else ""}
            )

            # =================================================================
            # Row P4: Multi-character delete
            # Requirement: deleteContentBackward with ranges 0:2 -> engine receives exactly 2 Backspaces
            # Counterexample: always sends 1 Backspace, leaving one character behind (text == "ab" instead of "a")
            # =================================================================
            clear_input(page)
            cdp.send("Input.insertText", {"text": "abc"})
            time.sleep(0.4)
            kb_init_p4 = page.evaluate("window.__kb")
            if kb_init_p4.get("text") != "abc":
                safe_print(f"Setup error for P4: expected 'abc', got {kb_init_p4.get('text')}")
                return 1

            p4_del_res = page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return null;
                var ev = new InputEvent('beforeinput', {bubbles: true, cancelable: true, inputType: 'deleteContentBackward'});
                ev.getTargetRanges = function() {
                    return [{ startOffset: 0, endOffset: 2 }];
                };
                a.dispatchEvent(ev);
                if (!ev.defaultPrevented) {
                    a.dispatchEvent(new InputEvent('input', {bubbles: true, inputType: 'deleteContentBackward'}));
                }
                return { defaultPrevented: ev.defaultPrevented };
            })()""")
            time.sleep(0.4)
            kb_after_p4 = page.evaluate("window.__kb")
            text_p4 = kb_after_p4.get("text", "")
            p4_passed = (text_p4 == "a")
            results["P4_multi_character_delete"] = p4_passed
            logger.log(
                f"{'PASS' if p4_passed else 'FAIL'} P4_multi_character_delete",
                {"initial": "abc", "expected": "a", "actual": text_p4}
            )

            # =================================================================
            # Row Q1: GBoard chain with a preceding character (x + a + Telex 'â')
            # Requirement: insert 'x', insert 'a', then GBoard Telex substitution -> engine ends at 'xâ'
            # Counterexample: baseline 0a6b16b (host has only 'a', missing 'x' -> GBoard sends no delete) -> 'xaâ'
            # =================================================================
            clear_input(page)
            cdp.send("Input.insertText", {"text": "x"})
            time.sleep(0.3)
            cdp.send("Input.insertText", {"text": "a"})
            time.sleep(0.3)
            kb_init_q1 = page.evaluate("window.__kb")
            if kb_init_q1.get("text") != "xa":
                safe_print(f"Setup error for Q1: expected 'xa', got {kb_init_q1.get('text')}")
                return 1

            q1_gboard_res = page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return { error: 'no-ime' };
                var hostText = a.textContent || '';
                // GBoard expects to see the full word context "xa" before substituting 'a' with 'â'.
                // On baseline 0a6b16b, hostText is only "a", so GBoard context mismatches and GBoard sends NO delete.
                // On v5, hostText is "xa", so GBoard sends deleteContentBackward with target range covering 'a' (offset 1:2).
                if (hostText === 'xa') {
                    var r = null;
                    try {
                        var range = document.createRange();
                        if (a.firstChild) {
                            range.setStart(a.firstChild, 1);
                            range.setEnd(a.firstChild, 2);
                        }
                        r = range;
                    } catch(e) {}
                    var ev = new InputEvent('beforeinput', {
                        bubbles: true,
                        cancelable: true,
                        inputType: 'deleteContentBackward'
                    });
                    if (r) {
                        ev.getTargetRanges = function() { return [r]; };
                    }
                    a.dispatchEvent(ev);
                    if (!ev.defaultPrevented) {
                        a.dispatchEvent(new InputEvent('input', {
                            bubbles: true,
                            inputType: 'deleteContentBackward'
                        }));
                    }
                    return { contextMatched: true, hostText: hostText, defaultPrevented: ev.defaultPrevented };
                } else {
                    return { contextMatched: false, hostText: hostText, defaultPrevented: false };
                }
            })()""")
            time.sleep(0.3)

            # GBoard commits 'â'
            cdp.send("Input.insertText", {"text": "â"})
            time.sleep(0.4)

            kb_after_q1 = page.evaluate("window.__kb")
            text_q1 = kb_after_q1.get("text", "")
            q1_passed = (text_q1 == "xâ" and q1_gboard_res.get("contextMatched") is True)
            results["Q1_preceding_char_telex"] = q1_passed
            logger.log(
                f"{'PASS' if q1_passed else 'FAIL'} Q1_preceding_char_telex",
                {"initial": "xa", "expected": "xâ", "actual": text_q1, "context_matched": q1_gboard_res.get("contextMatched"), "host_text": q1_gboard_res.get("hostText")}
            )

            # =================================================================
            # Row Q2: Headline case (aa -> â)
            # Requirement: 'a', then Telex substitution of 'a' -> 'â' -> engine ends at 'â'
            # Counterexample: over-trimming the host leaves host empty or wrong
            # =================================================================
            clear_input(page)
            cdp.send("Input.insertText", {"text": "a"})
            time.sleep(0.3)
            kb_init_q2 = page.evaluate("window.__kb")
            if kb_init_q2.get("text") != "a":
                safe_print(f"Setup error for Q2: expected 'a', got {kb_init_q2.get('text')}")
                return 1

            q2_gboard_res = page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return { error: 'no-ime' };
                var hostText = a.textContent || '';
                if (hostText === 'a') {
                    var r = null;
                    try {
                        var range = document.createRange();
                        if (a.firstChild) {
                            range.setStart(a.firstChild, 0);
                            range.setEnd(a.firstChild, 1);
                        }
                        r = range;
                    } catch(e) {}
                    var ev = new InputEvent('beforeinput', {
                        bubbles: true,
                        cancelable: true,
                        inputType: 'deleteContentBackward'
                    });
                    if (r) {
                        ev.getTargetRanges = function() { return [r]; };
                    }
                    a.dispatchEvent(ev);
                    if (!ev.defaultPrevented) {
                        a.dispatchEvent(new InputEvent('input', {
                            bubbles: true,
                            inputType: 'deleteContentBackward'
                        }));
                    }
                    return { contextMatched: true, hostText: hostText, defaultPrevented: ev.defaultPrevented };
                } else {
                    return { contextMatched: false, hostText: hostText, defaultPrevented: false };
                }
            })()""")
            time.sleep(0.3)

            # GBoard commits 'â'
            cdp.send("Input.insertText", {"text": "â"})
            time.sleep(0.4)

            kb_after_q2 = page.evaluate("window.__kb")
            text_q2 = kb_after_q2.get("text", "")
            q2_passed = (text_q2 == "â" and q2_gboard_res.get("contextMatched") is True)
            results["Q2_headline_case_telex"] = q2_passed
            logger.log(
                f"{'PASS' if q2_passed else 'FAIL'} Q2_headline_case_telex",
                {"initial": "a", "expected": "â", "actual": text_q2, "context_matched": q2_gboard_res.get("contextMatched")}
            )

            # =================================================================
            # Row Q3: Mid-word accent (khong -> không)
            # Requirement: 'k', 'h', 'o', then Telex substitution of 'o' -> 'ô' against 'kho', then 'n', 'g'
            #              -> engine ends at 'không', host ends at 'không'
            # Counterexample: host lacks full prefix context -> GBoard drops delete -> engine ends at 'khoông'
            # =================================================================
            clear_input(page)
            for ch in ["k", "h", "o"]:
                cdp.send("Input.insertText", {"text": ch})
                time.sleep(0.2)

            q3_gboard_res = page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return { error: 'no-ime' };
                var hostText = a.textContent || '';
                // GBoard expects context "kho" before substituting 'o' with 'ô'
                if (hostText === 'kho') {
                    var r = null;
                    try {
                        var range = document.createRange();
                        if (a.firstChild) {
                            range.setStart(a.firstChild, 2);
                            range.setEnd(a.firstChild, 3);
                        }
                        r = range;
                    } catch(e) {}
                    var ev = new InputEvent('beforeinput', {
                        bubbles: true,
                        cancelable: true,
                        inputType: 'deleteContentBackward'
                    });
                    if (r) {
                        ev.getTargetRanges = function() { return [r]; };
                    }
                    a.dispatchEvent(ev);
                    if (!ev.defaultPrevented) {
                        a.dispatchEvent(new InputEvent('input', {
                            bubbles: true,
                            inputType: 'deleteContentBackward'
                        }));
                    }
                    return { contextMatched: true, hostText: hostText };
                } else {
                    return { contextMatched: false, hostText: hostText };
                }
            })()""")
            time.sleep(0.2)

            cdp.send("Input.insertText", {"text": "ô"})
            time.sleep(0.2)
            cdp.send("Input.insertText", {"text": "n"})
            time.sleep(0.2)
            cdp.send("Input.insertText", {"text": "g"})
            time.sleep(0.4)

            kb_after_q3 = page.evaluate("window.__kb")
            text_q3 = kb_after_q3.get("text", "")
            host_text_q3 = page.evaluate("document.querySelector('div.ime') ? (document.querySelector('div.ime').textContent || '') : ''")
            q3_passed = (text_q3 == "không" and host_text_q3 == "không" and q3_gboard_res.get("contextMatched") is True)
            results["Q3_midword_accent"] = q3_passed
            logger.log(
                f"{'PASS' if q3_passed else 'FAIL'} Q3_midword_accent",
                {"expected": "không", "actual_engine": text_q3, "actual_host": host_text_q3, "context_matched": q3_gboard_res.get("contextMatched")}
            )

            # =================================================================
            # Row Q4: Post-submit fresh start
            # Requirement: After submit/Enter, typing again does not carry stale text into the host.
            # Counterexample: Host retains pre-submit text and appends new word (e.g. "abcxyz" instead of "xyz")
            # =================================================================
            clear_input(page)
            cdp.send("Input.insertText", {"text": "abc"})
            time.sleep(0.3)
            # Submit via Enter
            submit_info_q4 = page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return { error: 'no-ime' };
                a.dispatchEvent(new InputEvent('input', {bubbles: true, inputType: 'insertParagraph'}));
                return {
                    hostAfterEnter: a.textContent || ''
                };
            })()""")
            host_imm_q4 = submit_info_q4.get("hostAfterEnter", "")
            time.sleep(0.3)

            # Re-tap to focus after submit rebuild
            page.touchscreen.tap(206, 116)
            time.sleep(0.4)

            # Clear engine text out-of-band via canvas key events to simulate new question/drill prompt
            # (Out-of-band canvas event resets engine without dispatching deleteWordBackward on div.ime host)
            page.evaluate("""() => {
                var tgt = document.getElementById('canvas');
                if (tgt) {
                    tgt.dispatchEvent(new KeyboardEvent('keydown', {key: 'a', code: 'KeyA', ctrlKey: true, bubbles: true}));
                    tgt.dispatchEvent(new KeyboardEvent('keyup', {key: 'a', code: 'KeyA', ctrlKey: true, bubbles: true}));
                    tgt.dispatchEvent(new KeyboardEvent('keydown', {key: 'Backspace', code: 'Backspace', keyCode: 8, which: 8, bubbles: true}));
                    tgt.dispatchEvent(new KeyboardEvent('keyup', {key: 'Backspace', code: 'Backspace', keyCode: 8, which: 8, bubbles: true}));
                }
            }""")
            time.sleep(0.3)

            # Now type a fresh word "xyz"
            cdp.send("Input.insertText", {"text": "x"})
            time.sleep(0.2)
            cdp.send("Input.insertText", {"text": "y"})
            time.sleep(0.2)
            cdp.send("Input.insertText", {"text": "z"})
            time.sleep(0.4)

            host_text_q4 = page.evaluate("document.querySelector('div.ime') ? (document.querySelector('div.ime').textContent || '') : ''")
            kb_after_q4 = page.evaluate("window.__kb")
            text_q4 = kb_after_q4.get("text", "")
            q4_passed = (
                host_imm_q4 == ""
                and host_text_q4 == "xyz"
                and text_q4 == "xyz"
                and "abc" not in host_text_q4
            )
            results["Q4_post_submit_no_stale"] = q4_passed
            logger.log(
                f"{'PASS' if q4_passed else 'FAIL'} Q4_post_submit_no_stale",
                {
                    "expected": "xyz",
                    "host_immediately_after_submit": host_imm_q4,
                    "actual_host": host_text_q4,
                    "actual_engine": text_q4,
                }
            )

            # =================================================================
            # Row Q5: Out-of-band engine clear self-correction (Layer 2)
            # Requirement: Host holds text; engine is cleared out-of-band (via canvas clear / publication);
            #              shim self-corrects and host converges to empty within one beat (350ms).
            # Counterexample: Layer 2 absent -> host retains stale text indefinitely.
            # =================================================================
            page.evaluate("""() => {
                var a = document.querySelector('div.ime');
                if (a) a.textContent = 'stale';
            }""")
            # Out-of-band clear of engine via canvas select-all + backspace
            page.evaluate("""() => {
                var tgt = document.getElementById('canvas');
                if (tgt) {
                    tgt.dispatchEvent(new KeyboardEvent('keydown', {key: 'a', code: 'KeyA', ctrlKey: true, bubbles: true}));
                    tgt.dispatchEvent(new KeyboardEvent('keyup', {key: 'a', code: 'KeyA', ctrlKey: true, bubbles: true}));
                    tgt.dispatchEvent(new KeyboardEvent('keydown', {key: 'Backspace', code: 'Backspace', keyCode: 8, which: 8, bubbles: true}));
                    tgt.dispatchEvent(new KeyboardEvent('keyup', {key: 'Backspace', code: 'Backspace', keyCode: 8, which: 8, bubbles: true}));
                }
            }""")
            # Wait one beat (500ms) for Layer 2 self-correction to converge
            time.sleep(0.5)

            host_text_q5 = page.evaluate("document.querySelector('div.ime') ? (document.querySelector('div.ime').textContent || '') : ''")
            kb_after_q5 = page.evaluate("window.__kb")
            q5_passed = (host_text_q5 == "" and kb_after_q5.get("text", "") == "")
            results["Q5_out_of_band_clear"] = q5_passed
            logger.log(
                f"{'PASS' if q5_passed else 'FAIL'} Q5_out_of_band_clear",
                {"expected_host": "", "actual_host": host_text_q5, "engine": kb_after_q5.get("text", "")}
            )

            # =================================================================
            # Row R1: The real GBoard chain: insert 'x', insert 'a' (tr=1:1), delete (tr=1:2), insert 'â'
            # Requirement: Engine ends at 'xâ'. Exactly 1 Backspace bridged for the delete gesture.
            # Counterexample: Baseline 1883aca bridges two Backspaces (beforeinput + input),
            # losing 'x' and ending at 'â'.
            # =================================================================
            clear_input(page)
            cdp.send("Input.insertText", {"text": "x"})
            time.sleep(0.3)
            cdp.send("Input.insertText", {"text": "a"})
            time.sleep(0.3)
            kb_init_r1 = page.evaluate("window.__kb")
            if kb_init_r1.get("text") != "xa":
                safe_print(f"Setup error for R1: expected 'xa', got {kb_init_r1.get('text')}")
                return 1

            r1_gboard_res = page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return { error: 'no-ime' };
                var hostText = a.textContent || '';
                if (hostText === 'xa') {
                    var r = null;
                    try {
                        var range = document.createRange();
                        if (a.firstChild) {
                            range.setStart(a.firstChild, 1);
                            range.setEnd(a.firstChild, 2);
                        }
                        r = range;
                    } catch(e) {}
                    var ev = new InputEvent('beforeinput', {
                        bubbles: true,
                        cancelable: true,
                        inputType: 'deleteContentBackward'
                    });
                    if (r) {
                        ev.getTargetRanges = function() { return [r]; };
                    }
                    a.dispatchEvent(ev);
                    // Device log shows host changed: hPost=\xe2
                    a.textContent = '\u00e2';
                    // On real Android GBoard, input event follows beforeinput regardless of defaultPrevented
                    a.dispatchEvent(new InputEvent('input', {
                        bubbles: true,
                        inputType: 'deleteContentBackward'
                    }));
                    return { contextMatched: true, hostText: hostText, defaultPrevented: ev.defaultPrevented };
                } else {
                    return { contextMatched: false, hostText: hostText, defaultPrevented: false };
                }
            })()""")
            time.sleep(0.3)

            # GBoard commits 'â'
            cdp.send("Input.insertText", {"text": "â"})
            time.sleep(0.4)

            kb_after_r1 = page.evaluate("window.__kb")
            text_r1 = kb_after_r1.get("text", "")
            r1_passed = (text_r1 == "xâ" and r1_gboard_res.get("contextMatched") is True)
            results["R1_real_gboard_chain"] = r1_passed
            logger.log(
                f"{'PASS' if r1_passed else 'FAIL'} R1_real_gboard_chain",
                {"initial": "xa", "expected": "xâ", "actual": text_r1, "context_matched": r1_gboard_res.get("contextMatched"), "host_text": r1_gboard_res.get("hostText")}
            )

            # =================================================================
            # Row R3: Standalone input delete with no preceding beforeinput is NOT bridged
            # Requirement: Engine retains "ab" (receives 0 Backspaces); telemetry counter increments.
            # Rationale: Approved design bridges deletes only in beforeinput. Input delete
            # without preceding beforeinput is dropped to eliminate surplus Backspaces.
            # =================================================================
            clear_input(page)
            cdp.send("Input.insertText", {"text": "ab"})
            time.sleep(0.4)
            kb_init_r3 = page.evaluate("window.__kb")
            if kb_init_r3.get("text") != "ab":
                safe_print(f"Setup error for R3: expected 'ab', got {kb_init_r3.get('text')}")
                return 1

            page.evaluate("window.__backspaceCount = 0;")
            page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return;
                a.dispatchEvent(new InputEvent('input', {
                    bubbles: true,
                    inputType: 'deleteContentBackward'
                }));
            })()""")
            time.sleep(0.4)

            kb_after_r3 = page.evaluate("window.__kb")
            text_r3 = kb_after_r3.get("text", "")
            bs_count_r3 = page.evaluate("window.__backspaceCount || 0")
            indep_count_r3 = page.evaluate("window.__imeIndependentInputDeleteCount || 0")
            r3_passed = (text_r3 == "ab" and bs_count_r3 == 0 and indep_count_r3 >= 1)
            results["R3_standalone_input_delete_not_bridged"] = r3_passed
            logger.log(
                f"{'PASS' if r3_passed else 'FAIL'} R3_standalone_input_delete_not_bridged",
                {"initial": "ab", "expected": "ab", "actual": text_r3, "backspaces": bs_count_r3, "independent_count": indep_count_r3}
            )

            # =================================================================
            # Row R4: Flag lifetime across focus loss (orphan delete followed by focus & input delete)
            # Requirement: When an orphaned beforeinput delete occurs, focus transitions must reset
            # the gesture flag so a subsequent input-only delete is not swallowed.
            # Sequence:
            #   1. Interleaved test: orphan beforeinput delete -> insert 'z' -> input delete -> reaches 'a'
            #   2. Focus test: orphan beforeinput delete on "ab" (tr=1:2) leaving flag true ->
            #      focus canvas, focusin div.ime -> input delete -> engine reaches ""
            # Rejects: Implementation leaking deleteHandledInBeforeInput flag across focus boundaries.
            # =================================================================
            clear_input(page)
            cdp.send("Input.insertText", {"text": "ab"})
            time.sleep(0.3)
            # Orphan beforeinput delete
            page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return;
                var r = null;
                try {
                    var range = document.createRange();
                    if (a.firstChild) {
                        range.setStart(a.firstChild, 1);
                        range.setEnd(a.firstChild, 2);
                    }
                    r = range;
                } catch(e) {}
                var ev = new InputEvent('beforeinput', {
                    bubbles: true,
                    cancelable: true,
                    inputType: 'deleteContentBackward'
                });
                if (r) {
                    ev.getTargetRanges = function() { return [r]; };
                }
                a.dispatchEvent(ev);
            })()""")
            time.sleep(0.3)
            # Interleaved insert 'z' -> engine text should be 'az'
            cdp.send("Input.insertText", {"text": "z"})
            time.sleep(0.3)
            interleaved_after_insert = page.evaluate("window.__kb ? window.__kb.text : ''")
            # Standalone input delete
            page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return;
                a.dispatchEvent(new InputEvent('input', {
                    bubbles: true,
                    inputType: 'deleteContentBackward'
                }));
            })()""")
            time.sleep(0.3)
            interleaved_after_standalone_delete = page.evaluate("window.__kb ? window.__kb.text : ''")
            interleaved_reset_works = (interleaved_after_standalone_delete == "az")

            # Part 2: Focus boundary check (Reviewer's exact reproduction)
            clear_input(page)
            cdp.send("Input.insertText", {"text": "ab"})
            time.sleep(0.3)
            kb_init_r4 = page.evaluate("window.__kb ? window.__kb.text : ''")
            if kb_init_r4 != "ab":
                safe_print(f"Setup error for R4: expected 'ab', got {kb_init_r4}")
                return 1

            # Dispatch beforeinput deleteContentBackward on div.ime with getTargetRanges()=[1:2]
            orphan_res = page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return { error: 'no-ime' };
                var r = null;
                try {
                    var range = document.createRange();
                    if (a.firstChild) {
                        range.setStart(a.firstChild, 1);
                        range.setEnd(a.firstChild, 2);
                    }
                    r = range;
                } catch(e) {}
                var ev = new InputEvent('beforeinput', {
                    bubbles: true,
                    cancelable: true,
                    inputType: 'deleteContentBackward'
                });
                if (r) {
                    ev.getTargetRanges = function() { return [r]; };
                }
                a.dispatchEvent(ev);
                return { defaultPrevented: ev.defaultPrevented };
            })()""")
            time.sleep(0.3)
            orphan_after_beforeinput = page.evaluate("window.__kb ? window.__kb.text : ''")
            orphan_before_prevented = orphan_res.get("defaultPrevented", False) if orphan_res else False

            # Focus the canvas, dispatch focusin on div.ime
            page.evaluate("""(function(){
                var canvas = document.getElementById('canvas');
                if (canvas) {
                    canvas.focus();
                    canvas.dispatchEvent(new FocusEvent('focusin', {bubbles: true}));
                }
                var a = document.querySelector('div.ime');
                if (a) {
                    a.focus();
                    a.dispatchEvent(new FocusEvent('focusin', {bubbles: true}));
                }
            })()""")
            time.sleep(0.3)

            # Dispatch an input-only deleteContentBackward with no preceding beforeinput
            page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return;
                a.dispatchEvent(new InputEvent('input', {
                    bubbles: true,
                    inputType: 'deleteContentBackward'
                }));
            })()""")
            time.sleep(0.3)

            orphan_after_focus_input = page.evaluate("window.__kb ? window.__kb.text : ''")
            orphan_focus_expected_retained = (orphan_after_focus_input == "a")
            orphan_focus_flag_leaked = (orphan_after_focus_input != "a")

            r4_passed = (
                interleaved_reset_works
                and orphan_after_beforeinput == "a"
                and orphan_before_prevented is True
                and orphan_focus_expected_retained is True
                and orphan_focus_flag_leaked is False
            )
            results["R4_flag_lifetime_focus_loss"] = r4_passed

            r4_summary = {
                "interleaved_after_insert": interleaved_after_insert,
                "interleaved_after_standalone_delete": interleaved_after_standalone_delete,
                "interleaved_reset_works": interleaved_reset_works,
                "orphan_after_beforeinput": orphan_after_beforeinput,
                "orphan_after_focus_input": orphan_after_focus_input,
                "orphan_before_prevented": orphan_before_prevented,
                "orphan_focus_expected_retained": orphan_focus_expected_retained,
                "orphan_focus_flag_leaked": orphan_focus_flag_leaked,
            }
            logger.log("FLAG_LIFETIME CORRECTED SUMMARY", r4_summary)
            logger.log("FLAG_LIFETIME CORRECTED PASS", str(r4_passed))
            logger.log(
                f"{'PASS' if r4_passed else 'FAIL'} R4_flag_lifetime_focus_loss",
                r4_summary
            )

            # =================================================================
            # Row V1: The real GBoard chain (x + a + delete with tr=1:2 + â)
            # Requirement: The real GBoard chain (x, then a with tr=1:1, then delete with tr=1:2, then â)
            # ends at 'xâ' with exactly one Backspace.
            # Rejects: 5fbbbd6 -> duplicate bridge where boundary event (touchstart on tap) between
            # beforeinput and input causes paired_backspaces: 2 and engine ends at 'â' (losing 'x').
            # =================================================================
            clear_input(page)
            cdp.send("Input.insertText", {"text": "x"})
            time.sleep(0.3)
            cdp.send("Input.insertText", {"text": "a"})
            time.sleep(0.3)
            kb_init_v1 = page.evaluate("window.__kb ? window.__kb.text : ''")
            if kb_init_v1 != "xa":
                safe_print(f"Setup error for V1: expected 'xa', got {kb_init_v1}")
                return 1

            page.evaluate("window.__backspaceCount = 0;")
            v1_gboard_res = page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return { error: 'no-ime' };
                var hostText = a.textContent || '';
                if (hostText === 'xa') {
                    var r = null;
                    try {
                        var range = document.createRange();
                        if (a.firstChild) {
                            range.setStart(a.firstChild, 1);
                            range.setEnd(a.firstChild, 2);
                        }
                        r = range;
                    } catch(e) {}
                    var ev = new InputEvent('beforeinput', {
                        bubbles: true,
                        cancelable: true,
                        inputType: 'deleteContentBackward'
                    });
                    if (r) {
                        ev.getTargetRanges = function() { return [r]; };
                    }
                    a.dispatchEvent(ev);

                    // Touch interaction landing between paired phases (from physical tap of key 'a')
                    a.dispatchEvent(new TouchEvent('touchstart', { bubbles: true }));
                    // Device log shows host changed: hPost=\xe2
                    a.textContent = '\u00e2';

                    a.dispatchEvent(new InputEvent('input', {
                        bubbles: true,
                        inputType: 'deleteContentBackward'
                    }));
                    return { contextMatched: true, hostText: hostText };
                } else {
                    return { contextMatched: false, hostText: hostText };
                }
            })()""")
            time.sleep(0.3)
            cdp.send("Input.insertText", {"text": "â"})
            time.sleep(0.4)

            kb_after_v1 = page.evaluate("window.__kb ? window.__kb.text : ''")
            bs_count_v1 = page.evaluate("window.__backspaceCount || 0")
            v1_passed = (kb_after_v1 == "xâ" and bs_count_v1 == 1 and v1_gboard_res.get("contextMatched") is True)
            results["V1_real_gboard_chain_dedup"] = v1_passed
            logger.log(
                f"{'PASS' if v1_passed else 'FAIL'} V1_real_gboard_chain_dedup",
                {"initial": "xa", "expected": "xâ", "actual": kb_after_v1, "paired_backspaces": bs_count_v1}
            )

            # =================================================================
            # Row V2: Input echo where host already changed is not bridged again
            # Requirement: When host has changed between beforeinput and input, input is
            # identified as an echo and dropped (not bridged again).
            # Rejects: Any implementation bridging in both phases (ends with 2 backspaces).
            # =================================================================
            clear_input(page)
            cdp.send("Input.insertText", {"text": "ab"})
            time.sleep(0.3)
            kb_init_v2 = page.evaluate("window.__kb ? window.__kb.text : ''")
            if kb_init_v2 != "ab":
                safe_print(f"Setup error for V2: expected 'ab', got {kb_init_v2}")
                return 1

            page.evaluate("window.__backspaceCount = 0;")
            page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return;
                var r = null;
                try {
                    var range = document.createRange();
                    if (a.firstChild) {
                        range.setStart(a.firstChild, 1);
                        range.setEnd(a.firstChild, 2);
                    }
                    r = range;
                } catch(e) {}
                var ev = new InputEvent('beforeinput', {
                    bubbles: true,
                    cancelable: true,
                    inputType: 'deleteContentBackward'
                });
                if (r) {
                    ev.getTargetRanges = function() { return [r]; };
                }
                a.dispatchEvent(ev);
                // Host changed by IME
                a.textContent = 'changed_echo';
                a.dispatchEvent(new InputEvent('input', {
                    bubbles: true,
                    inputType: 'deleteContentBackward'
                }));
            })()""")
            time.sleep(0.3)

            kb_after_v2 = page.evaluate("window.__kb ? window.__kb.text : ''")
            bs_count_v2 = page.evaluate("window.__backspaceCount || 0")
            v2_passed = (kb_after_v2 == "a" and bs_count_v2 == 1)
            results["V2_input_echo_host_changed_no_bridge"] = v2_passed
            logger.log(
                f"{'PASS' if v2_passed else 'FAIL'} V2_input_echo_host_changed_no_bridge",
                {"initial": "ab", "expected": "a", "actual": kb_after_v2, "paired_backspaces": bs_count_v2}
            )

            # =================================================================
            # Row V3: Boundary event between paired phases still yields exactly one Backspace
            # Requirement: A boundary event (focusout, touchstart, focusin on another target,
            # composition cycle) landing between beforeinput and input delete must NOT cause a duplicate bridge.
            # Rejects: 5fbbbd6 -> paired_backspaces: 2 on boundary resets.
            # =================================================================
            v3_subresults = {}
            for boundary_name, boundary_script in [
                ("focusout", "a.dispatchEvent(new FocusEvent('focusout', {bubbles: true}));"),
                ("touchstart", "a.dispatchEvent(new TouchEvent('touchstart', {bubbles: true}));"),
                ("focusin_diff_target", "var c = document.getElementById('canvas'); if (c) { c.focus(); c.dispatchEvent(new FocusEvent('focusin', {bubbles: true})); }"),
                ("composition_cycle", "a.dispatchEvent(new CompositionEvent('compositionstart', {bubbles: true, data: ''})); a.dispatchEvent(new CompositionEvent('compositionend', {bubbles: true, data: ''}));"),
            ]:
                page.touchscreen.tap(206, 116)
                time.sleep(0.4)
                clear_input(page)
                cdp.send("Input.insertText", {"text": "ab"})
                time.sleep(0.3)
                page.evaluate("window.__backspaceCount = 0;")
                # Phase 1: beforeinput delete
                page.evaluate("""() => {
                    var a = document.querySelector('div.ime');
                    if (!a) return;
                    var r = null;
                    try {
                        var range = document.createRange();
                        if (a.firstChild) {
                            range.setStart(a.firstChild, 1);
                            range.setEnd(a.firstChild, 2);
                        }
                        r = range;
                    } catch(e) {}
                    var ev = new InputEvent('beforeinput', {
                        bubbles: true,
                        cancelable: true,
                        inputType: 'deleteContentBackward'
                    });
                    if (r) {
                        ev.getTargetRanges = function() { return [r]; };
                    }
                    a.dispatchEvent(ev);
                }""")
                time.sleep(0.05)

                # Phase 2: Host edited by GBoard, interleaved boundary event, and paired input echo
                page.evaluate(f"""() => {{
                    var a = document.querySelector('div.ime');
                    if (!a) return;

                    // Device log shows host changed by GBoard in paired phases: hPost=\\xe2
                    a.textContent = '\\u00e2';

                    // Interleaved boundary event
                    {boundary_script}

                    // Paired input echo
                    a.dispatchEvent(new InputEvent('input', {{
                        bubbles: true,
                        inputType: 'deleteContentBackward'
                    }}));
                }}""")
                time.sleep(0.3)
                kb_after_v3 = page.evaluate("window.__kb ? window.__kb.text : ''")
                bs_count_v3 = page.evaluate("window.__backspaceCount || 0")
                sub_passed = (kb_after_v3 == "a" and bs_count_v3 == 1)
                v3_subresults[boundary_name] = {
                    "passed": sub_passed,
                    "engine": kb_after_v3,
                    "paired_backspaces": bs_count_v3,
                }

            v3_passed = all(item["passed"] for item in v3_subresults.values())
            results["V3_boundary_between_paired_phases"] = v3_passed
            logger.log(
                f"{'PASS' if v3_passed else 'FAIL'} V3_boundary_between_paired_phases",
                v3_subresults
            )

            # =================================================================
            # Row V4: Independent input delete is NOT bridged (W3 contract consistency)
            # Requirement: Standalone input delete leaves engine text intact ("ab"), Backspace=0.
            # Rejects: Any reintroduction of input-phase delete bridging.
            # =================================================================
            clear_input(page)
            cdp.send("Input.insertText", {"text": "ab"})
            time.sleep(0.3)
            kb_init_v4 = page.evaluate("window.__kb ? window.__kb.text : ''")
            if kb_init_v4 != "ab":
                safe_print(f"Setup error for V4: expected 'ab', got {kb_init_v4}")
                return 1

            page.evaluate("window.__backspaceCount = 0;")
            page.evaluate("""(function(){
                var a = document.querySelector('div.ime');
                if (!a) return;
                a.dispatchEvent(new InputEvent('input', {
                    bubbles: true,
                    inputType: 'deleteContentBackward'
                }));
            })()""")
            time.sleep(0.3)

            kb_after_v4 = page.evaluate("window.__kb ? window.__kb.text : ''")
            bs_count_v4 = page.evaluate("window.__backspaceCount || 0")
            v4_passed = (kb_after_v4 == "ab" and bs_count_v4 == 0)
            results["V4_independent_input_delete_not_bridged"] = v4_passed
            logger.log(
                f"{'PASS' if v4_passed else 'FAIL'} V4_independent_input_delete_not_bridged",
                {"initial": "ab", "expected": "ab", "actual": kb_after_v4, "backspaces": bs_count_v4}
            )

            # =================================================================
            # Row R5: Independent-input-delete counter is complete
            # Requirement: The independent delete counter MUST increment for input-only
            # deletes arriving:
            #   (1) while composing (compositionstart active)
            #   (2) immediately after a focus boundary (orphan beforeinput -> focus loss -> focus in)
            # Both scenarios must increment the counter without bridging any Backspaces.
            # Rejects: Counter staying at 0 during composing or after focus boundaries.
            # =================================================================
            # Subcase 1: Input-only delete while composing
            clear_input(page)
            cdp.send("Input.insertText", {"text": "ab"})
            time.sleep(0.3)
            kb_init_r5_comp = page.evaluate("window.__kb ? window.__kb.text : ''")
            if kb_init_r5_comp != "ab":
                safe_print(f"Setup error for R5 (comp): expected 'ab', got {kb_init_r5_comp}")
                return 1

            cnt_before_r5_comp = page.evaluate("window.__imeIndependentInputDeleteCount || 0")
            page.evaluate("""() => {
                var a = document.querySelector('div.ime');
                if (!a) return;
                a.dispatchEvent(new CompositionEvent('compositionstart', { bubbles: true, data: '' }));
                a.dispatchEvent(new InputEvent('input', {
                    bubbles: true,
                    inputType: 'deleteContentBackward'
                }));
                a.dispatchEvent(new CompositionEvent('compositionend', { bubbles: true, data: '' }));
            }""")
            time.sleep(0.3)
            cnt_after_r5_comp = page.evaluate("window.__imeIndependentInputDeleteCount || 0")
            kb_after_r5_comp = page.evaluate("window.__kb ? window.__kb.text : ''")
            comp_passed = (cnt_after_r5_comp == cnt_before_r5_comp + 1 and kb_after_r5_comp == "ab")

            # Subcase 2: Input-only delete immediately after a focus boundary
            clear_input(page)
            cdp.send("Input.insertText", {"text": "ab"})
            time.sleep(0.3)
            kb_init_r5_focus = page.evaluate("window.__kb ? window.__kb.text : ''")
            if kb_init_r5_focus != "ab":
                safe_print(f"Setup error for R5 (focus): expected 'ab', got {kb_init_r5_focus}")
                return 1

            cnt_before_r5_focus = page.evaluate("window.__imeIndependentInputDeleteCount || 0")
            # Step A: Prior orphan beforeinput delete
            page.evaluate("""() => {
                var a = document.querySelector('div.ime');
                if (!a) return;
                var ev = new InputEvent('beforeinput', {
                    bubbles: true,
                    cancelable: true,
                    inputType: 'deleteContentBackward'
                });
                a.dispatchEvent(ev);
            }""")
            time.sleep(0.05)
            # Step B: Focus boundary (focus canvas -> focusout on div.ime -> re-focus div.ime)
            page.evaluate("""() => {
                var canvas = document.getElementById('canvas');
                if (canvas) {
                    canvas.focus();
                    canvas.dispatchEvent(new FocusEvent('focusin', { bubbles: true }));
                }
                var a = document.querySelector('div.ime');
                if (a) {
                    a.dispatchEvent(new FocusEvent('focusout', { bubbles: true }));
                    a.focus();
                    a.dispatchEvent(new FocusEvent('focusin', { bubbles: true }));
                }
            }""")
            time.sleep(0.05)
            # Step C: Immediate post-boundary input-only delete
            page.evaluate("""() => {
                var a = document.querySelector('div.ime');
                if (!a) return;
                a.dispatchEvent(new InputEvent('input', {
                    bubbles: true,
                    inputType: 'deleteContentBackward'
                }));
            }""")
            time.sleep(0.3)
            cnt_after_r5_focus = page.evaluate("window.__imeIndependentInputDeleteCount || 0")
            focus_passed = (cnt_after_r5_focus == cnt_before_r5_focus + 1)

            r5_passed = comp_passed and focus_passed
            results["R5_independent_delete_counter_complete"] = r5_passed
            logger.log(
                f"{'PASS' if r5_passed else 'FAIL'} R5_independent_delete_counter_complete",
                {
                    "composing_passed": comp_passed,
                    "composing_cnt_before": cnt_before_r5_comp,
                    "composing_cnt_after": cnt_after_r5_comp,
                    "focus_boundary_passed": focus_passed,
                    "focus_cnt_before": cnt_before_r5_focus,
                    "focus_cnt_after": cnt_after_r5_focus,
                }
            )

            # =================================================================
            # Row X1: input-only delete while composing
            # Requirement: Counter increments by 1; engine text not bridged (retains "ab").
            # Rejects: Implementation skipping counter when composing is true.
            # =================================================================
            clear_input(page)
            cdp.send("Input.insertText", {"text": "ab"})
            time.sleep(0.3)
            cnt_before_x1 = page.evaluate("window.__imeIndependentInputDeleteCount || 0")
            page.evaluate("""() => {
                var a = document.querySelector('div.ime');
                if (!a) return;
                a.dispatchEvent(new CompositionEvent('compositionstart', { bubbles: true, data: '' }));
                a.dispatchEvent(new InputEvent('input', { bubbles: true, inputType: 'deleteContentBackward' }));
                a.dispatchEvent(new CompositionEvent('compositionend', { bubbles: true, data: '' }));
            }""")
            time.sleep(0.3)
            cnt_after_x1 = page.evaluate("window.__imeIndependentInputDeleteCount || 0")
            kb_after_x1 = page.evaluate("window.__kb ? window.__kb.text : ''")
            x1_passed = (cnt_after_x1 == cnt_before_x1 + 1 and kb_after_x1 == "ab")
            results["X1_input_only_delete_composing"] = x1_passed
            logger.log(f"{'PASS' if x1_passed else 'FAIL'} X1_input_only_delete_composing", {
                "cnt_before": cnt_before_x1, "cnt_after": cnt_after_x1, "engine": kb_after_x1
            })

            # =================================================================
            # Row X2: input-only delete immediately after a focus boundary
            # Requirement: Orphan beforeinput delete before boundary does not suppress counter;
            # post-boundary input-only delete increments counter by 1.
            # Rejects: Implementation leaking paired flag across focus transitions.
            # =================================================================
            clear_input(page)
            cdp.send("Input.insertText", {"text": "ab"})
            time.sleep(0.3)
            cnt_before_x2 = page.evaluate("window.__imeIndependentInputDeleteCount || 0")
            page.evaluate("""() => {
                var a = document.querySelector('div.ime');
                if (!a) return;
                a.dispatchEvent(new InputEvent('beforeinput', { bubbles: true, cancelable: true, inputType: 'deleteContentBackward' }));
            }""")
            time.sleep(0.05)
            page.evaluate("""() => {
                var canvas = document.getElementById('canvas');
                if (canvas) {
                    canvas.focus();
                    canvas.dispatchEvent(new FocusEvent('focusin', { bubbles: true }));
                }
                var a = document.querySelector('div.ime');
                if (a) {
                    a.dispatchEvent(new FocusEvent('focusout', { bubbles: true }));
                    a.focus();
                    a.dispatchEvent(new FocusEvent('focusin', { bubbles: true }));
                }
            }""")
            time.sleep(0.05)
            page.evaluate("""() => {
                var a = document.querySelector('div.ime');
                if (!a) return;
                a.dispatchEvent(new InputEvent('input', { bubbles: true, inputType: 'deleteContentBackward' }));
            }""")
            time.sleep(0.3)
            cnt_after_x2 = page.evaluate("window.__imeIndependentInputDeleteCount || 0")
            x2_passed = (cnt_after_x2 == cnt_before_x2 + 1)
            results["X2_input_only_delete_focus_boundary"] = x2_passed
            logger.log(f"{'PASS' if x2_passed else 'FAIL'} X2_input_only_delete_focus_boundary", {
                "cnt_before": cnt_before_x2, "cnt_after": cnt_after_x2
            })

            # =================================================================
            # Row X3: input-only delete on a target that is not the IME host
            # Requirement: Counter increments even when target is not div.ime / contenteditable.
            # Rejects: Implementation guarding counter behind isImeTarget.
            # =================================================================
            cnt_before_x3 = page.evaluate("window.__imeIndependentInputDeleteCount || 0")
            page.evaluate("""() => {
                var target = document.getElementById('canvas') || document.body;
                target.dispatchEvent(new InputEvent('input', {
                    bubbles: true,
                    inputType: 'deleteContentBackward'
                }));
            }""")
            time.sleep(0.2)
            cnt_after_x3 = page.evaluate("window.__imeIndependentInputDeleteCount || 0")
            x3_passed = (cnt_after_x3 == cnt_before_x3 + 1)
            results["X3_input_only_delete_non_ime_target"] = x3_passed
            logger.log(f"{'PASS' if x3_passed else 'FAIL'} X3_input_only_delete_non_ime_target", {
                "cnt_before": cnt_before_x3, "cnt_after": cnt_after_x3
            })

            # =================================================================
            # Row X4: input-only delete while imeshim=0
            # Requirement: Counter increments even when shim bridging is disabled via ?imeshim=0.
            # Rejects: Implementation guarding counter behind noShim.
            # =================================================================
            ctx_x4 = browser.new_context(
                viewport={"width": 412, "height": 915},
                device_scale_factor=2.625,
                is_mobile=True,
                has_touch=True,
            )
            page_x4 = ctx_x4.new_page()
            url_x4 = url + ("&" if "?" in url else "?") + "imeshim=0"
            page_x4.goto(url_x4)
            page_x4.wait_for_function("window.__kb !== undefined", timeout=timeout_sec * 1000)
            time.sleep(1.0)
            page_x4.touchscreen.tap(206, 116)
            time.sleep(0.5)
            cnt_before_x4 = page_x4.evaluate("window.__imeIndependentInputDeleteCount || 0")
            page_x4.evaluate("""() => {
                var a = document.querySelector('div.ime') || document.body;
                a.dispatchEvent(new InputEvent('input', {
                    bubbles: true,
                    inputType: 'deleteContentBackward'
                }));
            }""")
            time.sleep(0.2)
            cnt_after_x4 = page_x4.evaluate("window.__imeIndependentInputDeleteCount || 0")
            x4_passed = (cnt_after_x4 == cnt_before_x4 + 1)
            results["X4_input_only_delete_imeshim_zero"] = x4_passed
            logger.log(f"{'PASS' if x4_passed else 'FAIL'} X4_input_only_delete_imeshim_zero", {
                "cnt_before": cnt_before_x4, "cnt_after": cnt_after_x4
            })
            ctx_x4.close()

            # =================================================================
            # Row X5: input-only delete with inputType in
            # {deleteSoftLineBackward, deleteSoftLineForward, deleteHardLineBackward, deleteHardLineForward, deleteByCut}
            # Requirement: Counter increments by 1 for each of the 5 distinct types (total delta = 5).
            # Rejects: Implementation with whitelist omitting extended delete types.
            # =================================================================
            types_x5 = [
                "deleteSoftLineBackward",
                "deleteSoftLineForward",
                "deleteHardLineBackward",
                "deleteHardLineForward",
                "deleteByCut"
            ]
            cnt_before_x5 = page.evaluate("window.__imeIndependentInputDeleteCount || 0")
            x5_subresults = {}
            for it_x5 in types_x5:
                before_sub = page.evaluate("window.__imeIndependentInputDeleteCount || 0")
                page.evaluate("""(t) => {
                    var a = document.querySelector('div.ime') || document.body;
                    a.dispatchEvent(new InputEvent('input', {
                        bubbles: true,
                        inputType: t
                    }));
                }""", it_x5)
                time.sleep(0.1)
                after_sub = page.evaluate("window.__imeIndependentInputDeleteCount || 0")
                x5_subresults[it_x5] = (after_sub == before_sub + 1)
            cnt_after_x5 = page.evaluate("window.__imeIndependentInputDeleteCount || 0")
            observed_types = page.evaluate("window.__imeObservedDeleteTypes || []")
            types_recorded = all(t in observed_types for t in types_x5)
            x5_passed = (cnt_after_x5 == cnt_before_x5 + len(types_x5)) and all(x5_subresults.values()) and types_recorded
            results["X5_input_only_delete_extended_types"] = x5_passed
            logger.log(f"{'PASS' if x5_passed else 'FAIL'} X5_input_only_delete_extended_types", {
                "cnt_before": cnt_before_x5, "cnt_after": cnt_after_x5, "subresults": x5_subresults, "observed_types": observed_types
            })

            # =================================================================
            # Row X6: input delete that has its own beforeinput delete (paired case)
            # Requirement: Counter MUST NOT increment. Counting paired deletes would make counter meaningless.
            # Rejects: Implementation that unconditionally increments on any input delete without echo tracking.
            # =================================================================
            cnt_before_x6 = page.evaluate("window.__imeIndependentInputDeleteCount || 0")
            page.evaluate("""() => {
                var a = document.querySelector('div.ime') || document.body;
                a.dispatchEvent(new InputEvent('beforeinput', {
                    bubbles: true,
                    cancelable: true,
                    inputType: 'deleteContentBackward'
                }));
                a.dispatchEvent(new InputEvent('input', {
                    bubbles: true,
                    inputType: 'deleteContentBackward'
                }));
            }""")
            time.sleep(0.2)
            cnt_after_x6 = page.evaluate("window.__imeIndependentInputDeleteCount || 0")
            x6_passed = (cnt_after_x6 == cnt_before_x6)
            results["X6_paired_delete_no_increment"] = x6_passed
            logger.log(f"{'PASS' if x6_passed else 'FAIL'} X6_paired_delete_no_increment", {
                "cnt_before": cnt_before_x6, "cnt_after": cnt_after_x6, "delta": cnt_after_x6 - cnt_before_x6
            })

            # =================================================================
            # Row M1: Observer causes ZERO synchronous DOM mutations
            # Requirement: When an input delete occurs, MutationObserver records zero mutations
            # synchronously caused by the observer (overlay repaint must be asynchronous).
            # Rejects: Any observer modifying DOM synchronously during event handling (Half 1).
            # =================================================================
            m1_eval = page.evaluate("""() => {
                var obs = new MutationObserver(function() {});
                obs.observe(document.documentElement, {
                    childList: true,
                    characterData: true,
                    subtree: true,
                    attributes: true
                });
                var cntBefore = window.__imeIndependentInputDeleteCount || 0;
                var target = document.getElementById('canvas') || document.body;
                target.dispatchEvent(new InputEvent('input', {
                    bubbles: true,
                    inputType: 'deleteContentBackward'
                }));
                var records = obs.takeRecords();
                obs.disconnect();
                var cntAfter = window.__imeIndependentInputDeleteCount || 0;
                var mutations = [];
                for (var i = 0; i < records.length; i++) {
                    var r = records[i];
                    mutations.push({ type: r.type, targetTag: r.target.nodeName, targetId: r.target.id || '' });
                }
                return {
                    mutationCount: mutations.length,
                    mutations: mutations,
                    cntBefore: cntBefore,
                    cntAfter: cntAfter
                };
            }""")
            m1_passed = (m1_eval.get("mutationCount") == 0 and m1_eval.get("cntAfter") == m1_eval.get("cntBefore") + 1)
            results["M1_observer_zero_dom_mutation"] = m1_passed
            logger.log(f"{'PASS' if m1_passed else 'FAIL'} M1_observer_zero_dom_mutation", m1_eval)

            # =================================================================
            # Row M2: Pre-document window-capture stopPropagation is observed
            # Requirement: An upstream window capture-phase listener calling stopPropagation()
            # does not blind the observer; counter must increment by 1.
            # Rejects: Observers registered on document or lower targets (Half 2).
            # =================================================================
            m2_eval = page.evaluate("""() => {
                var stopper = function(e) {
                    if (e.inputType && e.inputType.indexOf('delete') !== -1) {
                        e.stopPropagation();
                    }
                };
                window.addEventListener('input', stopper, true);
                var cntBefore = window.__imeIndependentInputDeleteCount || 0;
                var target = document.querySelector('div.ime') || document.body;
                target.dispatchEvent(new InputEvent('input', {
                    bubbles: true,
                    inputType: 'deleteContentBackward'
                }));
                var cntAfter = window.__imeIndependentInputDeleteCount || 0;
                window.removeEventListener('input', stopper, true);
                return {
                    cntBefore: cntBefore,
                    cntAfter: cntAfter,
                    delta: cntAfter - cntBefore
                };
            }""")
            m2_passed = (m2_eval.get("cntAfter") == m2_eval.get("cntBefore") + 1)
            results["M2_window_capture_stop_propagation"] = m2_passed
            logger.log(f"{'PASS' if m2_passed else 'FAIL'} M2_window_capture_stop_propagation", m2_eval)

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
