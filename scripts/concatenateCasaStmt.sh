#!/bin/bash
set -uo pipefail

# this function returns the current timestamp
timestamp() {
    date +"%Y-%m-%d %H:%M:%S"
}

calc_pct() {
    local done="$1"
    local total="$2"
    if [ "$total" -le 0 ]; then
        echo "100.0"
    else
        awk -v d="$done" -v t="$total" 'BEGIN { p = (d * 100.0) / t; if (p > 100.0) p = 100.0; printf "%.1f", p }'
    fi
}

echo "Info: Batch script started at: $(timestamp) for ${3:-}"

# check if this sh was called with the correct number of parameters
if [ "$#" -ne 3 ]; then
    echo "Error: Usage: $0 <directory> <n> <LOCAL/FOREIGN>"
    exit 1
fi

# take the parameters
directory=$1
n=$2
category=$3
batch_count_casa=0
batch_count_term=0

# check if the directory exists
if [ ! -d "$directory" ]; then
    echo "Error: Directory $directory does not exist."
    exit 1
fi

# the option to prevent empty patterns is activated
shopt -s nullglob

formatted_date=$(date +"%Y%m%d%H%M%S")

# Pre-scan directories to compute exact total input files and expected batch count
total_input_files=0
total_expected_batches=0
for subdir_raw in "$directory"/*/; do
    if [ ! -d "$subdir_raw" ]; then
        continue
    fi
    subdir="${subdir_raw%/}"
    subdir_name="$(basename "$subdir")"
    if [ "$subdir_name" = "Large_Xml_Statements" ]; then
        continue
    fi
    for prefix in term_batch casa_batch; do
        scan_files=("$subdir/${prefix}_${category}_"*.xml)
        scan_count=${#scan_files[@]}
        if [ "$scan_count" -gt 0 ]; then
            total_input_files=$((total_input_files + scan_count))
            batches_for_prefix=$(((scan_count + n - 1) / n))
            total_expected_batches=$((total_expected_batches + batches_for_prefix))
        fi
    done
done

processed_files=0
current_batch=0
echo "@@BOVASIG_PROGRESS|phase=CONCATENATION|event=PHASE_START|category=${category}|completed=0|total=${total_input_files}|totalBatches=${total_expected_batches}|percent=0.0|dir=${directory}"

# for each subdirectory in the main directory
for subdir_raw in "$directory"/*/; do
    if [ ! -d "$subdir_raw" ]; then
        continue
    fi
    subdir="${subdir_raw%/}"
    subdir_name="$(basename "$subdir")"

    # CREQ-541: Large statements remain unbatched
    if [ "$subdir_name" = "Large_Xml_Statements" ]; then
        echo "Info: Skipping $subdir_name directory per CREQ-541 at $(timestamp)"
        continue
    fi

    echo "Info: Processing directory: $subdir/ at $(timestamp)"

    for prefix in term_batch casa_batch; do
        xml_files=("$subdir/${prefix}_${category}_"*.xml)
        total_files=${#xml_files[@]}

        if [ "$total_files" -eq 0 ]; then
            echo "Info: No XML files found for category $category with prefix $prefix in $subdir/. Skipping..."
            continue
        fi

        idx=0
        while [ "$idx" -lt "$total_files" ]; do
            chunk=("${xml_files[@]:idx:n}")
            idx=$((idx + n))

            # Filter strictly to regular files
            regular_files=()
            for f in "${chunk[@]}"; do
                if [ -f "$f" ]; then
                    regular_files+=("$f")
                fi
            done
            chunk_len=${#regular_files[@]}
            if [ "$chunk_len" -eq 0 ]; then
                continue
            fi

            if [ "$prefix" = "term_batch" ]; then
                batch_count_term=$((batch_count_term + 1))
                batch_file="$subdir/${prefix^^}_${category}_${formatted_date}_FILE${batch_count_term}.xml"
            else
                batch_count_casa=$((batch_count_casa + 1))
                batch_file="$subdir/${prefix^^}_${category}_${formatted_date}_FILE${batch_count_casa}.xml"
            fi
            tmp_file="${batch_file}.tmp"
            batch_basename="$(basename "$batch_file")"
            current_batch=$((current_batch + 1))
            start_pct="$(calc_pct "$processed_files" "$total_input_files")"

            echo "Info: batch file name: $batch_file"
            echo "@@BOVASIG_PROGRESS|phase=CONCATENATION|event=BATCH_START|outputFile=${batch_basename}|dir=${subdir_name}|category=${category}|prefix=${prefix}|chunkSize=${chunk_len}|batchIndex=${current_batch}|totalBatches=${total_expected_batches}|completed=${processed_files}|total=${total_input_files}|percent=${start_pct}"

            {
                printf '%s\n' '<?xml version="1.0" encoding="UTF-8" standalone="no"?>'
                printf '%s\n' '<Statements>'
                # Single-pass awk equivalent of `sed '1d;2d;$d'` across all files in this chunk (avoids N sed forks)
                # Also streams per-file progress telemetry to stderr (captured by XmlBOV via redirectErrorStream)
                awk -v base_done="$processed_files" \
                    -v grand_total="$total_input_files" \
                    -v cat="$category" \
                    -v sdir="$subdir_name" \
                    -v target="$batch_basename" '
                    function basename_of(p,    s) {
                        s = p
                        sub(/^.*\//, "", s)
                        return s
                    }
                    function pct_of(d, t,    p) {
                        if (t <= 0) return "100.0"
                        p = (d * 100.0) / t
                        if (p > 100.0) p = 100.0
                        return sprintf("%.1f", p)
                    }
                    FNR == 1 {
                        if (prev_file != "") {
                            done_in_chunk++
                            cur_done = base_done + done_in_chunk
                            printf "@@BOVASIG_PROGRESS|phase=CONCATENATION|event=FILE_DONE|file=%s|target=%s|dir=%s|category=%s|completed=%d|total=%d|percent=%s\n", prev_file, target, sdir, cat, cur_done, grand_total, pct_of(cur_done, grand_total) > "/dev/stderr"
                        }
                        cur_file = basename_of(FILENAME)
                        cur_done = base_done + done_in_chunk
                        printf "@@BOVASIG_PROGRESS|phase=CONCATENATION|event=FILE_START|file=%s|target=%s|dir=%s|category=%s|completed=%d|total=%d|percent=%s\n", cur_file, target, sdir, cat, cur_done, grand_total, pct_of(cur_done, grand_total) > "/dev/stderr"
                        fflush("/dev/stderr")
                        prev_file = cur_file
                        has_prev = 0
                        next
                    }
                    FNR == 2 { next }
                    {
                        if (has_prev) print prev
                        prev = $0
                        has_prev = 1
                    }
                    END {
                        if (prev_file != "") {
                            done_in_chunk++
                            cur_done = base_done + done_in_chunk
                            printf "@@BOVASIG_PROGRESS|phase=CONCATENATION|event=FILE_DONE|file=%s|target=%s|dir=%s|category=%s|completed=%d|total=%d|percent=%s\n", prev_file, target, sdir, cat, cur_done, grand_total, pct_of(cur_done, grand_total) > "/dev/stderr"
                            fflush("/dev/stderr")
                        }
                    }
                ' "${regular_files[@]}"
                printf '%s\n' '</Statements>'
            } > "$tmp_file"

            processed_files=$((processed_files + chunk_len))
            end_pct="$(calc_pct "$processed_files" "$total_input_files")"

            if [ "$(wc -l < "$tmp_file")" -le 3 ]; then
                rm -f "$tmp_file"
                echo "Info: Deleted empty batch file: $batch_file"
                if [ "$prefix" = "term_batch" ]; then
                    batch_count_term=$((batch_count_term - 1))
                else
                    batch_count_casa=$((batch_count_casa - 1))
                fi
                echo "@@BOVASIG_PROGRESS|phase=CONCATENATION|event=BATCH_SKIPPED|outputFile=${batch_basename}|dir=${subdir_name}|category=${category}|prefix=${prefix}|filesInBatch=${chunk_len}|bytes=0|completed=${processed_files}|total=${total_input_files}|percent=${end_pct}"
            else
                mv -f "$tmp_file" "$batch_file"
                out_bytes=$(wc -c < "$batch_file" | tr -d ' ')
                echo "@@BOVASIG_PROGRESS|phase=CONCATENATION|event=BATCH_DONE|outputFile=${batch_basename}|dir=${subdir_name}|category=${category}|prefix=${prefix}|filesInBatch=${chunk_len}|bytes=${out_bytes}|completed=${processed_files}|total=${total_input_files}|percent=${end_pct}"
            fi
        done

        echo "Info: Batch processing complete for prefix $prefix in $subdir/ at $(timestamp)"
    done
done

echo "@@BOVASIG_PROGRESS|phase=CONCATENATION|event=PHASE_DONE|category=${category}|completed=${processed_files}|total=${total_input_files}|percent=100.0"
echo "Info: Number of CASA $category batch files: $((batch_count_casa))"
echo "Info: Number of TERM $category batch files: $((batch_count_term))"

echo "Info: Script for directory $directory and category $category ended at: $(timestamp)"
