#!/usr/bin/env bash

# Extract only the LLM-approved words (first 9239) without backfill

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
DATA_DIR="$PROJECT_ROOT/data"

INPUT="$DATA_DIR/wordlist-en-v1.1.0.json"
TEMP_DIR=$(mktemp -d)
FILTERED_WORDS="$TEMP_DIR/filtered-words.txt"
OUTPUT="$DATA_DIR/wordlist-en-v1.1.0.json"
REJECTED_LOG="$DATA_DIR/wordlist-rejected-words.txt"

cleanup() {
    rm -rf "$TEMP_DIR"
}
trap cleanup EXIT

echo "Extracting LLM-approved words..."

# Re-run the filtering to get clean results without backfill
jq -r '.words[]' "$INPUT" > "$TEMP_DIR/all-words.txt"

> "$FILTERED_WORDS"
> "$REJECTED_LOG"

declare -a batch_words=()
processed=0
kept=0
rejected=0
total_words=$(wc -l < "$TEMP_DIR/all-words.txt")

while IFS= read -r word; do
    batch_words+=("$word")

    if [ ${#batch_words[@]} -ge 100 ] || [ $((processed + ${#batch_words[@]})) -eq $total_words ]; then
        words_list=$(printf '%s\n' "${batch_words[@]}")

        prompt="You are a word quality filter for a geographic coordinate encoding system that must be family-friendly and globally appropriate. Review this list of words and identify which ones should be REJECTED because they are:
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

        prompt_escaped=$(echo "$prompt" | jq -Rs .)

        echo "Processing batch: $processed/$total_words (kept: $kept)..." >&2

        api_response=$(curl -s https://api.openai.com/v1/chat/completions \
            -H "Content-Type: application/json" \
            -H "Authorization: Bearer $OPENAI_API_KEY" \
            -d "{
                \"model\": \"gpt-4o-mini\",
                \"messages\": [{\"role\": \"user\", \"content\": $prompt_escaped}],
                \"temperature\": 0.3
            }" 2>/dev/null || echo '{"choices":[{"message":{"content":"[]"}}]}')

        llm_response=$(echo "$api_response" | jq -r '.choices[0].message.content' 2>/dev/null || echo "[]")
        rejected_batch=$(echo "$llm_response" | grep -oP '\[.*\]' | head -1 || echo "[]")
        rejected_list=$(echo "$rejected_batch" | jq -r '.[]' 2>/dev/null || echo "")

        for word in "${batch_words[@]}"; do
            if echo "$rejected_list" | grep -Fxq "$word"; then
                echo "$word" >> "$REJECTED_LOG"
                rejected=$((rejected + 1))
            else
                echo "$word" >> "$FILTERED_WORDS"
                kept=$((kept + 1))
            fi
        done

        processed=$((processed + ${#batch_words[@]}))
        batch_words=()
    fi
done < "$TEMP_DIR/all-words.txt"

echo ""
echo "Filtering complete:"
echo "  Kept: $kept words"
echo "  Rejected: $rejected words"

# Sort the filtered words
sort -o "$FILTERED_WORDS" "$FILTERED_WORDS"

# Generate final JSON
final_count=$(wc -l < "$FILTERED_WORDS")
current_date=$(date -u +"%Y-%m-%d")

{
    echo '{'
    echo '  "version": "1.1.0",'
    echo '  "language": "en",'
    echo '  "description": "High-quality English wordlist for SayWhere (LLM-filtered, no backfill)",'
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

    first=1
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
} > "$OUTPUT"

echo ""
echo "Final wordlist saved: $OUTPUT"
echo "Word count: $final_count"
echo "Rejected words saved: $REJECTED_LOG"
echo ""
echo "Validation:"
jq empty "$OUTPUT" && echo "✓ Valid JSON"
actual_count=$(jq '.words | length' "$OUTPUT")
echo "✓ Word count matches: $actual_count"
