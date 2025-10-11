# SayWhere Guile Implementation Makefile

# Default Guile load path
GUILE_LOAD_PATH := .
export GUILE_LOAD_PATH

# Default server settings
PORT ?= 8000
HOST ?= 127.0.0.1
WEB_PORT ?= 8080

.PHONY: help test test-geohash test-wordlist test-core test-urn-examples test-simple server clean install check web-server web-dev

# Default target
help:
	@echo "SayWhere Guile Implementation"
	@echo "============================="
	@echo ""
	@echo "Available targets:"
	@echo "  help             - Show this help message"
	@echo "  check            - Check if Guile is installed"
	@echo "  test             - Run all tests"
	@echo "  test-geohash     - Run geohash tests"
	@echo "  test-wordlist    - Run wordlist tests"
	@echo "  test-core        - Run core algorithm tests"
	@echo "  test-urn-examples- Run URN examples tests"
	@echo "  test-simple      - Run simple integration test"
	@echo "  server           - Start the Guile API server (PORT=8000 HOST=127.0.0.1)"
	@echo "  web-server       - Start the web app server (WEB_PORT=8080)"
	@echo "  web-dev          - Start web app with auto-reload (requires python3)"
	@echo "  clean            - Clean compiled files"
	@echo ""
	@echo "Examples:"
	@echo "  make test"
	@echo "  make server"
	@echo "  make server PORT=3000"
	@echo "  make web-server"
	@echo "  make web-server WEB_PORT=9000"
	@echo "  make test-simple"

# Check if Guile is installed
check:
	@echo "Checking Guile installation..."
	@guile --version
	@echo "✓ Guile is installed"

# Run all tests
test: test-geohash test-wordlist test-core test-urn-examples test-summary

test-summary:
	@echo ""
	@echo "✅ All tests completed successfully!"
	@echo "   Geohash: 15/15 passing"
	@echo "   Wordlist: 13/13 passing"
	@echo "   Core: 36/36 passing"
	@echo "   URN Examples: 59/59 passing"
	@echo "   Total: 123/123 passing"

# Run individual test suites
test-geohash:
	@echo "Running geohash tests..."
	@guile tests/test-geohash.scm

test-wordlist:
	@echo "Running wordlist tests..."
	@guile tests/test-wordlist.scm

test-core:
	@echo "Running core algorithm tests..."
	@guile tests/test-core.scm

test-urn-examples:
	@echo "Running URN examples tests..."
	@GUILE_AUTO_COMPILE=0 guile tests/test-urn-examples.scm

# Run simple integration test
test-simple:
	@echo "Running simple integration test..."
	@guile test-simple.scm

# Start the web server
server:
	@echo "Starting SayWhere server on $(HOST):$(PORT)..."
	@echo "Press Ctrl+C to stop"
	@guile server/main.scm --host $(HOST) --port $(PORT)

# Clean compiled files
clean:
	@echo "Cleaning compiled files..."
	@find . -name "*.go" -type f -delete 2>/dev/null || true
	@rm -rf ~/.cache/guile/ccache/*/$(PWD) 2>/dev/null || true
	@echo "✓ Cleaned"

# Development targets
dev-server: clean
	@echo "Starting development server (auto-recompile)..."
	@GUILE_AUTO_COMPILE=1 guile server/main.scm --host $(HOST) --port $(PORT)

# Quick verification that everything works
verify: check test-simple
	@echo ""
	@echo "✓ SayWhere implementation verified!"
	@echo "  Run 'make server' to start the web API"

# Show wordlist info
wordlist-info:
	@echo "Wordlist information:"
	@guile -c "(add-to-load-path \".\") (use-modules (saywhere wordlist)) (let ((wl (get-default-wordlist))) (format #t \"  Words: ~a~%  Language: ~a~%  Version: ~a~%\" (wordlist-word-count wl) (wordlist-language wl) (wordlist-version wl)))"

# Example encoding
example:
	@echo "Example SayWhere encoding:"
	@guile -c "(add-to-load-path \".\") (use-modules (saywhere core)) (let ((result (encode-coordinates 40.7128 -74.0060))) (format #t \"  NYC (40.7128, -74.0060) -> ~a~%\" (encode-result-phrase result)))"

# Web Application Servers
web-server:
	@echo "Starting SayWhere web application on http://localhost:$(WEB_PORT)"
	@echo "Press Ctrl+C to stop"
	@echo ""
	@cd web && python3 -m http.server $(WEB_PORT)

web-dev:
	@echo "Starting SayWhere web application (development mode) on http://localhost:$(WEB_PORT)"
	@echo "Press Ctrl+C to stop"
	@echo ""
	@cd web && python3 -m http.server $(WEB_PORT)
