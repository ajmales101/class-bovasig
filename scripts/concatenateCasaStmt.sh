#!/bin/bash

# this function return the current timestamp
timestamp() {
    date +"%Y-%m-%d %H:%M:%S"
}

echo "Info: Batch script started at: $(timestamp) for $3"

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


# for each subdirectory in the main directory
for subdir in "$directory"/*/; do
    if [ -d "$subdir" ]; then
        echo "Info: Processing directory: $subdir at $(timestamp)"
        
        for prefix in term_batch casa_batch; do
            xml_files=("$subdir"${prefix}_${category}_*.xml)
            
            if [ ${#xml_files[@]} -eq 0 ]; then
                echo "Info: No XML files found for category $category with prefix $prefix in $subdir. Skipping..."
                continue
            fi
            
            file_count=0
            batch_file=""

            start_new_batch() {
				if [ "$prefix" = "term_batch" ]; then
					batch_count_term=$((batch_count_term + 1))
					batch_file="$subdir/${prefix^^}_${category}_${formatted_date}_FILE${batch_count_term}.xml"
				else 
					batch_count_casa=$((batch_count_casa + 1))
					batch_file="$subdir/${prefix^^}_${category}_${formatted_date}_FILE${batch_count_casa}.xml"
				fi
				echo "Info: batch file name: $batch_file"
                echo '<?xml version="1.0" encoding="UTF-8" standalone="no"?>' > "$batch_file"
                echo "<Statements>" >> "$batch_file"
            }

            start_new_batch
            for file in "${xml_files[@]}"; do # for each file in xml_files
                if [ -f "$file" ]; then # check if it is a normal file, not a directory
                    sed '1d;2d;$d' "$file" >> "$batch_file" # delete first, second and last line from file and appends the results to batch_file 
                    file_count=$((file_count + 1))
                    if [ "$file_count" -ge "$n" ]; then # if file_cont is n then close the current batch file, reset the file_cont and open a new batch file 
						echo "</Statements>" >> "$batch_file" 
                        file_count=0
						start_new_batch 
                    fi
                fi
            done
            if [ "$file_count" -gt 0 ]; then # if the file_count greater than 0 means the last batch file doesn't have </Statements> tag. Put it now
				echo "</Statements>" >> "$batch_file" 
            fi

			if [ $(wc -l < "$batch_file") -le 3 ]; then # check if the last file contains only 3 rows or less to delete the file
				rm "$batch_file"
				echo "Info: Deleted empty batch file: $batch_file"
				
				if [ "$prefix" = "term_batch" ]; then # if the last file is deleted, then need to update the variable batch_count
					batch_count_term=$((batch_count_term - 1))
				else
					batch_count_casa=$((batch_count_casa - 1))
				fi
			fi
            echo "Info: Batch processing complete for prefix $prefix in $subdir at $(timestamp)"
        done
    fi

done

echo "Info: Number of CASA $category batch files: $((batch_count_casa))" 
echo "Info: Number of TERM $category batch files: $((batch_count_term))"

echo "Info: Script for directory $directory and category $category ended at: $(timestamp)"
