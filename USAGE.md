# SayWhere Usage Guide

## Quick Start

1. **Install Guile** (see [INSTALL.md](INSTALL.md))
2. **Clone and test**:
   ```bash
   git clone https://codeberg.org/anuna/saywhere.git
   cd saywhere
   make verify
   ```
3. **Start the server**:
   ```bash
   make server
   ```

## Command Line Usage

### Running Tests
```bash
# Run all tests
make test

# Run specific test suites  
make test-geohash    # Test geohash functionality
make test-wordlist   # Test wordlist management
make test-core       # Test core SayWhere algorithm
make test-simple     # Integration test
```

### Starting the Server
```bash
# Default (localhost:8000)
make server

# Custom port
make server PORT=3000

# Custom host and port
make server HOST=0.0.0.0 PORT=8080

# Development mode (auto-recompile)
make dev-server
```

### Utilities
```bash
make example        # Show encoding example
make wordlist-info  # Show wordlist statistics
make clean          # Clean compiled files
make help           # Show all commands
```

## API Usage

Once the server is running, you can use the REST API:

### Encode Coordinates
```bash
curl -X POST http://localhost:8000/api/v1/saywhere/encode \
  -H "Content-Type: application/json" \
  -d '{
    "latitude": 40.7128,
    "longitude": -74.0060,
    "precision": "HIGH"
  }'
```

Response:
```json
{
  "success": true,
  "data": {
    "words": "taper.bench.waste.vomit",
    "coordinates": {
      "latitude": 40.7128,
      "longitude": -74.0060
    }
  }
}
```

### Decode Words
```bash
curl -X POST http://localhost:8000/api/v1/saywhere/decode \
  -H "Content-Type: application/json" \
  -d '{
    "words": "taper.bench.waste.vomit"
  }'
```

### Get Wordlist Info
```bash
curl http://localhost:8000/api/v1/saywhere/wordlist
```

### Health Check
```bash
curl http://localhost:8000/health
```

## Interactive Usage

You can also use SayWhere interactively with Guile:

```bash
# Start Guile REPL
GUILE_LOAD_PATH=. guile

# In the REPL:
scheme@(guile-user)> (use-modules (saywhere core))
scheme@(guile-user)> (encode-coordinates 40.7128 -74.0060)
$1 = #<<encode-result> phrase: "taper.bench.waste.vomit" ...>

scheme@(guile-user)> (encode-result-phrase $1)
$2 = "taper.bench.waste.vomit"

scheme@(guile-user)> (decode-words $2)
$3 = #<<decode-result> coordinates: #<<coordinates> ...> ...>
```

## Examples

### Basic Encoding
```bash
# New York City
make example

# Or manually:
guile -c "
(add-to-load-path \".\")
(use-modules (saywhere core))
(display (encode-result-phrase (encode-coordinates 40.7128 -74.0060)))
(newline)"
```

### Precision Levels
```bash
# High precision (3m x 3m)
guile -c "
(add-to-load-path \".\")
(use-modules (saywhere core))
(display (encode-result-phrase 
  (encode-coordinates 40.7128 -74.0060 #:precision \"HIGH\")))
(newline)"

# Medium precision (10m x 10m)  
guile -c "
(add-to-load-path \".\")
(use-modules (saywhere core))
(display (encode-result-phrase 
  (encode-coordinates 40.7128 -74.0060 #:precision \"MEDIUM\")))
(newline)"
```

### With Altitude
```bash
# 20th floor (60 meters)
guile -c "
(add-to-load-path \".\")
(use-modules (saywhere core))
(display (encode-result-phrase 
  (encode-coordinates 40.7128 -74.0060 #:altitude 60.0)))
(newline)"
```

## Integration with Other Tools

### Using with curl in scripts
```bash
#!/bin/bash
LAT=40.7128
LON=-74.0060

WORDS=$(curl -s -X POST http://localhost:8000/api/v1/saywhere/encode \
  -H "Content-Type: application/json" \
  -d "{\"latitude\": $LAT, \"longitude\": $LON}" | \
  grep -o '"words":"[^"]*"' | cut -d'"' -f4)

echo "Location: $WORDS"
```

### Using in other Guile programs
```scheme
(add-to-load-path "/path/to/saywhere")
(use-modules (saywhere core))

(define my-location (encode-coordinates 40.7128 -74.0060))
(define phrase (encode-result-phrase my-location))
(display phrase)
```

## Known Limitations

1. **Roundtrip Accuracy**: Currently has precision issues (being debugged)
2. **Wordlist Size**: Uses 2,050 words instead of full 10,000 
3. **JSON Parsing**: Simple string parsing in web server
4. **Error Handling**: Basic error responses

For production use, these would need to be addressed. The current implementation serves as a working prototype and reference implementation of the SayWhere RFC.
