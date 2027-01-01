"""Set panel brightness via brightnessctl or the active logind session."""
from pathlib import Path
import shutil
import subprocess
import sys


def target(request, current, maximum):
    if request in ("up", "down"):
        # Match the original brightnessctl -e4 -n2 perceptual steps.
        step = 0.05 if request == "up" else -0.05
        fraction = min(1, max(0, (current / maximum) ** 0.25 + step))
        return min(maximum, max(2, round(maximum * fraction ** 4)))
    return max(1, round(maximum * int(request) / 100))


def main(request):
    steps = {"up": "5%+", "down": "5%-"}
    if request not in steps and not (request.isdecimal() and 5 <= int(request) <= 100):
        raise SystemExit("Expected up, down or a percentage from 5 to 100")
    if shutil.which("brightnessctl"):
        args = ["-e4", "-n2", "set", steps[request]] if request in steps else ["set", request + "%"]
        if subprocess.run(["brightnessctl", "-c", "backlight", *args]).returncode == 0:
            return
    panels = sorted(Path("/sys/class/backlight").iterdir())
    if not panels:
        raise SystemExit("No backlight detected")
    panel = panels[0]
    value = target(request, int((panel / "brightness").read_text()),
                   int((panel / "max_brightness").read_text()))
    subprocess.run(["busctl", "--system", "call", "org.freedesktop.login1",
                    "/org/freedesktop/login1/session/auto", "org.freedesktop.login1.Session",
                    "SetBrightness", "ssu", "backlight", panel.name, str(value)], check=True)


if __name__ == "__main__":
    main(sys.argv[1])
