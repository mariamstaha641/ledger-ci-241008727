#!/usr/bin/env bash

target_dir="${1:-batches}"
maintainer_id="241008727"
high_value_limit=850

if [[ ! -d "$target_dir" ]]; then
    echo "ERROR: Directory not found: $target_dir" >&2
    exit 1
fi

shopt -s nullglob
csv_files=("$target_dir"/*.csv)

if (( ${#csv_files[@]} == 0 )); then
    echo "ERROR: No CSV files found in $target_dir" >&2
    exit 1
fi

total_tx=0
approved_volume=0
total_issues=0
high_value_tx=0

declare -A cat_tx
declare -A cat_approved
declare -A cat_issues

for filepath in "${csv_files[@]}"; do
    while IFS=, read -r tx_id category status amount; do

        (( total_tx += 1 ))

        (( cat_tx["$category"] += 1 ))

        if [[ "$status" == "APPROVED" ]]; then
            (( approved_volume += amount ))
            (( cat_approved["$category"] += amount ))
        fi

        if [[ "$status" == "FLAGGED" || "$status" == "DECLINED" ]]; then
            (( total_issues += 1 ))
            (( cat_issues["$category"] += 1 ))
        fi

        if (( amount > high_value_limit )); then
            (( high_value_tx += 1 ))
        fi

    done < "$filepath"
done

echo "# Payment Ledger Audit Report"
echo "-Maintainer ID: $maintainer_id"
echo "-Total Transactions: $total_tx"
echo "-Approved Volume: \$$approved_volume"
echo "-Flagged or Declined: $total_issues"
echo "-High-Value Transactions (>$high_value_limit): $high_value_tx"
echo
echo "## Breakdown by Category"

while IFS= read -r category; do
    tx_count=${cat_tx["$category"]:-0}
    approved_amount=${cat_approved["$category"]:-0}
    issue_count=${cat_issues["$category"]:-0}

    if (( issue_count > 0 )); then
        label="REVIEW"
    else
        label="CLEAR"
    fi

    echo "-$category: $tx_count transactions (\$$approved_amount approved, $issue_count issues) [$label]"

done < <(printf '%s\n' "${!cat_tx[@]}" | sort)
