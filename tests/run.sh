#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
for file in igirr.sh lib/*.sh tests/*.sh; do bash -n "$file"; done
for suite in auth catalog dat download settings session progress browser menu filters install; do bash "tests/$suite.sh"; done
