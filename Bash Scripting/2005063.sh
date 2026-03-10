#!/usr/bin/bash

input_file="$1"
line_number=0
cases=""

validate_input_file() {
    local line_count=$(wc -l < "$input_file")

    if [ "$line_count" -ne 11 ]; then
        echo "Error: Input file must contain exactly 11 lines."
        exit 1
    fi

    local index=0
    while IFS= read -r line; do
        line=$(echo "$line" | xargs)
        index=$((index + 1))

        case $index in
            1) [[ "$line" == "true" || "$line" == "false" ]] || { echo "Error: Line 1 must be 'true' or 'false'."; exit 1; } ;;
            2) [[ "$line" =~ ^(zip|tar|rar)( (zip|tar|rar))*$ ]] || { echo "Error: Line 2 must contain valid archive formats (zip, tar, rar)."; exit 1; } ;;
            3) [[ "$line" =~ ^(c|cpp|py|sh)( (c|cpp|py|sh))*$ ]] || { echo "Error: Line 3 must contain valid programming languages (c, cpp, py, sh)."; exit 1; } ;;
            4) [[ "$line" =~ ^[0-9]+$ ]] || { echo "Error: Line 4 must be a number representing total marks."; exit 1; } ;;
            5) [[ "$line" =~ ^[0-9]+$ ]] || { echo "Error: Line 5 must be a number representing the penalty for not matching."; exit 1; } ;;
            6) [[ -d "$line" ]] || { echo "Error: Line 6 must be a valid directory path."; exit 1; } ;;
            7) [[ "$line" =~ ^[0-9]{7}\ [0-9]{7}$ ]] || { echo "Error: Line 7 must contain two valid student ID numbers."; exit 1; } ;;
            8) [[ -f "$line" ]] || { echo "Error: Line 8 must be a valid file path for the expected output."; exit 1; } ;;
            9) [[ "$line" =~ ^[0-9]+$ ]] || { echo "Error: Line 9 must be a number representing the guideline penalty."; exit 1; } ;;
            10) [[ -f "$line" ]] || { echo "Error: Line 10 must be a valid file path for the plagiarism file."; exit 1; } ;;
            11) [[ "$line" =~ ^[0-9]+$ ]] || { echo "Error: Line 11 must be a number representing the plagiarism penalty."; exit 1; } ;;
        esac
    done < "$input_file"
}

validate_input_file

while IFS= read -r line; do
    line=$(echo "$line" | xargs)
    line_number=$((line_number + 1))

    case $line_number in
        1) use_archive="$line" ;;
        2) read -a allowedFornat <<< "$line" ;;
        3) read -a allowedLang <<< "$line" ;;
        4) totalMarks="$line" ;;
        5) penaltyOfNotMatching="$line" ;;
        6) workingDir="$line" ;;
        7) read -a sidRange <<< "$line" ;;
        8) exptdOut="$line" ;;
        9) guidelinePenalty="$line" ;;
        10) PlagiarismFileDir="$line" ;;
        11) plagiarismPenalty="$line" ;;
    esac

done < "$input_file"

extracted_directory="$workingDir/extracted"
archive_error_directory="$extracted_directory/archive_error"
language_error_directory="$extracted_directory/language_error"
outputs_directory="$extracted_directory/outputs"
checked_directory="$workingDir/checked"
issues_directory="$workingDir/issues"
mkdir -p "$extracted_directory" "$archive_error_directory" "$language_error_directory" "$outputs_directory" "$checked_directory" "$issues_directory"

if [ -d "$workingDir" ]; then
    echo "Contents of the working directory ($workingDir):"
    ls -l "$workingDir"

    for file in "$workingDir"/*; do
        filename=$(basename "$file")
        extension="${filename##*.}"

        if [[ -f "$file" ]]; then
            if [ "$use_archive" = true ]; then
                if [[ " ${allowedFornat[@]} " =~ " ${extension} " ]]; then
                    case "$extension" in
                        zip) unzip -q "$file" -d "$extracted_directory" ;;
                        rar)
                            if command -v unrar >/dev/null 2>&1; then
                                unrar x "$file" "$extracted_directory" >/dev/null
                            else
                                echo "Error: 'unrar' command not found."
                                exit 1
                            fi ;;
                        tar)
                            if [[ "$filename" == *.bz2 ]]; then
                                tar -xvjf "$file" -C "$extracted_directory"
                            elif [[ "$filename" == *.gz ]]; then
                                tar -xvzf "$file" -C "$extracted_directory"
                            else
                                tar -xvf "$file" -C "$extracted_directory"
                            fi ;;
                    esac
                elif [[ "$filename" =~ ^[0-9] ]]; then
                    cp "$file" "$issues_directory/"
                    if [[ "$cases" != *"${filename:0:7}"* ]]; then
                        cases+="${filename:0:7} issue_case_2"$'\n'
                    fi
                fi
            else
                mkdir -p "$extracted_directory/$filename"
                mv "$file" "$extracted_directory/$filename/"
            fi
        elif [[ -d "$file" && "$filename" =~ ^[0-9] ]]; then
            mkdir -p "$extracted_directory/$filename"
            cp -r "$file" "$extracted_directory/$filename/"
            fname=$(basename "$file")
            if [[ "$cases" != *"${fname:0:7}"* ]]; then
                cases+="${fname:0:7} issue_case_1"$'\n'
            fi
        fi
    done

    for dir in "$extracted_directory"/*; do
        if [[ -d "$dir" && "$(basename "$dir")" =~ ^[0-9] ]]; then
            folder_name=$(basename "$dir")

            if (( folder_name < sidRange[0] || folder_name > sidRange[1] )); then
                if [[ "$cases" != *"${folder_name:0:7}"* ]]; then
                    cases+="${folder_name:0:7} issue_case_5"$'\n'
                fi

                echo "Student ID $folder_name is out of range, moving to issues."
                mv "$dir" "$issues_directory/"
                continue
            fi

            has_valid_file=false
            found_executable=false
            first_exec_file=""

            for lang_ext in "${allowedLang[@]}"; do
                if ls "$dir"/*."$lang_ext" >/dev/null 2>&1; then
                    has_valid_file=true

                    if [[ -f "$dir/$folder_name.$lang_ext" ]]; then
                        found_executable=true
                    else
                        first_exec_file=$(ls "$dir"/*."$lang_ext" | head -n 1)
                    fi
                    break
                fi
            done

            if [ "$has_valid_file" = false ] || [ "$found_executable" = false ]; then
                echo "No valid executable found in folder $folder_name, copying to issues."
                cp -r "$dir" "$issues_directory/"
                if [ "$has_valid_file" ]; then
                    if [[ "$cases" != *"${folder_name:0:7}"* ]]; then
                        cases+="${folder_name:0:7} issue_case_3"$'\n'
                    fi

                else
                    if [[ "$cases" != *"${folder_name:0:7}"* ]]; then
                        cases+="${folder_name:0:7} issue_case_4"$'\n'
                    fi
                fi

            fi

            if [ "$has_valid_file" = true ]; then
                if [ "$found_executable" = false ] && [ -n "$first_exec_file" ]; then
                    echo "Renaming first executable ($first_exec_file) to $folder_name.$lang_ext"
                    mv "$first_exec_file" "$dir/$folder_name.$lang_ext"
                fi
                mv "$dir" "$checked_directory/"
            fi
        fi
    done

    for dir in "$checked_directory"/*; do
        if [[ -d "$dir" && "$(basename "$dir")" =~ ^[0-9] ]]; then
            folder_name=$(basename "$dir")
            for lang_ext in "${allowedLang[@]}"; do
                for exec_file in "$dir"/*."$lang_ext"; do
                    if [[ -f "$exec_file" ]]; then
                        chmod +x "$exec_file"
                        output_file="$outputs_directory/${folder_name}_out.txt"

                        if [[ "$lang_ext" == "c" || "$lang_ext" == "cpp" ]]; then
                            if [[ "$lang_ext" == "c" ]]; then
                                gcc "$exec_file" -o "$dir/${folder_name}.out"
                            elif [[ "$lang_ext" == "cpp" ]]; then
                                g++ "$exec_file" -o "$dir/${folder_name}.out"
                            fi

                            if [[ -f "$dir/${folder_name}.out" ]]; then
                                "$dir/${folder_name}.out" | sed '$ s/[[:blank:]]*$//' > "$output_file" 2>&1
                            fi
                        elif [[ "$lang_ext" == "py" ]]; then
                            python3 "$exec_file" | sed '$ s/[[:blank:]]*$//' > "$output_file" 2>&1
                        elif [[ "$lang_ext" == "sh" ]]; then
                            bash "$exec_file" | sed '$ s/[[:blank:]]*$//' > "$output_file" 2>&1
                        fi
                    fi
                done
            done
        fi
    done

    output_penalty_file="$extracted_directory/output_penalty"
    echo "Student_ID Penalty" > "$output_penalty_file"

    calculate_penalty() {
        local student_output="$1"
        local student_id="$2"
        local expected_output="$exptdOut"
        local penalty=0

        student_line_num=0
        while IFS= read -r expected_line && IFS= read -r student_line <&3; do
            student_line_num=$((student_line_num + 1))
            if [ "$expected_line" != "$student_line" ]; then
                penalty=$((penalty + penaltyOfNotMatching))
            fi
        done < "$expected_output" 3< "$student_output"

        extra_lines=$(($(wc -l < "$student_output") - $(wc -l < "$expected_output")))
        if [ "$extra_lines" -gt 0 ]; then
            penalty=$((penalty + extra_lines * penaltyOfNotMatching))
        fi

        echo "$student_id $penalty" >> "$output_penalty_file"
    }

    for output_file in "$outputs_directory"/*_out.txt; do
        filename=$(basename "$output_file")
        student_id="${filename%%_*}"

        calculate_penalty "$output_file" "$student_id"
    done


    marks_csv="$extracted_directory/marks.csv"
    echo "id,marks,marks_deducted,totalMarks,remarks" > "$marks_csv"

    processed_ids=()

    while IFS= read -r line; do
        student_id=$(echo "$line" | awk '{print $1}')
        marks_deducted=$(echo "$line" | awk '{print $2}')
        totalMarks_after_deduction=$((totalMarks - marks_deducted))

        if grep -q "^$student_id$" "$PlagiarismFileDir"; then
            remarks="plagiarism detected"
            marks_deducted=$plagiarismPenalty
            totalMarks_after_deduction=$((totalMarks - marks_deducted))
        else
            remarks="no issues"
        fi

        echo "$student_id,$totalMarks,$marks_deducted,$totalMarks_after_deduction,$remarks" >> "$marks_csv"
        processed_ids+=("$student_id")
    done < <(tail -n +2 "$output_penalty_file")

    for ((id = sidRange[0]; id <= sidRange[1]; id++)); do
        if [[ ! " ${processed_ids[@]} " =~ " ${id} " ]]; then
            echo "$id,$totalMarks,0,$totalMarks,no issues" >> "$marks_csv"
        fi
    done


else
    echo "Working directory $workingDir does not exist."
    exit 1
fi

marks_csv="$extracted_directory/marks.csv"
temp_csv="$extracted_directory/temp_marks.csv"

IFS=$'\n' read -r -d '' -a case_entries <<< "$cases"

declare -A issue_cases
for entry in "${case_entries[@]}"; do
    student_id=$(echo "$entry" | awk '{print $1}')
    issue_case=$(echo "$entry" | awk '{print $2}')
    issue_cases["$student_id"]="$issue_case"
done

{
    read -r header
    echo "$header"

    while IFS=, read -r id marks marks_deducted totalMarks remarks; do
        if [[ -n "${issue_cases[$id]}" ]]; then
            remarks="${issue_cases[$id]}"

            marks_deducted=$((marks_deducted + guidelinePenalty))
            totalMarks=$((totalMarks - guidelinePenalty))
        fi
        echo "$id,$marks,$marks_deducted,$totalMarks,$remarks"
    done
} < "$marks_csv" > "$temp_csv"

mv "$temp_csv" "$marks_csv"


echo $cases
