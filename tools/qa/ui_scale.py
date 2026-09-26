#!/usr/bin/env python3
"""Playwright test driver for Mobile UI Scale verification (ADR 0005).

Asserts global content_scale_factor and resulting CSS-pixel metrics on:
1. Pixel 7 Portrait emulation (viewport 412x915, dpr 2.625, mobile touch)
2. Pixel 7 Landscape emulation (viewport 915x412, dpr 2.625, mobile touch)
3. Desktop (viewport 1280x720, dpr 1.0, non-touch)
"""

import argparse
import functools
import http.server
import json
import os
import socket
import socketserver
import sys
import threading
import time
from playwright.sync_api import sync_playwright

DEFAULT_OUT = os.path.join(os.path.dirname(__file__), "ui_scale_result.txt")
DEFAULT_BUILD_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(__file__))), "build", "web")
PROD_URL = "https://pali-made-easy.vercel.app/"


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


class WasmHTTPHandler(http.server.SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header("Cross-Origin-Opener-Policy", "same-origin")
        self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        self.send_header("Cross-Origin-Resource-Policy", "same-origin")
        super().end_headers()

    def log_message(self, *args):
        pass


WasmHTTPHandler.extensions_map = {
    **http.server.SimpleHTTPRequestHandler.extensions_map,
    ".wasm": "application/wasm",
    ".pck": "application/octet-stream",
    ".js": "text/javascript",
}


def find_free_port() -> int:
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


class BackgroundServer:
    def __init__(self, directory: str, port: int = 0):
        self.directory = os.path.abspath(directory)
        self.port = port if port > 0 else find_free_port()
        self.server = None
        self.thread = None

    def start(self) -> None:
        socketserver.TCPServer.allow_reuse_address = True
        handler = functools.partial(WasmHTTPHandler, directory=self.directory)
        self.server = socketserver.TCPServer(("127.0.0.1", self.port), handler)
        self.thread = threading.Thread(target=self.server.serve_forever, daemon=True)
        self.thread.start()
        time.sleep(0.3)

    def stop(self) -> None:
        if self.server:
            try:
                self.server.shutdown()
                self.server.server_close()
            except Exception:
                pass


def poll_ui_metrics(page, timeout_sec: float = 15.0) -> dict:
    start = time.time()
    while time.time() - start < timeout_sec:
        try:
            val = page.evaluate("() => window.__uiMetrics")
            if val is not None and isinstance(val, dict):
                return val
        except Exception:
            pass
        time.sleep(0.5)
    return None


def run_profile_test(browser, profile_name: str, url: str, ctx_options: dict, logger: DriverLogger, timeout_sec: int) -> dict:
    page_errors = []
    ctx = browser.new_context(**ctx_options)
    page = ctx.new_page()
    page.on("pageerror", lambda e: page_errors.append(str(e)))

    logger.log(f"PROFILE_{profile_name.upper()}_NAVIGATE", url)
    try:
        page.goto(url, wait_until="domcontentloaded", timeout=timeout_sec * 1000)
        page.wait_for_selector("#canvas", timeout=timeout_sec * 1000)
    except Exception as e:
        logger.log(f"PROFILE_{profile_name.upper()}_CANVAS_ERROR", str(e))
        ctx.close()
        return {
            "canvas_found": False,
            "metrics": None,
            "errors": page_errors,
        }

    time.sleep(2.5)
    metrics = poll_ui_metrics(page, timeout_sec=15.0)
    logger.log(f"PROFILE_{profile_name.upper()}_RAW_METRICS", metrics)
    ctx.close()

    return {
        "canvas_found": True,
        "metrics": metrics,
        "errors": page_errors,
    }


def compute_derived_metrics(metrics: dict, css_w: float) -> dict:
    if not metrics:
        return {}
    factor = float(metrics.get("content_scale_factor", 1.0))
    base_font = float(metrics.get("base_font_px", 16.0))
    base_w = 1280.0
    css_per_logic = factor * (css_w / base_w)

    font_css_px = float(metrics.get("font_css_px", base_font * css_per_logic))
    touch_css_px = float(metrics.get("touch_css_px", 48.0 * css_per_logic))

    res = dict(metrics)
    res["computed_font_css_px"] = font_css_px
    res["computed_touch_css_px"] = touch_css_px
    return res


def run_ui_scale_suite(target_url: str, out_path: str, timeout_sec: int = 40) -> int:
    logger = DriverLogger(out_path)
    logger.log("START_UI_SCALE_TEST", f"url={target_url}")

    checks = {}

    def record_check(name: str, passed: bool, detail: any) -> None:
        checks[name] = passed
        status = "PASS" if passed else "FAIL"
        logger.log(f"{status} {name}", detail)

    try:
        with sync_playwright() as p:
            browser = p.chromium.launch()

            # -------------------------------------------------------------
            # Profile 1: Pixel 7 Portrait (412x915, dpr=2.625, mobile=True)
            # -------------------------------------------------------------
            safe_print("Testing Profile 1: Pixel 7 Portrait (412x915, dpr=2.625, mobile=True)")
            p7_opts = {
                "viewport": {"width": 412, "height": 915},
                "device_scale_factor": 2.625,
                "is_mobile": True,
                "has_touch": True,
                "user_agent": (
                    "Mozilla/5.0 (Linux; Android 14; Pixel 7) AppleWebKit/537.36 "
                    "(KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36"
                ),
            }
            p7_res = run_profile_test(browser, "pixel7", target_url, p7_opts, logger, timeout_sec)

            record_check("p7_canvas_loaded", p7_res["canvas_found"], "Canvas found")
            p7_metrics = p7_res["metrics"]
            p7_present = p7_metrics is not None and isinstance(p7_metrics, dict)
            record_check("p7_metrics_present", p7_present, p7_metrics)

            if p7_present:
                derived = compute_derived_metrics(p7_metrics, 412.0)
                font_css = derived.get("computed_font_css_px", 0.0)
                touch_css = derived.get("computed_touch_css_px", 0.0)
                factor = derived.get("content_scale_factor", 1.0)

                record_check(
                    "p7_font_css_px_in_range",
                    17.0 <= font_css <= 19.0,
                    {"font_css_px": font_css, "expected": "[17.0, 19.0]"}
                )
                record_check(
                    "p7_touch_css_px_min",
                    touch_css >= 48.0,
                    {"touch_css_px": touch_css, "expected": ">= 48.0"}
                )
                record_check(
                    "p7_scale_factor_active",
                    factor > 1.5,
                    {"content_scale_factor": factor, "expected": "> 1.5 (nominal ~3.49)"}
                )
            else:
                record_check("p7_font_css_px_in_range", False, "Missing window.__uiMetrics")
                record_check("p7_touch_css_px_min", False, "Missing window.__uiMetrics")
                record_check("p7_scale_factor_active", False, "Missing window.__uiMetrics")

            # -------------------------------------------------------------
            # Profile 2: Pixel 7 Landscape (915x412, dpr=2.625, mobile=True)
            # Gated by is_touchscreen_available() even when css_w > css_h
            # -------------------------------------------------------------
            safe_print("Testing Profile 2: Pixel 7 Landscape (915x412, dpr=2.625, mobile=True)")
            p7_land_opts = {
                "viewport": {"width": 915, "height": 412},
                "device_scale_factor": 2.625,
                "is_mobile": True,
                "has_touch": True,
                "user_agent": (
                    "Mozilla/5.0 (Linux; Android 14; Pixel 7) AppleWebKit/537.36 "
                    "(KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36"
                ),
            }
            p7_land_res = run_profile_test(browser, "pixel7_landscape", target_url, p7_land_opts, logger, timeout_sec)

            record_check("p7_land_canvas_loaded", p7_land_res["canvas_found"], "Canvas found")
            p7_land_metrics = p7_land_res["metrics"]
            p7_land_present = p7_land_metrics is not None and isinstance(p7_land_metrics, dict)
            record_check("p7_land_metrics_present", p7_land_present, p7_land_metrics)

            if p7_land_present:
                derived_land = compute_derived_metrics(p7_land_metrics, 915.0)
                land_factor = derived_land.get("content_scale_factor", 1.0)
                record_check(
                    "p7_land_factor_scaled",
                    land_factor > 1.2,
                    {"content_scale_factor": land_factor, "expected": "> 1.2 (nominal ~1.57)"}
                )
            else:
                record_check("p7_land_factor_scaled", False, "Missing window.__uiMetrics")

            # -------------------------------------------------------------
            # Profile 3: Desktop (1280x720, dpr=1.0, mobile=False)
            # -------------------------------------------------------------
            safe_print("Testing Profile 3: Desktop (1280x720, dpr=1.0, mobile=False)")
            desk_opts = {
                "viewport": {"width": 1280, "height": 720},
                "device_scale_factor": 1.0,
                "is_mobile": False,
                "has_touch": False,
            }
            desk_res = run_profile_test(browser, "desktop", target_url, desk_opts, logger, timeout_sec)

            record_check("desk_canvas_loaded", desk_res["canvas_found"], "Canvas found")
            desk_metrics = desk_res["metrics"]
            desk_present = desk_metrics is not None and isinstance(desk_metrics, dict)
            record_check("desk_metrics_present", desk_present, desk_metrics)

            if desk_present:
                derived = compute_derived_metrics(desk_metrics, 1280.0)
                desk_factor = derived.get("content_scale_factor", 0.0)
                desk_font = derived.get("computed_font_css_px", 0.0)

                record_check(
                    "desk_factor_is_one",
                    abs(desk_factor - 1.0) < 0.01,
                    {"content_scale_factor": desk_factor, "expected": 1.0}
                )
                record_check(
                    "desk_font_css_px_unchanged",
                    abs(desk_font - 16.0) < 0.5,
                    {"font_css_px": desk_font, "expected": 16.0}
                )
            else:
                record_check("desk_factor_is_one", False, "Missing window.__uiMetrics")
                record_check("desk_font_css_px_unchanged", False, "Missing window.__uiMetrics")

            browser.close()

    except Exception as e:
        logger.log("EXCEPTION", str(e))
        logger.close()
        safe_print(f"Driver execution failed with exception: {e}")
        return 1

    logger.close()

    all_checks = [
        "p7_canvas_loaded", "p7_metrics_present", "p7_font_css_px_in_range",
        "p7_touch_css_px_min", "p7_scale_factor_active",
        "p7_land_canvas_loaded", "p7_land_metrics_present", "p7_land_factor_scaled",
        "desk_canvas_loaded", "desk_metrics_present", "desk_factor_is_one",
        "desk_font_css_px_unchanged",
    ]

    pass_count = sum(1 for k in all_checks if checks.get(k))
    total_checks = len(all_checks)

    safe_print(f"RESULTS: {pass_count}/{total_checks} assertions passed")
    for k in all_checks:
        safe_print(f"  {k}: {'PASS' if checks.get(k) else 'FAIL'}")

    all_passed = (pass_count == total_checks)
    if all_passed:
        safe_print("VERDICT PASS: All UI scale checks passed across Pixel 7 (portrait & landscape) and Desktop profiles.")
        return 0
    else:
        failed = [k for k in all_checks if not checks.get(k)]
        safe_print(f"VERDICT FAIL: UI scale checks failed: {failed}")
        return 1


def main() -> None:
    parser = argparse.ArgumentParser(description="Godot UI Scale Playwright QA driver")
    parser.add_argument("--url", default=None, help="Target URL to test (overrides auto local server / prod)")
    parser.add_argument("--port", type=int, default=0, help="Port for auto local server (default auto free port)")
    parser.add_argument("--out", default=DEFAULT_OUT, help="Path for output log file")
    parser.add_argument("--timeout", type=int, default=40, help="Timeout in seconds")
    args = parser.parse_args()

    server = None
    target_url = args.url

    if not target_url:
        if os.path.exists(os.path.join(DEFAULT_BUILD_DIR, "index.html")):
            server = BackgroundServer(DEFAULT_BUILD_DIR, port=args.port)
            server.start()
            safe_print(f"Serving local build on http://127.0.0.1:{server.port}/index.html")
            target_url = f"http://127.0.0.1:{server.port}/index.html"
        else:
            safe_print(f"No local web build found at {DEFAULT_BUILD_DIR}. Using production URL: {PROD_URL}")
            target_url = PROD_URL

    try:
        code = run_ui_scale_suite(target_url, args.out, args.timeout)
    finally:
        if server:
            server.stop()

    sys.exit(code)


if __name__ == "__main__":
    main()
