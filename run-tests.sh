#!/bin/sh
# Runs fmt, lint and tests for the Tavern Board realm.
# Requires the Gno v1.8.0 toolchain on PATH and GNOROOT pointing at a
# Gno source checkout (see README.md "Local testing").
set -e
cd "$(dirname "$0")"
command -v gno >/dev/null 2>&1 || { echo "gno not found on PATH; install it first (see README.md)"; exit 1; }
[ -n "$GNOROOT" ] || { echo "GNOROOT is not set; point it at a Gno source checkout (see README.md)"; exit 1; }
gno fmt ./...
gno lint ./...
gno test ./...
