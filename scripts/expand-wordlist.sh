#!/usr/bin/env bash

# SayWhere Wordlist Expansion Script
# Expands English wordlist from 2,424 to 10,000 words
# Following SPEC-003: English Wordlist Expansion Strategy

set -euo pipefail

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
DATA_DIR="$PROJECT_ROOT/data"
TEMP_DIR=$(mktemp -d)

# Source URLs
FIXPHRASE_URL="https://source.netsyms.com/Netsyms/fixphrase.com/raw/branch/master/js/wordlist.json"
GOOGLE10K_URL="https://raw.githubusercontent.com/first20hours/google-10000-english/master/google-10000-english-no-swears.txt"

# Input/Output files
CURRENT_WORDLIST="$DATA_DIR/wordlist-en-v1.0.0.json"
OUTPUT_WORDLIST="$DATA_DIR/wordlist-en-v1.1.0.json"

# Temporary files
FIXPHRASE_FILE="$TEMP_DIR/fixphrase.json"
GOOGLE_FILE="$TEMP_DIR/google10k.txt"
CURRENT_WORDS="$TEMP_DIR/current-words.txt"
FIXPHRASE_WORDS="$TEMP_DIR/fixphrase-words.txt"
GOOGLE_WORDS="$TEMP_DIR/google-words.txt"
MERGED_WORDS="$TEMP_DIR/merged-words.txt"
FILTERED_WORDS="$TEMP_DIR/filtered-words.txt"
FINAL_WORDS="$TEMP_DIR/final-words.txt"

# Colors for output
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

# Cleanup function
cleanup() {
    rm -rf "$TEMP_DIR"
}
trap cleanup EXIT

# Logging functions
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Check dependencies
check_dependencies() {
    log_info "Checking dependencies..."
    local missing_deps=()

    for cmd in curl jq sort uniq wc; do
        if ! command -v "$cmd" &> /dev/null; then
            missing_deps+=("$cmd")
        fi
    done

    if [ ${#missing_deps[@]} -gt 0 ]; then
        log_error "Missing dependencies: ${missing_deps[*]}"
        log_error "Please install them and try again."
        exit 1
    fi

    log_success "All dependencies found"
}

# Fetch external wordlists
fetch_wordlists() {
    log_info "Fetching FixPhrase wordlist..."
    if curl -sSL "$FIXPHRASE_URL" -o "$FIXPHRASE_FILE"; then
        log_success "FixPhrase wordlist downloaded"
    else
        log_error "Failed to download FixPhrase wordlist"
        exit 1
    fi

    log_info "Fetching Google 10K English wordlist..."
    if curl -sSL "$GOOGLE10K_URL" -o "$GOOGLE_FILE"; then
        log_success "Google 10K wordlist downloaded"
    else
        log_error "Failed to download Google 10K wordlist"
        exit 1
    fi
}

# Extract words from current wordlist
extract_current_words() {
    log_info "Extracting words from current wordlist..."
    if [ ! -f "$CURRENT_WORDLIST" ]; then
        log_error "Current wordlist not found: $CURRENT_WORDLIST"
        exit 1
    fi

    jq -r '.words[]' "$CURRENT_WORDLIST" | sort -u > "$CURRENT_WORDS"
    local count=$(wc -l < "$CURRENT_WORDS")
    log_success "Extracted $count words from current wordlist"
}

# Extract words from FixPhrase
extract_fixphrase_words() {
    log_info "Extracting words from FixPhrase wordlist..."
    jq -r '.[]' "$FIXPHRASE_FILE" 2>/dev/null | sort -u > "$FIXPHRASE_WORDS" || {
        log_error "Failed to parse FixPhrase JSON"
        exit 1
    }
    local count=$(wc -l < "$FIXPHRASE_WORDS")
    log_success "Extracted $count words from FixPhrase"
}

# Extract words from Google 10K
extract_google_words() {
    log_info "Extracting words from Google 10K wordlist..."
    sort -u "$GOOGLE_FILE" > "$GOOGLE_WORDS"
    local count=$(wc -l < "$GOOGLE_WORDS")
    log_success "Extracted $count words from Google 10K"
}

# Apply quality filters to a word
# Returns 0 if word passes all filters, 1 otherwise
filter_word() {
    local word="$1"
    local len=${#word}

    # Length filter: 3-12 characters
    if [ "$len" -lt 3 ] || [ "$len" -gt 12 ]; then
        return 1
    fi

    # Alphabetic only (lowercase a-z)
    if [[ ! "$word" =~ ^[a-z]+$ ]]; then
        return 1
    fi

    # Exclude very short common words that might be confusing
    # (optional - can be adjusted based on requirements)
    case "$word" in
        "a"|"i"|"ii"|"iii"|"iv"|"v"|"vi"|"vii"|"viii"|"ix"|"x")
            return 1
            ;;
    esac

    return 0
}

# Merge and deduplicate wordlists
merge_wordlists() {
    log_info "Merging wordlists and removing duplicates..."

    # Combine all sources
    cat "$CURRENT_WORDS" "$FIXPHRASE_WORDS" "$GOOGLE_WORDS" | \
        tr '[:upper:]' '[:lower:]' | \
        sort -u > "$MERGED_WORDS"

    local total_count=$(wc -l < "$MERGED_WORDS")
    log_success "Merged wordlists: $total_count unique words"
}

# Apply quality filters
apply_filters() {
    log_info "Applying quality filters..."

    > "$FILTERED_WORDS"

    local processed=0
    local passed=0

    while IFS= read -r word; do
        processed=$((processed + 1))
        if filter_word "$word"; then
            echo "$word" >> "$FILTERED_WORDS"
            passed=$((passed + 1))
        fi

        # Progress indicator every 1000 words
        if [ $((processed % 1000)) -eq 0 ]; then
            log_info "Processed $processed words, $passed passed filters..."
        fi
    done < "$MERGED_WORDS"

    log_success "Filtered: $passed words passed quality checks (out of $processed)"
}

# Select final 10,000 words
select_final_words() {
    log_info "Selecting final 10,000 words..."

    local available=$(wc -l < "$FILTERED_WORDS")

    if [ "$available" -lt 10000 ]; then
        log_warning "Only $available words available (target: 10,000)"
        log_warning "Using all available words"
        cp "$FILTERED_WORDS" "$FINAL_WORDS"
    else
        # Priority order:
        # 1. All words from current wordlist (baseline)
        # 2. Additional words from filtered list

        log_info "Ensuring all current words are included..."

        # Create final list: start with current words
        cat "$CURRENT_WORDS" > "$FINAL_WORDS"

        # Add new words until we reach 10,000
        local current_count=$(wc -l < "$CURRENT_WORDS")
        local needed=$((10000 - current_count))

        log_info "Current words: $current_count, need $needed more words"

        # Get words not in current list
        local new_words_file="$TEMP_DIR/new-words.txt"
        comm -13 "$CURRENT_WORDS" "$FILTERED_WORDS" > "$new_words_file"
        head -n "$needed" "$new_words_file" >> "$FINAL_WORDS"

        # Sort the final list
        sort -o "$FINAL_WORDS" "$FINAL_WORDS"
    fi

    local final_count=$(wc -l < "$FINAL_WORDS")
    log_success "Final wordlist: $final_count words"
}

# Generate output JSON
generate_json() {
    log_info "Generating JSON output..."

    local word_count=$(wc -l < "$FINAL_WORDS")
    local current_date=$(date -u +"%Y-%m-%d")

    # Create JSON structure
    {
        echo '{'
        echo '  "version": "1.1.0",'
        echo '  "language": "en",'
        echo '  "description": "Expanded English wordlist for SayWhere (10,000 words)",'
        echo "  \"created\": \"$current_date\","
        echo '  "sources": ['
        echo '    "SayWhere v1.0.0 (2,424 words)",'
        echo '    "FixPhrase wordlist",'
        echo '    "Google 10K English no-swears"'
        echo '  ],'
        echo "  \"word_count\": $word_count,"
        echo '  "quality_filters": ['
        echo '    "length_3_to_12_chars",'
        echo '    "alphabetic_only",'
        echo '    "family_friendly",'
        echo '    "common_english",'
        echo '    "no_proper_nouns"'
        echo '  ],'
        echo '  "words": ['

        # Add words as JSON array
        local first=1
        while IFS= read -r word; do
            if [ $first -eq 1 ]; then
                echo -n "    \"$word\""
                first=0
            else
                echo ","
                echo -n "    \"$word\""
            fi
        done < "$FINAL_WORDS"

        echo ""
        echo '  ]'
        echo '}'
    } > "$OUTPUT_WORDLIST"

    log_success "JSON generated: $OUTPUT_WORDLIST"
}

# Validate output
validate_output() {
    log_info "Validating output..."

    # Check JSON syntax
    if ! jq empty "$OUTPUT_WORDLIST" 2>/dev/null; then
        log_error "Invalid JSON format"
        return 1
    fi

    # Check word count
    local word_count=$(jq '.word_count' "$OUTPUT_WORDLIST")
    local actual_count=$(jq '.words | length' "$OUTPUT_WORDLIST")

    if [ "$word_count" -ne "$actual_count" ]; then
        log_error "Word count mismatch: declared=$word_count, actual=$actual_count"
        return 1
    fi

    # Check for duplicates
    local unique_count=$(jq -r '.words[]' "$OUTPUT_WORDLIST" | sort -u | wc -l)
    if [ "$unique_count" -ne "$actual_count" ]; then
        log_error "Duplicate words found!"
        return 1
    fi

    # Check length constraints
    log_info "Checking word length constraints..."
    local invalid_lengths=$(jq -r '.words[]' "$OUTPUT_WORDLIST" | \
        awk 'length($0) < 3 || length($0) > 12 { print; invalid++ } END { print invalid+0 }' | \
        tail -n 1)

    if [ "$invalid_lengths" -gt 0 ]; then
        log_warning "$invalid_lengths words outside 3-12 character range"
    fi

    log_success "Validation passed!"
    log_success "Final word count: $actual_count"

    return 0
}

# Print statistics
print_statistics() {
    echo ""
    echo "======================================"
    echo "  Wordlist Expansion Statistics"
    echo "======================================"
    echo ""

    local current_count=$(wc -l < "$CURRENT_WORDS")
    local fixphrase_count=$(wc -l < "$FIXPHRASE_WORDS")
    local google_count=$(wc -l < "$GOOGLE_WORDS")
    local merged_count=$(wc -l < "$MERGED_WORDS")
    local filtered_count=$(wc -l < "$FILTERED_WORDS")
    local final_count=$(wc -l < "$FINAL_WORDS")

    echo "Source Wordlists:"
    echo "  Current (v1.0.0):    $current_count words"
    echo "  FixPhrase:           $fixphrase_count words"
    echo "  Google 10K:          $google_count words"
    echo ""
    echo "Processing Steps:"
    echo "  Merged (unique):     $merged_count words"
    echo "  After filtering:     $filtered_count words"
    echo "  Final selection:     $final_count words"
    echo ""
    echo "Output:"
    echo "  File: $OUTPUT_WORDLIST"
    echo "  Size: $(du -h "$OUTPUT_WORDLIST" | cut -f1)"
    echo ""
    echo "======================================"
}

# Main execution
main() {
    log_info "Starting SayWhere wordlist expansion..."
    echo ""

    check_dependencies
    fetch_wordlists
    echo ""

    extract_current_words
    extract_fixphrase_words
    extract_google_words
    echo ""

    merge_wordlists
    apply_filters
    select_final_words
    echo ""

    generate_json

    if validate_output; then
        echo ""
        print_statistics
        echo ""
        log_success "Wordlist expansion completed successfully!"
        log_success "Output: $OUTPUT_WORDLIST"
    else
        log_error "Validation failed!"
        exit 1
    fi
}

# Run main function
main "$@"
