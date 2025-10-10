# MODEL-004: SayWhere Data Model

**Status**: Draft
**Created**: 2025-10-10
**Last Updated**: 2025-10-10
**Owner**: Backend Team

## 📝 Overview

### Purpose
Defines the data structures for the SayWhere system. **SayWhere is completely stateless** with no database - just a static wordlist file loaded into memory at startup.

### Scope
- **Domain**: Geospatial encoding/decoding
- **Context**: Used by SayWhere service for coordinate-to-word mapping
- **Primary Use**: In-memory wordlist loaded from JSON file
- **Architecture**: Stateless, no database required

## 📊 Wordlist File Format

### File Structure
**File**: `wordlists/saywhere-en-v1.0.0.json`

```json
{
  "version": "1.0.0",
  "language": "en",
  "description": "English wordlist for SayWhere coordinate encoding",
  "created": "2025-10-10",
  "word_count": 10000,
  "words": [
    "apple",
    "banana",
    "cherry",
    "... 9997 more words ..."
  ]
}
```

### Alternative Format (Simple Text File)
**File**: `wordlists/saywhere-en-v1.0.0.txt`

```
apple
banana
cherry
... 9997 more words ...
```

### Field Specifications

| Field | Type | Description | Business Rules |
|-------|------|-------------|----------------|
| `version` | string | Wordlist version (semantic versioning) | e.g., "1.0.0" |
| `language` | string | ISO 639-1 language code | e.g., "en", "es", "fr" |
| `description` | string | Human-readable description | Optional |
| `created` | string | ISO date of creation | Optional |
| `word_count` | integer | Total number of words | Must match array length |
| `words` | array[string] | Ordered list of words | Index = position in array |

### Configuration File
**File**: `config/saywhere.yaml`

```yaml
algorithm:
  type: geohash
  encoding_separator: "."

precision:
  high_meters: 3
  medium_meters: 10
  low_meters: 100

wordlist:
  path: "wordlists/saywhere-en-v1.0.0.json"
  language: en
  version: "1.0.0"
  checksum: "a3d5c8f7e9b2d1a6c4e8f0b7d3a9c5e1b6d8f4a2c7e5b9d1f3a8c6e2b4d7f1a5"  # Optional SHA-256 hash for integrity verification
```

## 📏 Constraints & Validation

### File-Based Validation Rules

**Word Format Constraints**:
- Length: between 3 and 15 characters
- Pattern: lowercase alphabetic characters only (^[a-z]+$)
- Index: sequential from 0 to N-1
- No duplicates within a wordlist file

**Business Rules**:
1. **Wordlist Curation**: Words must be:
   - Common, easy to spell and pronounce
   - No profanity or offensive terms
   - Phonetically distinct (no homophones)
   - Single words (no compounds with spaces)
   - Lowercase alphabetic characters only

2. **Versioning**: New wordlist versions must maintain backward compatibility
   - Never remove words from active versions
   - New versions can add words or create entirely new lists
   - Version format: MAJOR.MINOR.PATCH (semantic versioning)

3. **Index Assignment**: word_index must be sequential from 0 to N-1
   - Used for modulo arithmetic in encoding algorithm
   - Must be stable within a version

### Validation Schema (Pydantic Models)
```python
from pydantic import BaseModel, Field, validator, root_validator
from typing import Optional, List
from pathlib import Path
import hashlib

class WordlistMetadata(BaseModel):
    """Metadata for wordlist file"""
    version: str = Field(..., pattern=r"^\d+\.\d+\.\d+$")
    language: str = Field(..., pattern="^[a-z]{2}$")
    description: Optional[str] = None
    created: Optional[str] = None
    word_count: int = Field(..., gt=0)

class WordlistFile(BaseModel):
    """Complete wordlist file structure"""
    version: str = Field(..., pattern=r"^\d+\.\d+\.\d+$")
    language: str = Field(..., pattern="^[a-z]{2}$")
    description: Optional[str] = None
    created: Optional[str] = None
    word_count: int = Field(..., gt=0)
    words: List[str] = Field(..., min_items=1)

    @root_validator
    def validate_word_count(cls, values):
        words = values.get('words', [])
        word_count = values.get('word_count')
        if len(words) != word_count:
            raise ValueError(f'word_count {word_count} does not match actual count {len(words)}')
        return values

    @validator('words')
    def validate_words(cls, words):
        # Check for duplicates
        if len(words) != len(set(words)):
            raise ValueError('Duplicate words found in wordlist')

        # Validate each word
        for idx, word in enumerate(words):
            if not word.isalpha() or not word.islower():
                raise ValueError(f'Word at index {idx} "{word}" must be lowercase alphabetic')
            if len(word) < 3 or len(word) > 15:
                raise ValueError(f'Word at index {idx} "{word}" must be 3-15 characters')

        return words

class AlgorithmConfig(BaseModel):
    """Algorithm configuration"""
    type: str = Field(default="geohash")
    encoding_separator: str = Field(default=".")

class PrecisionConfig(BaseModel):
    """Precision configuration"""
    high_meters: int = Field(default=3, gt=0)
    medium_meters: int = Field(default=10, gt=0)
    low_meters: int = Field(default=100, gt=0)

class WordlistConfig(BaseModel):
    """Wordlist file configuration"""
    path: str
    language: str = Field(..., pattern="^[a-z]{2}$")
    version: str = Field(..., pattern=r"^\d+\.\d+\.\d+$")
    checksum: Optional[str] = None

    @validator('path')
    def validate_path_exists(cls, v):
        path = Path(v)
        if not path.exists():
            raise ValueError(f'Wordlist file not found: {v}')
        if not path.is_file():
            raise ValueError(f'Wordlist path is not a file: {v}')
        return str(path)

    def verify_checksum(self) -> bool:
        """Verify file integrity using SHA-256 checksum"""
        if not self.checksum:
            return True  # No checksum to verify

        with open(self.path, 'rb') as f:
            file_hash = hashlib.sha256(f.read()).hexdigest()

        return file_hash == self.checksum

class SayWhereConfig(BaseModel):
    """Complete SayWhere configuration"""
    algorithm: AlgorithmConfig
    precision: PrecisionConfig
    wordlist: WordlistConfig

    def validate_all(self) -> bool:
        """Run all validations"""
        # Verify file checksum
        if not self.wordlist.verify_checksum():
            raise ValueError('Wordlist file checksum verification failed')

        return True
```

## 🗃️ In-Memory Data Structures

### Core Data Structures
**Critical**: The entire wordlist is loaded into memory at startup for O(1) lookups:

```python
from typing import Dict, List

class WordlistCache:
    """In-memory cache for fast word lookups"""

    # Primary data structures
    wordlist_by_index: Dict[int, str]  # index → word (for encoding)
    wordlist_by_word: Dict[str, int]   # word → index (for decoding)
    words_list: List[str]              # ordered list for iteration

    # Metadata
    version: str
    language: str
    word_count: int

    def __init__(self, wordlist_path: str):
        """Load wordlist from JSON file into memory"""
        self.wordlist_by_index = {}
        self.wordlist_by_word = {}
        self.words_list = []
        self._load_from_file(wordlist_path)

    def _load_from_file(self, path: str):
        """Parse JSON wordlist and build lookup dictionaries"""
        import json
        with open(path, 'r') as f:
            data = json.load(f)
            self.version = data['version']
            self.language = data['language']
            self.words_list = data['words']
            self.word_count = len(self.words_list)

            # Build bidirectional lookup dictionaries
            for idx, word in enumerate(self.words_list):
                self.wordlist_by_index[idx] = word
                self.wordlist_by_word[word] = idx

    def get_word(self, index: int) -> str | None:
        """O(1) lookup: index → word"""
        return self.wordlist_by_index.get(index)

    def get_index(self, word: str) -> int | None:
        """O(1) lookup: word → index"""
        return self.wordlist_by_word.get(word.lower())
```

### Performance Characteristics
- **Lookup Time**: O(1) for both encode (index→word) and decode (word→index)
- **Memory Footprint**: ~1MB per 10,000-word wordlist
- **Load Time**: <100ms on service startup
- **Cache Invalidation**: Only on service restart or version change

## 📈 Performance Considerations

### Operation Patterns
1. **Encoding (Most Common)**: Lookup word by index
   - **Complexity**: O(1) dictionary lookup
   - **Latency**: <1μs per lookup
   - **Memory**: No additional allocation per request

2. **Decoding (Frequent)**: Lookup index by word
   - **Complexity**: O(1) dictionary lookup
   - **Latency**: <1μs per lookup
   - **Memory**: No additional allocation per request

3. **Wordlist Loading**: Parse JSON file on service startup
   - **Complexity**: O(n) where n = number of words
   - **Time**: <100ms for 10,000 words
   - **Frequency**: Once per service restart

### Scalability Planning
- **Current Size**: ~10,000 words × 3 words = 30,000 possible word combinations
- **Memory Footprint**: ~1MB per wordlist in memory
- **Growth Rate**: Minimal (wordlist stable once curated)
- **Horizontal Scaling**: Perfect - stateless service can scale infinitely
- **No State Synchronization**: Each instance loads its own copy from file

### Stateless Architecture Benefits
- **No Database Connection Pool**: Zero database overhead
- **Instant Startup**: Service ready as soon as file is loaded
- **Zero Latency**: All lookups happen in local memory
- **Infinite Scalability**: No shared state between instances
- **Simplified Deployment**: Just copy wordlist file with service binary

## 🔄 Lifecycle Management

### File Creation
- **Trigger Events**: Initial wordlist curation, new language support
- **Process**:
  1. Curate wordlist (manual selection or algorithmic generation)
  2. Validate all words meet criteria (length, format, uniqueness)
  3. Assign sequential indices (0 to N-1)
  4. Generate JSON file with metadata
  5. Test load into in-memory cache
  6. Commit to version control

### Version Updates
- **Immutability**: Wordlist files are immutable within a version
- **New Version Process**:
  1. Copy existing wordlist file
  2. Make modifications (add/remove words)
  3. Update version number (semantic versioning)
  4. Update configuration to reference new version
  5. Deploy new file alongside old version (for backward compatibility)

### File Management
- **Storage**: Version control (Git) for versioning and history
- **Deployment**: Static files bundled with service or served from CDN
- **Deprecation**: Old versions kept indefinitely for backward compatibility
- **Deletion**: Only for unreleased/test versions

## 🔐 Security & Privacy

### Data Classification
- **Sensitivity Level**: Public (wordlist is open data)
- **PII Fields**: None
- **Compliance**: No regulatory requirements

### Access Control
- **Read Permissions**: Public (anyone can download/read wordlist files)
- **Write Permissions**: Version control protected (Git repository access)
- **File Integrity**: Checksums/hashes to verify file integrity on load

### Encryption Requirements
- **At Rest**: Not required (public data)
- **In Transit**: HTTPS for API access
- **Field Level**: Not required

## 🧪 Testing Strategy

### Unit Tests
- [ ] Word validation rules (length, characters, uniqueness)
- [ ] Index assignment logic
- [ ] Version format validation
- [ ] Configuration parsing

### Integration Tests
- [ ] Wordlist loading from JSON file
- [ ] Wordlist loading from text file
- [ ] In-memory structure population
- [ ] Index-to-word and word-to-index lookups
- [ ] File not found error handling
- [ ] Malformed JSON error handling
- [ ] Version switching (loading different wordlist files)

### Data Quality Tests
- [ ] No duplicate words within a version
- [ ] No duplicate indices within a version
- [ ] All indices sequential (0 to N-1)
- [ ] No profanity in wordlist
- [ ] Phonetic distinctness verification

## 📊 Monitoring & Observability

### Metrics to Track
- Wordlist file size (bytes)
- Memory usage of in-memory wordlist (MB)
- Wordlist load time on service startup (ms)
- File read errors (count)
- JSON parse errors (count)

### Health Indicators
- Wordlist file accessible and readable
- Wordlist loaded successfully into memory
- No missing indices in sequence (0 to N-1)
- Configuration file valid YAML
- All referenced wordlist files exist

## 🔄 Version History & File Management

### Wordlist Version History
| Version | Date | Changes | File Path |
|---------|------|---------|-----------|
| 1.0.0 | 2025-10-10 | Initial wordlist creation | `wordlists/saywhere-en-v1.0.0.json` |

### File Deployment Strategy

**Development Environment**:
```bash
# Local file structure
/app
  /wordlists
    saywhere-en-v1.0.0.json
    saywhere-es-v1.0.0.json
  /config
    saywhere.yaml
  /src
    main.py
```

**Production Deployment Options**:

1. **Bundle with Service** (Recommended):
   - Include wordlist files in Docker image or binary package
   - Fast startup, no network dependencies
   - Version tightly coupled with service deployment

2. **Static File Server**:
   - Host wordlist files on CDN or S3
   - Download on service startup
   - Allows wordlist updates without service redeployment

3. **Volume Mount**:
   - Mount wordlist directory as read-only volume
   - Kubernetes ConfigMap or Docker volume
   - Easy updates via volume refresh

### Version Migration Process

**Adding a New Wordlist Version**:
```bash
# 1. Create new wordlist file
cp wordlists/saywhere-en-v1.0.0.json wordlists/saywhere-en-v1.1.0.json

# 2. Edit and validate new wordlist
python scripts/validate_wordlist.py wordlists/saywhere-en-v1.1.0.json

# 3. Update configuration
# Edit config/saywhere.yaml to reference new version

# 4. Test locally
python -m pytest tests/test_wordlist_loading.py

# 5. Commit to version control
git add wordlists/saywhere-en-v1.1.0.json config/saywhere.yaml
git commit -m "Add wordlist version 1.1.0 with 500 new words"

# 6. Deploy (service will load new file on restart)
```

**Rollback Process**:
```bash
# 1. Revert configuration to previous version
git checkout HEAD~1 config/saywhere.yaml

# 2. Restart service (loads previous wordlist)
systemctl restart saywhere
```

## 📚 Related Specifications

### Traceability Links
- **Features**: SPEC-002 (SayWhere Coordinate Encoder)
- **Endpoints**: ENDPOINT-004 (SayWhere API)
- **Implementation**: IMPL-005 (SayWhere Implementation Plan)
- **Architecture**: ADR-001 (Spatial Hashing Algorithm)

### Dependencies
- **Upstream Models**: None (self-contained)
- **Downstream Models**: None (reference data)
- **External References**: None

## 📋 Implementation Checklist

### File Preparation Phase
- [ ] Create wordlist JSON schema/specification
- [ ] Prepare initial wordlist data (10,000 words)
- [ ] Generate test wordlist files (100 words for development)
- [ ] Create configuration YAML template
- [ ] Set up wordlist directory structure

### Application Phase
- [ ] Implement Pydantic models for validation
- [ ] Create wordlist file loader (JSON parser)
- [ ] Create wordlist file loader (text parser)
- [ ] Build in-memory dictionary structures (WordlistCache class)
- [ ] Implement configuration file parser (YAML)
- [ ] Add file integrity validation (checksums)
- [ ] Create wordlist curation tools (CLI)
- [ ] Add error handling for missing/malformed files

### Testing Phase
- [ ] Unit tests for word validation
- [ ] Unit tests for file loading (JSON and text)
- [ ] Integration tests for in-memory cache population
- [ ] Performance tests for in-memory lookups
- [ ] Data quality tests for wordlist integrity
- [ ] Load testing with multiple service instances

### Documentation Phase
- [ ] Document wordlist curation process
- [ ] Create wordlist contribution guidelines
- [ ] Document file formats and schemas
- [ ] Create deployment guide for different environments
- [ ] Document version management workflow

## 📝 Notes & Considerations

### Design Decisions
1. **Immutable Wordlists**: Once a version is published, it never changes. This ensures deterministic encoding forever.
2. **Stateless Architecture**: No database dependency - just static files loaded into memory. Perfect for horizontal scaling.
3. **Sequential Indices**: word_index must be 0-based and sequential to support modulo arithmetic in the encoding algorithm.
4. **File-Based Configuration**: YAML configuration for easy modification without code changes.
5. **Version Control as Source of Truth**: Git serves as the primary versioning and audit system for wordlist files.

### Future Enhancements
- Multi-language wordlist support (es, fr, de, zh, etc.)
- Phonetic codes for voice-recognition systems
- Word difficulty ratings (for educational use cases)
- Thematic wordlists (nature, tech, food) for specialized applications

### Known Limitations
- Current design supports only single words (no phrases)
- No automatic translation between languages (each language has independent wordlist)
- Wordlist size fixed at creation (cannot dynamically grow within a version)
- Service restart required to load new wordlist version
- No usage analytics (would require external logging/analytics service)

### File Archival Strategy
- Wordlist files are permanent (never archived)
- Old versions kept indefinitely in version control for backward compatibility
- No usage tracking data (stateless service doesn't store analytics)
- Deployment logs retained according to infrastructure policy
