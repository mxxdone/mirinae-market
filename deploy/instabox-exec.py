"""Run the pinned deployment script with the InstaBox command API."""
import json
import os
from pathlib import Path
import re
import sys
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen


def main():
    machine = os.getenv("INSTABOX_MACHINE_ID", "")
    key = os.getenv("INSTABOX_API_KEY", "")
    sha = os.getenv("MIRINAE_DEPLOY_SHA", "")
    if not re.fullmatch(r"m_[A-Za-z0-9]+", machine) or not key:
        sys.exit("Set web-demo's INSTABOX_MACHINE_ID variable and INSTABOX_API_KEY secret.")
    if not re.fullmatch(r"[a-f0-9]{40}", sha):
        sys.exit("Missing or invalid GitHub commit SHA.")
    script = Path(__file__).with_name("release.sh").read_text(encoding="utf-8")
    payload = json.dumps({
        # Keep script source separate from stdin: a child process can consume stdin.
        "argv": ["bash", "-c", script, "mirinae-release", sha],
        "timeoutSeconds": 600,
        "noHistory": True,
    }).encode("utf-8")
    request = Request(
        f"https://api.instabox.sh/v1/machines/{machine}/exec",
        data=payload,
        headers={"X-API-Key": key, "Content-Type": "application/json"},
    )
    try:
        with urlopen(request, timeout=635) as response:
            result = json.load(response)
    except HTTPError as error:
        sys.exit(f"InstaBox exec rejected the request (HTTP {error.code}). No automatic retry.")
    except (URLError, TimeoutError, ValueError):
        sys.exit("InstaBox exec outcome unknown. Inspect web-demo before another deploy.")
    if result.get("exitCode") != 0 or result.get("timedOut") or result.get("signal"):
        # Only emit the script's fixed phase markers, never Docker output or app secrets.
        phases = [line for line in str(result.get("stdout", "")).splitlines()
                  if re.fullmatch(r"MIRINAE_(BUILD|ACTIVATE|ROLLBACK|ROLLBACK_OK|ROLLBACK_FAILED)", line)]
        for phase in phases:
            print(phase)
        sys.exit("Deploy failed. If rollback did not finish, inspect web-demo before retrying.")
    if "MIRINAE_HEALTH_OK" not in str(result.get("stdout", "")).splitlines():
        sys.exit("Deployment did not report verified health.")
    print(f"Internal web-demo healthy: {sha}")


if __name__ == "__main__":
    main()
