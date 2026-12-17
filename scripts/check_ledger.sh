#!/usr/bin/env bash

failures=0

report_result() {
    if [[ "$1" == "0" ]]; then
        echo "[PASS] $2"
    else
        echo "[FAIL] $2"
        (( failures += 1 ))
    fi
}

check_structure() {
    local failed=0

    for dir in batches scripts tests/sample_batches; do
        if [[ ! -d "$dir" ]]; then
            echo "Missing directory: $dir"
            failed=1
        fi
    done

    if [[ ! -f tests/expected_output.txt ]]; then
        echo "Missing file: tests/expected_output.txt"
        failed=1
    fi

    report_result "$failed" "Project structure"
}

check_scripts() {
    local failed=0
    local found=0

    shopt -s nullglob
    local files=(scripts/*.sh)

    for file in "${files[@]}"; do
        found=1

        if [[ ! -x "$file" ]]; then
            echo "Not executable: $file"
            failed=1
        fi

        first_line=$(head -n 1 "$file")

        if [[ "$first_line" != "#!/usr/bin/env bash" && "$first_line" != "#!/bin/bash" ]]; then
            echo "Invalid Bash shebang: $file"
            failed=1
        fi

        if ! bash -n "$file"; then
            echo "Bash syntax error: $file"
            failed=1
        fi
    done

    if [[ "$found" == "0" ]]; then
        echo "No shell scripts found in scripts/"
        failed=1
    fi

    report_result "$failed" "Shell scripts"
}

check_secrets() {
    local failed=0

    if grep -rnE --exclude="check_ledger.sh" \
        'CARD_NUMBER=|CVV=|SECRET_KEY=' batches/ scripts/; then
        echo "Potential secret detected."
        failed=1
    fi

    report_result "$failed" "Secret scan"
}

check_batches() {
    local failed=0
    local found=0

    shopt -s nullglob
    local files=(batches/*.csv)

    for file in "${files[@]}"; do
        found=1

        if [[ ! -s "$file" ]]; then
            echo "Empty CSV file: $file"
            failed=1
            continue
        fi

        line_number=0

        while IFS=, read -r tx_id category status amount extra || [[ -n "$tx_id$category$status$amount$extra" ]]; do
            (( line_number += 1 ))

            if [[ -z "$tx_id" || -z "$category" || -z "$status" || -z "$amount" || -n "$extra" ]]; then
                echo "Invalid number of fields or empty field: $file line $line_number"
                failed=1
                continue
            fi

            if [[ ! "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]]; then
                echo "Invalid status: $file line $line_number"
                failed=1
            fi

            if [[ ! "$amount" =~ ^[0-9]+$ ]]; then
                echo "Invalid amount: $file line $line_number"
                failed=1
            fi

        done < "$file"
    done

    if [[ "$found" == "0" ]]; then
        echo "No CSV files found in batches/"
        failed=1
    fi

    report_result "$failed" "CSV batch validation"
}

check_functional_test() {
    local failed=0

    if ! diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt; then
        failed=1
    fi

    report_result "$failed" "Functional test"
}

echo "Starting Payment Ledger checks..."
echo

check_structure
check_scripts
check_secrets
check_batches
check_functional_test

echo

if (( failures == 0 )); then
    echo "RESULT: ALL CHECKS PASSED!"
    exit 0
else
    echo "RESULT: $failures CHECK(S) FAILED!"
    exit 1
fi
