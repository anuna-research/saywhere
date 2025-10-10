# ENDPOINT-004: SayWhere API Endpoints

**Status**: Draft
**Created**: 2025-10-10
**Last Updated**: 2025-10-10
**Owner**: Backend Team

## 📝 Overview

### Purpose
RESTful API endpoints for bidirectional conversion between geographic coordinates and memorable word phrases. Provides encode, decode, and batch operations with support for multiple precision levels and languages.

### Scope
- **In Scope**:
  - Coordinate-to-words encoding
  - Words-to-coordinate decoding
  - Batch processing
  - Wordlist metadata retrieval
  - Multiple precision levels
- **Out of Scope**:
  - Reverse geocoding (address lookup)
  - Map visualization
  - Navigation/routing
  - Real-time location tracking

## 🌐 API Specification

---

### 1. Encode Coordinates to Words

#### Endpoint Details
- **Method**: POST
- **Path**: `/api/v1/saywhere/encode`
- **Description**: Converts geographic coordinates (latitude, longitude) into a deterministic 3-word phrase

#### Parameters

##### Request Headers
| Header | Required | Description | Example |
|--------|----------|-------------|---------|
| `Content-Type` | Yes | Request content type | `application/json` |
| `Accept` | No | Response content type | `application/json` |

##### Request Body Schema
```json
{
  "type": "object",
  "properties": {
    "latitude": {
      "type": "number",
      "minimum": -90,
      "maximum": 90,
      "description": "Latitude in decimal degrees",
      "example": 40.7128
    },
    "longitude": {
      "type": "number",
      "minimum": -180,
      "maximum": 180,
      "description": "Longitude in decimal degrees",
      "example": -74.0060
    },
    "precision": {
      "type": "string",
      "enum": ["HIGH", "MEDIUM", "LOW"],
      "default": "HIGH",
      "description": "Grid cell precision level",
      "example": "HIGH"
    },
    "language": {
      "type": "string",
      "pattern": "^[a-z]{2}$",
      "default": "en",
      "description": "ISO 639-1 language code",
      "example": "en"
    }
  },
  "required": ["latitude", "longitude"]
}
```

##### Example Request
```bash
curl -X POST https://api.example.com/api/v1/saywhere/encode \
  -H "Content-Type: application/json" \
  -d '{
    "latitude": 40.7128,
    "longitude": -74.0060,
    "precision": "HIGH",
    "language": "en"
  }'
```

#### Response Schemas

##### Success Response (200 OK)
```json
{
  "type": "object",
  "properties": {
    "success": {
      "type": "boolean",
      "example": true
    },
    "data": {
      "type": "object",
      "properties": {
        "words": {
          "type": "string",
          "description": "Three words separated by dots",
          "example": "apple.mountain.sunset"
        },
        "coordinates": {
          "type": "object",
          "properties": {
            "latitude": {
              "type": "number",
              "description": "Quantized center point latitude",
              "example": 40.71280
            },
            "longitude": {
              "type": "number",
              "description": "Quantized center point longitude",
              "example": -74.00600
            }
          }
        },
        "bounds": {
          "type": "object",
          "description": "Bounding box of the grid cell",
          "properties": {
            "southwest": {
              "type": "object",
              "properties": {
                "latitude": {"type": "number", "example": 40.71277},
                "longitude": {"type": "number", "example": -74.00603}
              }
            },
            "northeast": {
              "type": "object",
              "properties": {
                "latitude": {"type": "number", "example": 40.71283},
                "longitude": {"type": "number", "example": -74.00597}
              }
            }
          }
        },
        "precision": {
          "type": "string",
          "example": "HIGH"
        },
        "cellSize": {
          "type": "string",
          "description": "Approximate cell dimensions",
          "example": "3m x 3m"
        },
        "language": {
          "type": "string",
          "example": "en"
        }
      }
    },
    "meta": {
      "type": "object",
      "properties": {
        "timestamp": {
          "type": "string",
          "format": "date-time",
          "example": "2025-10-10T12:34:56Z"
        },
        "version": {
          "type": "string",
          "example": "1.0.0"
        }
      }
    }
  }
}
```

##### Error Response (400 Bad Request)
```json
{
  "success": false,
  "error": {
    "code": "INVALID_COORDINATES",
    "message": "Latitude must be between -90 and 90",
    "details": {
      "field": "latitude",
      "value": 100.5,
      "constraint": "range"
    }
  }
}
```

#### Error Responses
| Status Code | Error Code | Description | Example Cause |
|-------------|------------|-------------|---------------|
| 400 | INVALID_COORDINATES | Invalid latitude/longitude | Lat > 90 or < -90 |
| 400 | INVALID_PRECISION | Unknown precision level | precision = "ULTRA" |
| 400 | INVALID_LANGUAGE | Unsupported language code | language = "zz" |
| 429 | RATE_LIMIT_EXCEEDED | Too many requests | > 100 requests/min |
| 500 | INTERNAL_ERROR | Server processing error | Algorithm failure |

---

### 2. Decode Words to Coordinates

#### Endpoint Details
- **Method**: POST
- **Path**: `/api/v1/saywhere/decode`
- **Description**: Converts a 3-word phrase back into geographic coordinates and bounding box

#### Parameters

##### Request Body Schema
```json
{
  "type": "object",
  "properties": {
    "words": {
      "type": "string",
      "pattern": "^[a-z]+\\.[a-z]+\\.[a-z]+$",
      "description": "Three words separated by dots",
      "example": "apple.mountain.sunset"
    },
    "language": {
      "type": "string",
      "pattern": "^[a-z]{2}$",
      "default": "en",
      "description": "ISO 639-1 language code",
      "example": "en"
    }
  },
  "required": ["words"]
}
```

##### Example Request
```bash
curl -X POST https://api.example.com/api/v1/saywhere/decode \
  -H "Content-Type: application/json" \
  -d '{
    "words": "apple.mountain.sunset",
    "language": "en"
  }'
```

#### Response Schemas

##### Success Response (200 OK)
```json
{
  "success": true,
  "data": {
    "coordinates": {
      "latitude": 40.71280,
      "longitude": -74.00600
    },
    "bounds": {
      "southwest": {
        "latitude": 40.71277,
        "longitude": -74.00603
      },
      "northeast": {
        "latitude": 40.71283,
        "longitude": -74.00597
      }
    },
    "precision": "HIGH",
    "cellSize": "3m x 3m",
    "language": "en"
  },
  "meta": {
    "timestamp": "2025-10-10T12:34:56Z",
    "version": "1.0.0"
  }
}
```

##### Error Response (404 Not Found)
```json
{
  "success": false,
  "error": {
    "code": "WORD_NOT_FOUND",
    "message": "One or more words not found in wordlist",
    "details": {
      "invalidWords": ["applezzz"],
      "suggestions": ["apple", "applied", "applies"]
    }
  }
}
```

#### Error Responses
| Status Code | Error Code | Description | Example Cause |
|-------------|------------|-------------|---------------|
| 400 | INVALID_FORMAT | Incorrect word phrase format | "apple-mountain-sunset" |
| 404 | WORD_NOT_FOUND | Word(s) not in wordlist | Typo or invalid word |
| 400 | INVALID_LANGUAGE | Unsupported language | language = "zz" |
| 429 | RATE_LIMIT_EXCEEDED | Too many requests | > 100 requests/min |
| 500 | INTERNAL_ERROR | Server processing error | Decoding failure |

---

### 3. Batch Encode/Decode Operations

#### Endpoint Details
- **Method**: POST
- **Path**: `/api/v1/saywhere/batch`
- **Description**: Process multiple encode or decode operations in a single request (max 100 items)

#### Parameters

##### Request Body Schema
```json
{
  "type": "object",
  "properties": {
    "operations": {
      "type": "array",
      "maxItems": 100,
      "items": {
        "type": "object",
        "properties": {
          "operation": {
            "type": "string",
            "enum": ["encode", "decode"],
            "description": "Operation type"
          },
          "data": {
            "type": "object",
            "description": "Either coordinates or words depending on operation"
          }
        },
        "required": ["operation", "data"]
      }
    },
    "language": {
      "type": "string",
      "default": "en"
    }
  },
  "required": ["operations"]
}
```

##### Example Request
```bash
curl -X POST https://api.example.com/api/v1/saywhere/batch \
  -H "Content-Type: application/json" \
  -d '{
    "operations": [
      {
        "operation": "encode",
        "data": {"latitude": 40.7128, "longitude": -74.0060, "precision": "HIGH"}
      },
      {
        "operation": "decode",
        "data": {"words": "apple.mountain.sunset"}
      },
      {
        "operation": "encode",
        "data": {"latitude": 51.5074, "longitude": -0.1278, "precision": "MEDIUM"}
      }
    ],
    "language": "en"
  }'
```

#### Response Schema

##### Success Response (200 OK)
```json
{
  "success": true,
  "data": {
    "results": [
      {
        "index": 0,
        "success": true,
        "result": {
          "words": "apple.mountain.sunset",
          "coordinates": {"latitude": 40.7128, "longitude": -74.0060}
        }
      },
      {
        "index": 1,
        "success": true,
        "result": {
          "coordinates": {"latitude": 40.7128, "longitude": -74.0060}
        }
      },
      {
        "index": 2,
        "success": false,
        "error": {
          "code": "INVALID_COORDINATES",
          "message": "Latitude out of range"
        }
      }
    ],
    "summary": {
      "total": 3,
      "successful": 2,
      "failed": 1
    }
  },
  "meta": {
    "timestamp": "2025-10-10T12:34:56Z",
    "processingTimeMs": 45
  }
}
```

#### Error Responses
| Status Code | Error Code | Description |
|-------------|------------|-------------|
| 400 | BATCH_TOO_LARGE | More than 100 operations |
| 400 | INVALID_OPERATION | Unknown operation type |
| 429 | RATE_LIMIT_EXCEEDED | Too many requests |
| 500 | INTERNAL_ERROR | Server processing error |

---

### 4. Get Wordlist Metadata

#### Endpoint Details
- **Method**: GET
- **Path**: `/api/v1/saywhere/wordlist`
- **Description**: Retrieve metadata about the current wordlist (version, size, languages)

#### Parameters

##### Query Parameters
| Parameter | Type | Required | Default | Description | Example |
|-----------|------|----------|---------|-------------|---------|
| `language` | string | No | all | Language code or 'all' | `en` |

##### Example Request
```bash
curl -X GET https://api.example.com/api/v1/saywhere/wordlist?language=en
```

#### Response Schema

##### Success Response (200 OK)
```json
{
  "success": true,
  "data": {
    "wordlists": [
      {
        "language": "en",
        "languageName": "English",
        "version": "1.0.0",
        "wordCount": 10000,
        "updatedAt": "2025-10-10T00:00:00Z",
        "characteristics": {
          "minWordLength": 3,
          "maxWordLength": 15,
          "avgWordLength": 6.2,
          "phoneticDistinctness": "high"
        }
      }
    ],
    "encodingSpace": {
      "totalCombinations": "1000000000000",
      "earthCoverage": "100%",
      "precisionLevels": {
        "HIGH": "3m x 3m",
        "MEDIUM": "10m x 10m",
        "LOW": "100m x 100m"
      }
    }
  },
  "meta": {
    "timestamp": "2025-10-10T12:34:56Z",
    "apiVersion": "1.0.0"
  }
}
```

---

## 🔐 Security Requirements

### Authentication
- **Type**: None (public API)
- **Future**: Optional API key authentication for higher rate limits

### Authorization
- **Public Access**: All endpoints publicly accessible
- **Rate Limiting**: IP-based throttling

### Rate Limiting
| Tier | Requests/Minute | Burst Limit | Notes |
|------|-----------------|-------------|-------|
| Anonymous | 100 | 150 | Default for all users |
| Authenticated (future) | 1000 | 1500 | Requires API key |
| Premium (future) | 10000 | 15000 | Paid tier |

### Data Validation
- **Input Sanitization**: Validate all coordinate and word inputs
- **SQL Injection Prevention**: Use parameterized queries (though minimal DB access)
- **XSS Prevention**: Sanitize all string outputs
- **Request Size Limits**: Max 1MB request body

## 📊 Performance Requirements

### Response Time Targets
| Operation | p50 | p95 | p99 |
|-----------|-----|-----|-----|
| Single Encode | < 20ms | < 50ms | < 100ms |
| Single Decode | < 20ms | < 50ms | < 100ms |
| Batch (10 items) | < 100ms | < 200ms | < 400ms |
| Batch (100 items) | < 500ms | < 1000ms | < 2000ms |

### Throughput
- **Target RPS**: 1000+ requests per second per instance
- **Concurrent Users**: 10,000+ simultaneous users
- **Batch Processing**: 100 operations per batch

### Caching Strategy
- **Wordlist Cache**: Loaded in memory at startup (never expires)
- **Response Caching**: Not needed (algorithm fast enough)
- **CDN**: Optional for static wordlist downloads

## 🧪 Testing Strategy

### Unit Tests
- [ ] Request validation for all parameters
- [ ] Error handling for invalid inputs
- [ ] Response schema validation
- [ ] Edge cases (poles, date line, equator)

### Integration Tests
- [ ] Full encode → decode roundtrip tests
- [ ] Batch processing with mixed operations
- [ ] Rate limiting enforcement
- [ ] Error response consistency

### Performance Tests
- [ ] Load test: 1000 RPS sustained for 5 minutes
- [ ] Stress test: Find breaking point (10,000+ RPS)
- [ ] Batch processing: 100 operations per request
- [ ] Concurrent user simulation: 10,000 users

### Security Tests
- [ ] Rate limit bypass attempts
- [ ] SQL injection attempts (minimal surface area)
- [ ] XSS payload injection
- [ ] Request flooding

## 📈 Monitoring & Observability

### Metrics to Track
- **Request Metrics**:
  - Total requests per endpoint (encode, decode, batch)
  - Request rate (requests per second)
  - Response times (p50, p95, p99)
- **Error Metrics**:
  - Error rate by status code
  - Error rate by error type (INVALID_COORDINATES, WORD_NOT_FOUND, etc.)
- **Business Metrics**:
  - Most frequently encoded locations (heatmap)
  - Popular precision levels
  - Language distribution

### Logging Requirements
- **Access Logs**: Request method, path, status, response time (INFO level)
- **Error Logs**: Full error context, stack trace (ERROR level)
- **Performance Logs**: Slow requests > 100ms (WARN level)
- **Audit Logs**: Rate limit violations (WARN level)

### Alerting Rules
- **Error Rate**: > 5% for 5 minutes → Page on-call
- **Response Time**: p95 > 100ms for 10 minutes → Alert team
- **Service Availability**: < 99% uptime over 1 hour → Page on-call
- **Rate Limit Abuse**: Single IP > 1000 requests/min → Alert security

## 🔗 Dependencies

### Internal Dependencies
- **Models**: MODEL-004 (SayWhere Data Model)
- **Services**: SayWhereService (encoding/decoding logic)
- **Middleware**: Rate limiting, CORS, logging

### External Dependencies
- **None**: Fully self-contained service

## 📚 Related Specifications

### Traceability Links
- **Features**: SPEC-002 (SayWhere Coordinate Encoder)
- **Models**: MODEL-004 (SayWhere Data Model)
- **Implementation**: IMPL-005 (SayWhere Implementation Plan)
- **Architecture**: ADR-001 (Spatial Hashing Algorithm)

## 📋 Implementation Checklist

### Development Phase
- [ ] Implement encode endpoint handler
- [ ] Implement decode endpoint handler
- [ ] Implement batch processing endpoint
- [ ] Implement wordlist metadata endpoint
- [ ] Add request/response validation (Pydantic)
- [ ] Add rate limiting middleware
- [ ] Implement error handling
- [ ] Add logging and metrics

### Testing Phase
- [ ] Unit tests for all endpoints
- [ ] Integration tests for roundtrip operations
- [ ] Performance benchmarking
- [ ] Load testing (1000 RPS)
- [ ] Security testing (rate limits, injections)

### Documentation Phase
- [ ] Generate OpenAPI specification
- [ ] Write API usage guide
- [ ] Create code examples (Python, JavaScript, curl)
- [ ] Document error codes and resolutions

### Deployment Phase
- [ ] Deploy to staging environment
- [ ] Configure rate limiting
- [ ] Set up monitoring and alerts
- [ ] Production deployment
- [ ] Load balancer configuration

## 📝 Notes & Considerations

### Design Decisions
1. **POST for Both Operations**: Even though decode could be GET, POST prevents URL length issues and keeps API consistent
2. **Dot Separator**: User-friendly and URL-safe (e.g., `apple.mountain.sunset`)
3. **Batch Endpoint**: Single unified endpoint for both encode/decode batches
4. **No Authentication**: Public utility service, rate limiting sufficient for abuse prevention

### Future Enhancements
- GET endpoint for simple encode/decode (query params)
- WebSocket support for real-time location streaming
- GraphQL API for flexible querying
- Voice API integration (speech-to-words)
- Bulk download of wordlist for offline use

### Known Limitations
- Maximum 100 items per batch request
- Rate limiting may block legitimate high-volume users
- No support for custom wordlists (fixed per version)

### API Versioning Strategy
- Current version: v1 (e.g., `/api/v1/geowords/...`)
- Breaking changes require new major version
- Backward compatibility maintained within major version
