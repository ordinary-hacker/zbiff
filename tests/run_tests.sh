#!/usr/bin/env bash
# Runs some tests for the tool automatically

set -euo pipefail

program_path="zig-out/bin/zbiff"
test_files_one=(
    "binary1-1.bin"
    "same-1.txt"
    "text1-1.txt"
)
test_files_two=(
    "binary1-2.bin"
    "same-2.txt"
    "text1-2.txt"
)

show_running() {
    echo "[INFO] Running: $1"
}

if ! command -v zig >/dev/null 2>&1; then
    echo "[ERR] Zig isn't installed!"
    exit 1
fi

if [[ ! -f "$program_path" ]]; then
    echo "[INFO] Building tool..."
else
    echo "[INFO] Re-building to ensure latest version is used for tests..."
fi

show_running "zig build"
if ! zig build; then
    echo "[ERR] Build failed!"
    exit 1
fi

echo "[+] Project built!"
echo "[INFO] Running tests..."

for ((i=0; i<${#test_files_one[@]}; i++)); do
    file1="tests/${test_files_one[$i]}"
    file2="tests/${test_files_two[$i]}"
    show_running "$program_path $file1 $file2"
    "$program_path" "$file1" "$file2"
done
