# SayWhere Server - Docker Deployment

This directory contains the Docker configuration for deploying the SayWhere API server as a lightweight, stateless container. The server implements the [IETF draft-saywhere-geocoding-00](../specs/ietf/draft-saywhere-geocoding-00.md) specification.

## Features

- ✅ **Hierarchical Encoding**: Variable-length phrases (1-6+ words) with true prefix relationships
- ✅ **Terminal Checksum**: Optional CRC-8 checksum for phrase-level error detection
- ✅ **Two-Layer Validation**: Per-word LSB parity + optional terminal checksum
- ✅ **3D Positioning**: Unitless altitude support for multi-level structures
- ✅ **BIP-39 Wordlist**: Battle-tested 2,048-word vocabulary
- ✅ **CORS Support**: Cross-origin resource sharing enabled
- ✅ **Rate Limiting**: Configurable request throttling
- ✅ **Batch Operations**: Process multiple encode/decode operations
- ✅ **RFC 7807**: Problem Details for HTTP APIs error responses
- ✅ **HATEOAS**: Hypermedia links for API navigation

## Quick Start

### Build and Run with Docker

```bash
# Build the image (from project root)
cd /path/to/saywhere
docker build -f server/Dockerfile -t saywhere-server:latest .

# Run the container
docker run -d \
  --name saywhere-server \
  -p 8000:8000 \
  saywhere-server:latest

# Check logs
docker logs -f saywhere-server

# Test the API
curl http://localhost:8000/health
```

### Build and Run with Docker Compose

```bash
# From the server directory
cd server

# Build and start
docker-compose up -d

# View logs
docker-compose logs -f

# Stop
docker-compose down
```

## Configuration

### Environment Variables

- `PORT` - Server port (default: 8000)
- `HOST` - Server host (default: 0.0.0.0)
- `GUILE_LOAD_PATH` - Guile module load path (default: /app)

### Custom Port

```bash
# Using Docker
docker run -d \
  --name saywhere-server \
  -p 3000:3000 \
  -e PORT=3000 \
  saywhere-server:latest

# Using Docker Compose
PORT=3000 docker-compose up -d
```

## Image Details

### Base Image
- **Base:** Alpine Linux 3.19
- **Size:** ~80-100 MB (minimal footprint)
- **Runtime:** GNU Guile 3.0+

### Features
- ✅ Multi-stage build for minimal image size
- ✅ Non-root user execution for security
- ✅ Health check endpoint monitoring
- ✅ Stateless architecture (no volumes needed)
- ✅ Wordlist preloaded in memory at startup
- ✅ Pre-compiled Guile modules for faster startup

### Security
- Runs as non-root user (`saywhere:saywhere`, UID/GID 1000)
- Minimal attack surface (only runtime dependencies)
- No unnecessary packages or build tools in final image

## API Endpoints

Once running, the server exposes:

### Core Endpoints

- `GET /api/v1/saywhere/` - API discovery and documentation
- `GET /api/v1/saywhere/encode` - Encode coordinates to word phrases
  - Query parameters: `lat`, `lon`, `words` (1-6), `lang` (en), `checksum` (true/false), `alt` (optional)
  - Example: `/api/v1/saywhere/encode?lat=40.7128&lon=-74.0060&words=3&checksum=true`
- `GET /api/v1/saywhere/decode` - Decode word phrases to coordinates
  - Query parameters: `words` (phrase or URN), `lang` (en)
  - Example: `/api/v1/saywhere/decode?words=honey.auction.bitter.red`
- `POST /api/v1/saywhere/batch` - Batch encode/decode operations
  - Body: JSON with array of operations
  - Maximum batch size: 100 operations
- `GET /api/v1/saywhere/wordlist` - Get wordlist metadata
  - Returns BIP-39 wordlist information

### Utility Endpoints

- `GET /health` - Health check endpoint
  - Returns: `{"status": "ok"}`

### Example Requests

**Encode with terminal checksum:**
```bash
curl 'http://localhost:8000/api/v1/saywhere/encode?lat=40.7128&lon=-74.0060&words=3&checksum=true'
```

**Decode URN:**
```bash
curl 'http://localhost:8000/api/v1/saywhere/decode?words=urn:saywhere:en:honey.auction.bitter.red'
```

**Batch operations:**
```bash
curl -X POST http://localhost:8000/api/v1/saywhere/batch \
  -H "Content-Type: application/json" \
  -d '{
    "operations": [
      {"operation": "encode", "data": {"latitude": 40.7128, "longitude": -74.0060}},
      {"operation": "decode", "data": {"words": "honey.auction.bitter"}}
    ]
  }'
```

## Production Deployment

### Kubernetes Example

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: saywhere-server
spec:
  replicas: 3
  selector:
    matchLabels:
      app: saywhere-server
  template:
    metadata:
      labels:
        app: saywhere-server
    spec:
      containers:
      - name: saywhere-server
        image: saywhere-server:latest
        ports:
        - containerPort: 8000
        env:
        - name: PORT
          value: "8000"
        - name: HOST
          value: "0.0.0.0"
        resources:
          requests:
            memory: "128Mi"
            cpu: "250m"
          limits:
            memory: "512Mi"
            cpu: "1000m"
        livenessProbe:
          httpGet:
            path: /health
            port: 8000
          initialDelaySeconds: 5
          periodSeconds: 30
        readinessProbe:
          httpGet:
            path: /health
            port: 8000
          initialDelaySeconds: 3
          periodSeconds: 10
---
apiVersion: v1
kind: Service
metadata:
  name: saywhere-server
spec:
  selector:
    app: saywhere-server
  ports:
  - protocol: TCP
    port: 80
    targetPort: 8000
  type: LoadBalancer
```

### Docker Swarm Example

```bash
# Create service
docker service create \
  --name saywhere-server \
  --replicas 3 \
  --publish 8000:8000 \
  saywhere-server:latest

# Scale up
docker service scale saywhere-server=5

# Update
docker service update \
  --image saywhere-server:v2.0.0 \
  saywhere-server
```

## Performance

### Startup Time
- Cold start: ~2-3 seconds
- Wordlist loading: ~500ms
- Module compilation: ~1-2 seconds (if not pre-compiled)

### Resource Usage
- **Memory:** ~50-80 MB (with wordlist in memory)
- **CPU:** Minimal (event-driven, scales well)
- **Disk:** ~80-100 MB image size

### Scaling
- Stateless architecture → horizontal scaling friendly
- No shared state → no coordination needed
- Load balance with any reverse proxy (nginx, HAProxy, etc.)

## Troubleshooting

### Check if container is running
```bash
docker ps -a | grep saywhere
```

### View logs
```bash
docker logs saywhere-server
```

### Interactive debugging
```bash
docker exec -it saywhere-server sh
```

### Test inside container
```bash
docker exec saywhere-server guile -c \
  "(add-to-load-path \".\") \
   (use-modules (saywhere core)) \
   (format #t \"~a~%\" (encode-coordinates 40.7128 -74.0060))"
```

### Health check
```bash
curl http://localhost:8000/health
# Expected: {"status": "ok"}
```

## Building for Different Architectures

```bash
# Multi-architecture build
docker buildx build \
  --platform linux/amd64,linux/arm64 \
  -t saywhere-server:latest \
  -f server/Dockerfile \
  .

# Push to registry
docker buildx build \
  --platform linux/amd64,linux/arm64 \
  -t your-registry/saywhere-server:latest \
  -f server/Dockerfile \
  --push \
  .
```

## License

GPL v3 - See LICENSE file in project root
