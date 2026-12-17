#!/bin/zsh

# Description: Shell script to run BITACORA automatically in multiple genomes
#
# Usage: bash run_batch_bitacora.sh -l batch_list.tsv -m runBITACORA_genome_mode.sh
# (or nohup ./run_batch_bitacora.sh -l batch_list.tsv -m runBITACORA_genome_mode.sh > log.out 2>&1 &)
#
# Input: user supplied .tsv list with Species and Genomes columns (-l) and BITACORA master
# script (-m) with corresponding parameters
#
# Output: BITACORA results for each species in separate folders
#
# Author: Lucas Rocha


# --- Default Variables ---
TSV_LIST=""
MASTER_SCRIPT=""
GENOMES_DIR="../genomas"
RENAME_FASTA=false

# --- Help Function ---
usage() {
    echo "Usage: $0 -l <tsv_list> -m <master_script> [-g <genomes_dir>] [-r]"
    echo "Options:"
    echo "  -l    TSV file containing 'Species' and 'Genomes' columns (Required)"
    echo "  -m    BITACORA master script to execute (Required)"
    echo "  -g    Directory containing the genome files (Default: ../genomas)"
    echo "  -r    Enable renaming of FASTA headers with the species prefix (Optional)"
    echo "  -h    Display this help message"
    exit 1
}

# --- Argument Parsing (Bash equivalent of argparse) ---
while getopts "l:m:g:rh" opt; do
    case ${opt} in
        l ) TSV_LIST=$OPTARG ;;
        m ) MASTER_SCRIPT=$OPTARG ;;
        g ) GENOMES_DIR=$OPTARG ;;
        r ) RENAME_FASTA=true ;;
        h ) usage ;;
        * ) usage ;;
    esac
done

# --- Validation ---
if [ -z "$TSV_LIST" ] || [ -z "$MASTER_SCRIPT" ]; then
    echo "Error: Missing required arguments."
    usage
fi

if [ ! -f "$TSV_LIST" ]; then
    echo "Error: TSV list '$TSV_LIST' not found."
    exit 1
fi

if [ ! -f "$MASTER_SCRIPT" ]; then
    echo "Error: Master script '$MASTER_SCRIPT' not found in the current directory."
    exit 1
fi

# --- Directory Setup ---
# BASEDIR is assumed to be one level above the current working directory (results folder)
BASEDIR=$(cd ../ && pwd)
RESULTS_DIR=$(pwd)

# Ensure GENOMES_DIR is an absolute path to avoid navigation issues inside the loop
if [[ "$GENOMES_DIR" = /* ]]; then
    ABS_GENOMES_DIR="$GENOMES_DIR"
else
    ABS_GENOMES_DIR="$(cd "$RESULTS_DIR/$GENOMES_DIR" 2>/dev/null && pwd)"
fi

echo "================================================================"
echo "Starting BITACORA batch processing"
echo "Input list: $TSV_LIST"
echo "Master script: $MASTER_SCRIPT"
echo "Genomes directory: $ABS_GENOMES_DIR"
echo "Rename FASTA headers: $RENAME_FASTA"
echo "================================================================"

# --- Main Loop ---
# Read the TSV file, skipping the header line (tail -n +2)
while IFS=$'\t' read -r SPECIES_NAME GENOME_FILE || [[ -n "$SPECIES_NAME" ]]; do

    # Ignore empty lines to prevent errors
    if [[ -z "$SPECIES_NAME" ]]; then continue; fi

    echo "----------------------------------------------------------------"
    echo "Processing species: $SPECIES_NAME"
    echo "Target genome: $GENOME_FILE"
    echo "----------------------------------------------------------------"

    # 1. Create the output directory for the species and enter it
    OUTPUT_DIR="${SPECIES_NAME}"
    mkdir -p "$OUTPUT_DIR"
    cd "$OUTPUT_DIR" || exit

    # 2. Define the absolute path to the genome file
    GENOME_PATH="$ABS_GENOMES_DIR/$GENOME_FILE"

    # 3. Execute the BITACORA master script
    # The '</dev/null' redirects standard input to protect the while loop from Java/Perl interference
    bash "$RESULTS_DIR/$MASTER_SCRIPT" "$SPECIES_NAME" "$GENOME_PATH" "$BASEDIR" </dev/null

    # 4. Optional: Rename FASTA headers to include the species prefix
    if [ "$RENAME_FASTA" = true ]; then
        echo "Renaming FASTA headers with species prefix..."
        
        # Loop through all family directories (e.g., att, cec, def)
        for fam in */; do
            if [ -d "$fam" ]; then
                # Find all trimmed protein fasta files
                for fasta in "$fam"/*_genomic_proteins_trimmed.fasta; do
                    if [ -f "$fasta" ]; then
                        # Use sed to add the species name directly after the '>'
                        sed -i '' "s/^>/>${SPECIES_NAME}_/" "$fasta"
                    fi
                done
            fi
        done
    fi

    # 5. Return to the main results directory for the next iteration
    cd "$RESULTS_DIR" || exit

    echo "Finished processing: $SPECIES_NAME. Moving to the next..."
    echo ""

done < <(tail -n +2 "$TSV_LIST")

echo "Batch BITACORA processing completed successfully! \O/"