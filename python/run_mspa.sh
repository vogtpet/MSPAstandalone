#!/usr/bin/env bash
# Run MSPA, creating/repairing the project's Python environment if needed.
# Usage: ./run_mspa.sh -i input.tif -o output.tif
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
requirements="$here/requirements.txt"

# The bundled workqueue layer is always available and avoids TBB-discovery
# warnings. Override with MSPA_NUMBA_LAYER=tbb or omp.
if [ -z "${NUMBA_THREADING_LAYER:-}" ]; then
    export NUMBA_THREADING_LAYER="${MSPA_NUMBA_LAYER:-workqueue}"
fi

deps_ok() {
    "$1" -c 'import numpy, scipy, PIL' >/dev/null 2>&1
}

supported_python() {
    "$1" -c 'import sys, platform
v = sys.version_info[:2]
ok = (3, 10) <= v <= (3, 15)
# Numba 0.68 has no 3.15 wheel for native Windows ARM64.
if v == (3, 15) and sys.platform == "win32" and platform.machine() == "ARM64":
    ok = False
# Numba has no free-threaded wheels for the MSPA-supported combinations.
if hasattr(sys, "_is_gil_enabled") and not sys._is_gil_enabled():
    ok = False
raise SystemExit(0 if ok else 1)' >/dev/null 2>&1
}

ensure_pip() {
    if "$1" -m pip --version >/dev/null 2>&1; then
        return 0
    fi
    echo "pip is missing from $1; bootstrapping it ..." >&2
    "$1" -m ensurepip --upgrade >&2 2>/dev/null || "$1" -m ensurepip >&2 2>/dev/null || true
    "$1" -m pip --version >/dev/null 2>&1
}

install_deps() {
    if ! ensure_pip "$1"; then
        echo "ERROR: this Python environment has no pip:" >&2
        echo "       $1" >&2
        echo "On Ubuntu/Debian install the matching venv package, for example:" >&2
        echo "  sudo apt install python3.14-venv python3-pip" >&2
        echo "Then remove .venv and rerun this script to recreate it." >&2
        return 1
    fi
    echo "Installing MSPA Python requirements into $1 ..." >&2
    "$1" -m pip install --upgrade pip >&2
    if ! "$1" -m pip install -r "$requirements" >&2; then
        echo "WARNING: the full install failed; installing the core packages only." >&2
        "$1" -m pip install numpy scipy Pillow >&2
    fi
    if ! "$1" -c 'import numba' >/dev/null 2>&1; then
        echo "WARNING: numba is not available for this interpreter." >&2
        echo "         MSPA will run correctly but much more slowly in pure Python." >&2
        echo "         Use Python 3.12/3.13 for the fastest setup." >&2
    fi
}

numba_present() {
    "$1" -c 'import importlib.util, sys; sys.exit(0 if importlib.util.find_spec("numba") else 1)' >/dev/null 2>&1
}

run_with() {
    if ! numba_present "$1"; then
        echo "WARNING: running without numba; MSPA will be much slower." >&2
    fi
    exec "$1" "$here/run_mspa.py" "${@:2}"
}

# Explicit interpreter override.
if [ -n "${MSPA_PYTHON:-}" ]; then
    if [ ! -x "$MSPA_PYTHON" ]; then
        echo "ERROR: MSPA_PYTHON is not executable: $MSPA_PYTHON" >&2
        exit 2
    fi
    if ! deps_ok "$MSPA_PYTHON"; then
        echo "MSPA_PYTHON has no MSPA Python packages:" >&2
        echo "       $MSPA_PYTHON" >&2
        echo "Creating $here/.venv from it ..." >&2
        if ! "$MSPA_PYTHON" -m venv "$here/.venv"; then
            echo "ERROR: could not create a virtual environment from MSPA_PYTHON." >&2
            echo "Unset MSPA_PYTHON to use normal Python discovery: unset MSPA_PYTHON" >&2
            exit 2
        fi
        venv_python="$here/.venv/bin/python"
        if [ ! -x "$venv_python" ]; then
            venv_python="$here/.venv/Scripts/python.exe"
        fi
        if ! install_deps "$venv_python"; then
            exit 2
        fi
        if deps_ok "$venv_python"; then
            run_with "$venv_python" "$@"
        fi
        echo "ERROR: dependency installation did not complete." >&2
        exit 2
    fi
    run_with "$MSPA_PYTHON" "$@"
fi

# Existing project environments: reuse, or install missing requirements.
for candidate in \
    "$here/.venv/bin/python" \
    "$here/venv/bin/python" \
    "$here/.venv/Scripts/python.exe" \
    "$here/venv/Scripts/python.exe"
do
    if [ -x "$candidate" ]; then
        if deps_ok "$candidate"; then
            run_with "$candidate" "$@"
        fi
        if supported_python "$candidate"; then
            install_deps "$candidate"
            if deps_ok "$candidate"; then
                run_with "$candidate" "$@"
            fi
        fi
        echo "ERROR: the existing environment is not usable:" >&2
        echo "       $candidate" >&2
        echo "Remove it and rerun this script to recreate it automatically." >&2
        exit 2
    fi
done

# A parent-level venv may have been created by an older layout.
for candidate in "$here/../.venv/bin/python"; do
    if [ -x "$candidate" ] && deps_ok "$candidate"; then
        run_with "$candidate" "$@"
    fi
done

# Fresh setup: pick a Python version supported by Numba.
python_bin=""
for candidate in python3.13 python3.12 python3.14 python3.15 python3.11 python3.10 python3; do
    if command -v "$candidate" >/dev/null 2>&1 && supported_python "$candidate"; then
        python_bin="$(command -v "$candidate")"
        break
    fi
done
if [ -z "$python_bin" ]; then
    echo "ERROR: no usable Python 3.10-3.15 interpreter found." >&2
    echo "On Ubuntu/Fedora install a supported interpreter, for example:" >&2
    echo "  sudo apt install python3.13-venv     # Ubuntu/Debian" >&2
    echo "  sudo dnf install python3.13          # Fedora" >&2
    exit 2
fi

echo "No usable Python environment found. Creating $here/.venv with $python_bin ..." >&2
if ! "$python_bin" -m venv "$here/.venv"; then
    echo "ERROR: could not create the virtual environment." >&2
    echo "On Ubuntu you may need: sudo apt install python3-venv" >&2
    echo "or the version-specific package, e.g. sudo apt install python3.14-venv" >&2
    echo "On Fedora, an older side-by-side Python is enough: python3.13 or python3.14" >&2
    echo "Use the standard GIL-enabled build; free-threaded 3.14t/3.15t is not supported by Numba here." >&2
    exit 2
fi

venv_python="$here/.venv/bin/python"
if [ ! -x "$venv_python" ]; then
    venv_python="$here/.venv/Scripts/python.exe"
fi
install_deps "$venv_python"
if ! deps_ok "$venv_python"; then
    echo "ERROR: dependency installation did not complete." >&2
    exit 2
fi
run_with "$venv_python" "$@"
