#!/usr/bin/env python3
# checks if an app is up or down using the http status code
# usage: python app_health_checker.py <url> [<url> ...] [--timeout 5] [--watch 30] [--log file]

import argparse
import time
import urllib.error
import urllib.request
from datetime import datetime


def check(url, timeout):
    start = time.monotonic()
    req = urllib.request.Request(url, headers={"User-Agent": "health-checker"})
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            code = r.status
    except urllib.error.HTTPError as e:
        code = e.code
    except urllib.error.URLError as e:
        return False, f"no response ({e.reason})"
    except TimeoutError:
        return False, "timed out"
    except Exception as e:
        return False, f"error ({e})"

    ms = int((time.monotonic() - start) * 1000)
    return 200 <= code < 400, f"HTTP {code} in {ms} ms"


def run(urls, timeout, log_file):
    all_up = True
    for url in urls:
        up, info = check(url, timeout)
        all_up = all_up and up
        line = f"[{datetime.now():%Y-%m-%d %H:%M:%S}] {'UP  ' if up else 'DOWN'} {url} - {info}"
        print(line)
        if log_file:
            with open(log_file, "a") as f:
                f.write(line + "\n")
    return all_up


def main():
    p = argparse.ArgumentParser()
    p.add_argument("urls", nargs="+")
    p.add_argument("--timeout", type=float, default=5)
    p.add_argument("--watch", type=int)
    p.add_argument("--log")
    args = p.parse_args()

    if args.watch:
        while True:
            run(args.urls, args.timeout, args.log)
            time.sleep(args.watch)

    # exit 1 if anything is down, so it can be used in cron or ci
    return 0 if run(args.urls, args.timeout, args.log) else 1


if __name__ == "__main__":
    raise SystemExit(main())
