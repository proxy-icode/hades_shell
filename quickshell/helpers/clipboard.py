"""Return provider status without exposing clipboard bytes in errors or argv."""
import os
import signal
import shutil
import subprocess
import sys


def list_previews():
    # Only forward the first 40 records. Closing the pipe early can give
    # cliphist SIGPIPE, which is expected when the preview limit was reached.
    with os.fdopen(os.memfd_create("cliphist-errors"), "w+b") as errors:
        with subprocess.Popen(["cliphist", "list"], stdout=subprocess.PIPE, stderr=errors) as proc:
            try:
                result = subprocess.run(["head", "-n", "40"], stdin=proc.stdout,
                                        stdout=subprocess.PIPE, timeout=6)
                proc.stdout.close()
                code = proc.wait(timeout=1)
            finally:
                if proc.poll() is None:
                    proc.kill()
            if result.returncode:
                return 12
            if code and not (code == -signal.SIGPIPE and result.stdout.count(b"\n") == 40):
                errors.seek(0)
                return 0 if b"please store something first" in errors.read() else 12
            sys.stdout.buffer.write(result.stdout)
            return 0


def main(args):
    if os.environ.get("HADES_CLIPBOARD_HISTORY") == "0":
        return 10
    if not shutil.which("cliphist"):
        return 11
    if args == ["wipe", "confirmed"]:
        result = subprocess.run(["cliphist", "wipe"], capture_output=True, timeout=5)
        if result.returncode:
            return 16
        args = ["list"]
    elif len(args) == 2 and args[0] == "delete" and args[1].isascii() and args[1].isdigit():
        result = subprocess.run(["cliphist", "delete"], input=(args[1] + "\n").encode(),
                                capture_output=True, timeout=5)
        if result.returncode:
            return 16
        args = ["list"]
    if args == ["list"]:
        return list_previews()
    if len(args) != 2 or args[0] != "copy" or not args[1].isdigit():
        return 13
    if not shutil.which("wl-copy"):
        return 14
    # Decode completely before taking clipboard ownership. Keep binary data in RAM.
    with os.fdopen(os.memfd_create("hades-clipboard"), "w+b") as data:
        result = subprocess.run(["cliphist", "decode", args[1]], stdout=data,
                                stderr=subprocess.DEVNULL, timeout=5)
        if result.returncode or not data.tell():
            return 13
        data.seek(0)
        result = subprocess.run(["wl-copy"], stdin=data, stdout=subprocess.DEVNULL,
                                stderr=subprocess.DEVNULL, timeout=2)
        return 14 if result.returncode else 0


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv[1:]))
    except subprocess.TimeoutExpired:
        sys.exit(15)
    except OSError:
        sys.exit(12)
