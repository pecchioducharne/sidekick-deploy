#!/usr/bin/env python3
"""Render deploy/cloud/bootstrap/cloud-init.yaml with the Sidekick inputs.

Inputs come from flags or the environment (flags win). The result goes to stdout or --output.

    SIDEKICK_IMAGE=REGISTRY/NAME@sha256:... \
      python3 deploy/cloud/bootstrap/render.py --output user-data.yaml
"""

from __future__ import annotations

import argparse
import os
import re
import sys
from pathlib import Path

TEMPLATE = Path(__file__).with_name("cloud-init.yaml")
INPUTS = {
    "SIDEKICK_IMAGE": "",
    "SIDEKICK_REGISTRY_TOKEN": "",
    "SIDEKICK_REGISTRY_USER": "",
    "SIDEKICK_MODEL_PROFILE": "qwen-3-5-4b",
    "SIDEKICK_MODEL_RUNTIME": "auto",
    "SIDEKICK_PUBLIC_HOST": "",
    "SIDEKICK_ACME_EMAIL": "",
}
CHECKS = {
    "SIDEKICK_IMAGE": re.compile(r"[a-z0-9][a-z0-9._/:-]*@sha256:[a-f0-9]{64}"),
    "SIDEKICK_REGISTRY_TOKEN": re.compile(r"[A-Za-z0-9_.~+/=-]*"),
    "SIDEKICK_REGISTRY_USER": re.compile(r"[A-Za-z0-9_.@-]*"),
    "SIDEKICK_MODEL_PROFILE": re.compile(r"[a-z0-9][a-z0-9.-]*"),
    "SIDEKICK_MODEL_RUNTIME": re.compile(r"auto|vllm|llamacpp"),
    "SIDEKICK_PUBLIC_HOST": re.compile(r"(?:[a-z0-9](?:[a-z0-9.-]{0,251}[a-z0-9])?)?"),
    "SIDEKICK_ACME_EMAIL": re.compile(r"(?:[^@\s]+@[^@\s]+\.[^@\s]+)?"),
}


def render(values: dict) -> str:
    text = TEMPLATE.read_text()
    for key, default in INPUTS.items():
        value = values.get(key) or default
        if not CHECKS[key].fullmatch(value):
            raise ValueError(f"{key} has an invalid value")
        text = text.replace("${" + key + "}", value)
    if "${" in text:
        raise ValueError("The template has an unknown placeholder")
    return text


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    for key in INPUTS:
        parser.add_argument("--" + key.lower().removeprefix("sidekick_").replace("_", "-"), dest=key)
    parser.add_argument("--output", type=Path)
    args = parser.parse_args(argv)
    values = {key: getattr(args, key) or os.environ.get(key, "") for key in INPUTS}
    if not values["SIDEKICK_IMAGE"]:
        parser.error("SIDEKICK_IMAGE is required (registry/name@sha256:<digest>)")
    try:
        text = render(values)
    except ValueError as error:
        parser.error(str(error))
    if args.output:
        fd = os.open(args.output, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
        with os.fdopen(fd, "w") as handle:
            handle.write(text)
    else:
        sys.stdout.write(text)
    return 0


if __name__ == "__main__":
    sys.exit(main())
