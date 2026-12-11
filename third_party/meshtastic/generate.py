#!/usr/bin/env python3
"""Regenerate Dart bindings from the checked-in, unmodified protocol sources."""

import argparse
from pathlib import Path
import shutil
import subprocess


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--protoc", default="protoc")
    parser.add_argument("--plugin", default="protoc-gen-dart")
    args = parser.parse_args()
    root = Path(__file__).resolve().parent
    output = root.parents[1] / "lib" / "generated"
    output.mkdir(parents=True, exist_ok=True)
    sources = sorted(root.glob("meshtastic/*.proto"))
    subprocess.run(
        [args.protoc, "-I" + str(root),
         "--plugin=protoc-gen-dart=" + (shutil.which(args.plugin) or args.plugin),
         "--dart_out=" + str(output),
         *[str(path.relative_to(root)) for path in sources]],
        cwd=root,
        check=True,
    )


if __name__ == "__main__":
    main()
