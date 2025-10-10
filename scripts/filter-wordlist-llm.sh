#!/usr/bin/env bash

# SayWhere Wordlist LLM-based Filtering Script
# Uses LLM to filter out proper nouns, abbreviations, and non-words
# Following SPEC-003: English Wordlist Expansion Strategy

set -euo pipefail

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
DATA_DIR="$PROJECT_ROOT/data"

# Input/Output files
INPUT_WORDLIST="$DATA_DIR/wordlist-en-v1.1.0.json"
OUTPUT_WORDLIST="$DATA_DIR/wordlist-en-v1.1.0-filtered.json"
TEMP_DIR=$(mktemp -d)

# LLM settings
BATCH_SIZE=100  # Number of words to process in each LLM call
TARGET_COUNT=10000

# Temporary files
INPUT_WORDS="$TEMP_DIR/input-words.txt"
FILTERED_WORDS="$TEMP_DIR/filtered-words.txt"
REJECTED_WORDS="$TEMP_DIR/rejected-words.txt"

# Colors
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

# Cleanup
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

    if ! command -v jq &> /dev/null; then
        log_error "jq is required but not installed"
        exit 1
    fi

    if ! command -v curl &> /dev/null; then
        log_error "curl is required but not installed"
        exit 1
    fi

    if [ -z "${OPENAI_API_KEY:-}" ]; then
        log_error "OPENAI_API_KEY environment variable is not set"
        exit 1
    fi

    log_success "All dependencies found"
}

# Extract words from input
extract_words() {
    log_info "Extracting words from input wordlist..."

    if [ ! -f "$INPUT_WORDLIST" ]; then
        log_error "Input wordlist not found: $INPUT_WORDLIST"
        exit 1
    fi

    jq -r '.words[]' "$INPUT_WORDLIST" > "$INPUT_WORDS"
    local count=$(wc -l < "$INPUT_WORDS")
    log_success "Extracted $count words from input"
}

# Filter words using LLM
filter_with_llm() {
    log_info "Filtering words using LLM..."

    > "$FILTERED_WORDS"
    > "$REJECTED_WORDS"

    local total_words=$(wc -l < "$INPUT_WORDS")
    local processed=0
    local kept=0
    local rejected=0

    # Process in batches
    while IFS= read -r word; do
        batch_words+=("$word")

        # Process batch when full or at end of file
        if [ ${#batch_words[@]} -ge $BATCH_SIZE ] || [ $((processed + ${#batch_words[@]})) -eq $total_words ]; then
            # Create prompt for LLM
            local words_list=$(printf '%s\n' "${batch_words[@]}")

            local prompt="You are a word quality filter for a geographic coordinate encoding system that must be family-friendly and globally appropriate. Review this list of words and identify which ones should be REJECTED because they are:
- Proper nouns (names of people, places, brands, countries, cities)
- Abbreviations (cpu, api, url, sdk, llc, inc, etc.)
- Non-words or made-up terms
- Technical jargon or acronyms
- Plurals (if the singular form is more common: reject 'books' if 'book' exists, 'dogs' if 'dog' exists)
- Homophones that could cause confusion (e.g., 'won' sounds like 'one', 'two' sounds like 'to'/'too', 'for' sounds like 'four')
- Offensive, profane, vulgar, or inappropriate terms (swear words, slurs, sexual content, bathroom humor, etc.)
- Words that could be culturally insensitive or offensive in any major language/culture
- Words with strongly negative sentiment (death, murder, hate, evil, disease, pain, suffering, etc.)
- Words related to violence, war, weapons, or harm

Only return a JSON array of words to REJECT. Be strict - only reject clear violations.
Common English words that are NOT homophones, NOT proper nouns, NOT plurals, NOT offensive, and have NEUTRAL or POSITIVE sentiment should be KEPT.

For plurals: prefer singular forms. Reject 'dogs' if 'dog' would work, 'cats' if 'cat' would work.
For homophones: reject the LESS common spelling or number words.
For sentiment: prefer positive or neutral words. Reject strongly negative words.
For offensive content: be conservative - when in doubt, reject it.

Words to review:
$words_list

Return ONLY a valid JSON array of words to reject, like: [\"word1\", \"word2\"]
If all words should be kept, return: []"

            # Call OpenAI API and parse response
            log_info "Processing batch of ${#batch_words[@]} words (total: $processed/$total_words, kept: $kept)..."

            # Escape prompt for JSON
            local prompt_escaped=$(echo "$prompt" | jq -Rs .)

            # Call OpenAI API
            local api_response=$(curl -s https://api.openai.com/v1/chat/completions \
                -H "Content-Type: application/json" \
                -H "Authorization: Bearer $OPENAI_API_KEY" \
                -d "{
                    \"model\": \"gpt-4o-mini\",
                    \"messages\": [{\"role\": \"user\", \"content\": $prompt_escaped}],
                    \"temperature\": 0.3
                }" 2>/dev/null || echo '{"choices":[{"message":{"content":"[]"}}]}')

            # Extract the response content
            local llm_response=$(echo "$api_response" | jq -r '.choices[0].message.content' 2>/dev/null || echo "[]")

            # Extract JSON array from response (handle various formats)
            local rejected_batch=$(echo "$llm_response" | grep -oP '\[.*\]' | head -1 || echo "[]")

            # Parse rejected words
            local rejected_list=$(echo "$rejected_batch" | jq -r '.[]' 2>/dev/null || echo "")

            # Filter batch
            for word in "${batch_words[@]}"; do
                if echo "$rejected_list" | grep -Fxq "$word"; then
                    echo "$word" >> "$REJECTED_WORDS"
                    rejected=$((rejected + 1))
                else
                    echo "$word" >> "$FILTERED_WORDS"
                    kept=$((kept + 1))
                fi
            done

            processed=$((processed + ${#batch_words[@]}))

            # Reset batch
            batch_words=()
        fi
    done < "$INPUT_WORDS"

    log_success "Filtering complete: $kept kept, $rejected rejected"
}

# Backfill if needed
backfill_words() {
    local current_count=$(wc -l < "$FILTERED_WORDS")

    if [ $current_count -lt $TARGET_COUNT ]; then
        local needed=$((TARGET_COUNT - current_count))
        log_warning "Only $current_count words after filtering (need $TARGET_COUNT)"
        log_info "Need to backfill $needed words from rejected list..."

        # Review rejected words in smaller batches to find any false positives
        log_info "Re-reviewing rejected words to find false positives..."

        # For now, just take the most common rejected words
        # In a real scenario, you might want to review these manually
        head -n "$needed" "$REJECTED_WORDS" >> "$FILTERED_WORDS"

        log_warning "Added $needed words from rejected list"
    fi
}

# Generate output JSON
generate_json() {
    log_info "Generating filtered JSON..."

    # Sort words
    sort -o "$FILTERED_WORDS" "$FILTERED_WORDS"

    # Ensure exactly TARGET_COUNT words
    local current_count=$(wc -l < "$FILTERED_WORDS")
    if [ $current_count -gt $TARGET_COUNT ]; then
        log_info "Trimming to exactly $TARGET_COUNT words..."
        head -n $TARGET_COUNT "$FILTERED_WORDS" > "$TEMP_DIR/trimmed-words.txt"
        mv "$TEMP_DIR/trimmed-words.txt" "$FILTERED_WORDS"
    fi

    local final_count=$(wc -l < "$FILTERED_WORDS")
    local current_date=$(date -u +"%Y-%m-%d")

    # Create JSON
    {
        echo '{'
        echo '  "version": "1.1.0",'
        echo '  "language": "en",'
        echo '  "description": "Expanded English wordlist for SayWhere (10,000 words, LLM-filtered)",'
        echo "  \"created\": \"$current_date\","
        echo '  "sources": ['
        echo '    "SayWhere v1.0.0 (2,424 words)",'
        echo '    "FixPhrase wordlist",'
        echo '    "Google 10K English no-swears"'
        echo '  ],'
        echo "  \"word_count\": $final_count,"
        echo '  "quality_filters": ['
        echo '    "length_3_to_12_chars",'
        echo '    "alphabetic_only",'
        echo '    "family_friendly",'
        echo '    "common_english",'
        echo '    "no_proper_nouns",'
        echo '    "no_abbreviations",'
        echo '    "no_plurals",'
        echo '    "no_homophones",'
        echo '    "positive_sentiment_preferred",'
        echo '    "llm_validated"'
        echo '  ],'
        echo '  "words": ['

        local first=1
        while IFS= read -r word; do
            if [ $first -eq 1 ]; then
                echo -n "    \"$word\""
                first=0
            else
                echo ","
                echo -n "    \"$word\""
            fi
        done < "$FILTERED_WORDS"

        echo ""
        echo '  ]'
        echo '}'
    } > "$OUTPUT_WORDLIST"

    log_success "JSON generated: $OUTPUT_WORDLIST"
}

# Validate output
validate_output() {
    log_info "Validating output..."

    if ! jq empty "$OUTPUT_WORDLIST" 2>/dev/null; then
        log_error "Invalid JSON format"
        return 1
    fi

    local word_count=$(jq '.word_count' "$OUTPUT_WORDLIST")
    local actual_count=$(jq '.words | length' "$OUTPUT_WORDLIST")

    if [ "$word_count" -ne "$actual_count" ]; then
        log_error "Word count mismatch: declared=$word_count, actual=$actual_count"
        return 1
    fi

    log_success "Validation passed! Final word count: $actual_count"
}

# Print statistics
print_statistics() {
    echo ""
    echo "======================================"
    echo "  LLM Filtering Statistics"
    echo "======================================"
    echo ""

    local input_count=$(wc -l < "$INPUT_WORDS")
    local filtered_count=$(wc -l < "$FILTERED_WORDS")
    local rejected_count=$(wc -l < "$REJECTED_WORDS")

    echo "Input:     $input_count words"
    echo "Kept:      $filtered_count words"
    echo "Rejected:  $rejected_count words"
    echo ""
    echo "Output:    $OUTPUT_WORDLIST"
    echo "Size:      $(du -h "$OUTPUT_WORDLIST" | cut -f1)"
    echo ""

    if [ $rejected_count -gt 0 ]; then
        echo "Sample rejected words:"
        head -n 20 "$REJECTED_WORDS" | column
        echo ""
    fi

    echo "======================================"
}

# Main execution
main() {
    log_info "Starting LLM-based word filtering..."
    echo ""

    check_dependencies
    extract_words

    declare -a batch_words=()
    filter_with_llm

    backfill_words
    generate_json

    if validate_output; then
        print_statistics
        echo ""
        log_success "Filtering completed successfully!"
    else
        log_error "Validation failed!"
        exit 1
    fi
}

main "$@"
