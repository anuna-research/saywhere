# Lightweight Dockerfile for SayWhere Server
# Multi-stage build for minimal image size

FROM alpine:3.19 AS builder

# Install Guile and compilation dependencies
RUN apk add --no-cache \
    guile \
    guile-dev \
    gcc \
    make

# Set working directory
WORKDIR /app

# Copy application files
COPY saywhere/ ./saywhere/
COPY server/ ./server/
COPY data/wordlist-en-v1.0.0.json ./data/wordlist-en-v1.0.0.json

# Pre-compile Guile modules for faster startup
ENV GUILE_LOAD_PATH=/app
RUN guile -c "(add-to-load-path \".\") \
    (use-modules (saywhere geohash)) \
    (use-modules (saywhere wordlist)) \
    (use-modules (saywhere checksum)) \
    (use-modules (saywhere core)) \
    (use-modules (server web))" 2>/dev/null || true

# Final stage - minimal runtime image
FROM alpine:3.19

# Install only runtime dependencies
RUN apk add --no-cache guile

# Create non-root user for security
RUN addgroup -g 1000 saywhere && \
    adduser -D -u 1000 -G saywhere saywhere

# Set working directory
WORKDIR /app

# Copy application files from builder
COPY --from=builder --chown=saywhere:saywhere /app /app

# Set environment variables
ENV GUILE_LOAD_PATH=/app
ENV PORT=8000
ENV HOST=0.0.0.0

# Switch to non-root user
USER saywhere

# Expose default port
EXPOSE 8000

# Health check
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
    CMD guile -c "(use-modules (web client)) \
                  (receive (response body) \
                           (http-get \"http://localhost:${PORT}/health\") \
                           (if (= (response-code response) 200) \
                               (exit 0) \
                               (exit 1)))" || exit 1

# Run the server
CMD ["guile", "server/main.scm", "--host", "0.0.0.0", "--port", "8000"]
