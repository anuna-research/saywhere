# SPEC-003: English Wordlist Expansion Strategy

**Document Type**: Feature Specification  
**Version**: 1.0.0  
**Created**: 2025-10-10  
**Status**: In Progress  
**Priority**: High  

## Overview

This specification defines the strategy and approach for expanding the SayWhere English wordlist from 2,424 words to the target of 10,000 words, ensuring optimal word selection for geographic coordinate encoding.

## Business Requirements

### Primary Objective
Expand the English wordlist to 10,000 carefully curated words to improve the reliability and memorability of SayWhere coordinate encoding.

### Quality Criteria
- **Memorable**: Common, easily recognizable English words
- **Unambiguous**: No homophones or easily confused words
- **Appropriate Length**: Typically 3-12 characters for optimal user experience
- **Family-Friendly**: No offensive, inappropriate, or sensitive content
- **Linguistically Sound**: Proper English words with clear pronunciation

### Target Metrics
- **Total Words**: 10,000 ± 100 words
- **Word Quality Score**: ≥ 95% appropriate for SayWhere use cases
- **Duplicate Rate**: 0% (strict deduplication)
- **Coverage**: Balanced distribution across word types (nouns, verbs, adjectives)

## Source Word Lists Analysis

### Current Wordlist (`data/wordlist-en-v1.0.0.json`)
- **Count**: 2,424 words
- **Source**: Manually curated SayWhere wordlist
- **Quality**: High (already filtered for SayWhere requirements)
- **Status**: ✅ Baseline - keep all words

### FixPhrase Wordlist
- **Source**: `https://source.netsyms.com/Netsyms/fixphrase.com/raw/branch/master/js/wordlist.json`
- **Count**: ~4,200 words
- **Quality**: Good (alphabetically sorted, common English words)
- **Overlap**: ~300 words already in current wordlist
- **Net Addition**: ~3,900 unique words
- **Status**: ✅ Primary expansion source

### Google 10K English Words
- **Source**: `https://raw.githubusercontent.com/first20hours/google-10000-english/master/google-10000-english-no-swears.txt`
- **Count**: ~9,900 words (swear-free version)
- **Quality**: Excellent (frequency-based, clean)
- **Coverage**: Comprehensive common English vocabulary
- **Status**: ✅ Secondary source for remaining words

### Additional Sources (If Needed)
- **NLTK English Corpus**: Academic word list
- **Oxford English Dictionary Common Words**: High-quality source
- **Webster's Common Words**: Traditional dictionary source

## Expansion Strategy

### Phase 1: Merge Current and FixPhrase
1. **Load Current Wordlist**: 2,424 words (baseline)
2. **Load FixPhrase List**: 4,200 words
3. **Deduplicate**: Remove overlapping words
4. **Quality Filter**: Apply SayWhere criteria
5. **Expected Result**: ~6,300 words

### Phase 2: Google 10K Integration
1. **Load Google List**: 9,900 swear-free words
2. **Exclude Existing**: Remove words already in Phase 1 result
3. **Apply Quality Filters**: SayWhere-specific criteria
4. **Select Top Additions**: Choose highest quality words to reach 10,000
5. **Expected Result**: 10,000 words

### Phase 3: Quality Validation
1. **Manual Review**: Sample validation of edge cases
2. **Automated Checks**: Length, character validation, profanity filter
3. **Linguistic Analysis**: Ensure balanced word type distribution
4. **Final Verification**: Confirm no duplicates, proper JSON format

## Quality Filtering Criteria

### Inclusion Rules
- ✅ Common English words (frequency-based selection)
- ✅ 3-12 character length (optimal for SayWhere)
- ✅ Clear pronunciation and spelling
- ✅ Family-friendly content
- ✅ Single words (no compound phrases)
- ✅ Alphabetic characters only (a-z)

### Exclusion Rules
- ❌ Profanity or offensive language
- ❌ Proper nouns (names, places, brands)
- ❌ Technical jargon or abbreviations
- ❌ Non-English words or transliterations
- ❌ Homophones with common words
- ❌ Words shorter than 3 characters
- ❌ Words longer than 12 characters
- ❌ Archaic or obsolete terms

## Implementation Approach

### Data Processing Pipeline
```
[Current List] ──┐
                 ├── [Merge & Dedupe] ── [Quality Filter] ── [Final Wordlist]
[FixPhrase]   ───┤
                 ├── [Smart Selection] ── [Validation] ───── [10,000 words]
[Google 10K]  ───┘
```

### File Structure
```json
{
  "version": "1.1.0",
  "language": "en",
  "description": "Expanded English wordlist for SayWhere (10,000 words)",
  "created": "2025-10-10",
  "sources": [
    "SayWhere v1.0.0 (2,424 words)",
    "FixPhrase wordlist (~3,900 words)",
    "Google 10K English no-swears (~3,700 words)"
  ],
  "word_count": 10000,
  "quality_filters": [
    "length_3_to_12_chars",
    "alphabetic_only", 
    "family_friendly",
    "common_english",
    "no_proper_nouns"
  ],
  "words": [...]
}
```

## Validation & Testing

### Automated Validation
- **Duplicate Detection**: Ensure zero duplicates
- **Length Validation**: All words 3-12 characters
- **Character Validation**: Only alphabetic characters (a-z)
- **Count Verification**: Exactly 10,000 words
- **JSON Validation**: Proper format and structure

### Quality Assurance
- **Random Sampling**: Manual review of 100 random words
- **Edge Case Review**: Check borderline words for appropriateness
- **Pronunciation Test**: Verify words are easily pronounceable
- **Cultural Sensitivity**: Ensure global appropriateness

### SayWhere Integration Testing
- **Algorithm Compatibility**: Test with existing SayWhere algorithm
- **Checksum Validation**: Verify checksum word generation works
- **Performance Testing**: Ensure lookup performance remains optimal
- **Memory Usage**: Validate memory footprint is acceptable

## Success Criteria

### Quantitative Metrics
- ✅ **Word Count**: Exactly 10,000 words
- ✅ **Quality Score**: ≥95% of words meet all criteria
- ✅ **Performance**: <1ms word lookup time
- ✅ **Memory**: <1MB JSON file size
- ✅ **Duplicates**: Zero duplicate words

### Qualitative Metrics
- ✅ **Memorability**: Words are easy to remember and pronounce
- ✅ **Appropriateness**: Suitable for global, family-friendly use
- ✅ **Distribution**: Balanced mix of word types and lengths
- ✅ **Distinctiveness**: No commonly confused word pairs

## Risk Assessment

### Medium Risks
- **Quality Degradation**: Lower quality words as we reach 10,000
  - *Mitigation*: Strict quality filters and manual review
- **Performance Impact**: Larger wordlist affecting lookup speed
  - *Mitigation*: Performance testing and optimization

### Low Risks
- **Cultural Sensitivity**: Words inappropriate in some cultures
  - *Mitigation*: Conservative filtering and community feedback
- **Future Maintenance**: Keeping wordlist updated
  - *Mitigation*: Version control and update procedures

## Future Considerations

### Version 2.0 Enhancements
- **Multi-language Support**: Spanish, French, German wordlists
- **Domain-Specific Lists**: Technical, medical, geographic terms
- **Regional Variants**: US vs UK English differences
- **Phonetic Optimization**: Words optimized for voice recognition

### Maintenance Strategy
- **Annual Review**: Update wordlist based on usage analytics
- **Community Feedback**: Process for word suggestions/removals
- **Automated Monitoring**: Track word usage patterns
- **Version Migration**: Smooth transitions between wordlist versions

## Dependencies

### External Sources
- FixPhrase wordlist availability
- Google 10K English words repository
- Profanity filter databases

### Internal Requirements
- SayWhere algorithm compatibility
- JSON processing capabilities
- Performance testing framework

## Deliverables

1. **Expanded Wordlist**: `data/wordlist-en-v1.1.0.json` (10,000 words)
2. **Processing Script**: Automated wordlist generation tool
3. **Validation Report**: Quality assurance documentation
4. **Performance Benchmarks**: Speed and memory usage metrics
5. **Migration Guide**: Instructions for updating SayWhere systems

---

**Next Steps**: Proceed with implementation following the three-phase approach outlined above.

**Owner**: Development Team  
**Reviewers**: Product Manager, Quality Assurance  
**Implementation Target**: 2025-10-12
