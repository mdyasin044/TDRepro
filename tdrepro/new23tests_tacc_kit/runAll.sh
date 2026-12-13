# Run from $SCRATCH/flakesync (the folder that contains flakesync_artifacts_baseline_10k/)
python3 /path/to/kit/parse_error_to_get_uniq_failures.py extracted_failures.csv
python3 /path/to/kit/extract_uniq_failures.py extracted_failures.csv
python3 /path/to/kit/uniq_failures_per_dir.py extracted_failures.csv > l
