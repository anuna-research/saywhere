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

### Base URL Structure
All endpoints follow the pattern: `https://api.example.com/api/v1/saywhere/`

### Content Negotiation
The API supports multiple response formats via the `Accept` header:
- `application/json` (default)
- `application/geo+json` (GeoJSON format for geographic data)
- `application/ld+json` (JSON-LD with linked data context)

### Hypermedia & HATEOAS
All responses include hypermedia links following [RFC 8288](https://tools.ietf.org/html/rfc8288) and [IANA Link Relations](https://www.iana.org/assignments/link-relations/link-relations.xhtml) standards.

---

### 0. API Root (Self-Describing Endpoint)

#### Endpoint Details
- **Method**: GET
- **Path**: `/api/v1/saywhere/`
- **Description**: Provides API discovery information, listing all available operations and their capabilities

#### Parameters

##### Request Headers
| Header | Required | Description | Example |
|--------|----------|-------------|---------|
| `Accept` | No | Response content type | `application/json` |

##### Example Request
```bash
curl -X GET https://api.example.com/api/v1/saywhere/
```

#### Response Schema

##### Success Response (200 OK)
```json
{
  "@context": "https://www.w3.org/ns/hydra/context.jsonld",
  "@id": "/api/v1/saywhere/",
  "@type": "ApiDocumentation",
  "title": "SayWhere API",
  "description": "Geographic coordinate to memorable word phrase conversion",
  "version": "1.0.0",
  "entrypoint": "/api/v1/saywhere/",
  "links": [
    {
      "rel": "self",
      "href": "/api/v1/saywhere/",
      "type": "application/json",
      "title": "API Root"
    },
    {
      "rel": "service-doc",
      "href": "/api/v1/saywhere/openapi.json",
      "type": "application/openapi+json",
      "title": "OpenAPI Specification"
    },
    {
      "rel": "service-desc",
      "href": "/api/v1/saywhere/openapi.yaml",
      "type": "application/openapi+yaml",
      "title": "OpenAPI Specification (YAML)"
    },
    {
      "rel": "about",
      "href": "https://docs.example.com/saywhere",
      "type": "text/html",
      "title": "API Documentation"
    }
  ],
  "operations": [
    {
      "name": "encode",
      "method": "GET",
      "path": "/api/v1/saywhere/encode",
      "description": "Convert coordinates to word phrase",
      "expects": "Coordinates",
      "returns": "WordPhrase"
    },
    {
      "name": "decode",
      "method": "GET",
      "path": "/api/v1/saywhere/decode",
      "description": "Convert word phrase to coordinates",
      "expects": "WordPhrase",
      "returns": "Coordinates"
    },
    {
      "name": "batch",
      "method": "POST",
      "path": "/api/v1/saywhere/batch",
      "description": "Process multiple encode/decode operations",
      "expects": "BatchRequest",
      "returns": "BatchResponse"
    },
    {
      "name": "wordlist",
      "method": "GET",
      "path": "/api/v1/saywhere/wordlist",
      "description": "Retrieve wordlist metadata",
      "returns": "WordlistMetadata"
    }
  ],
  "supportedFormats": [
    "application/json",
    "application/geo+json",
    "application/ld+json"
  ],
  "supportedLanguages": ["en", "es", "fr", "de"],
  "features": {
    "hierarchicalPhrases": true,
    "variableLength": "1-6 words",
    "altitudeSupport": true,
    "terminalChecksum": true,
    "checksumAlgorithms": ["crc8", "simple-additive"],
    "errorDetection": {
      "perWordParity": "LSB parity (automatic)",
      "terminalChecksum": "Optional 32-word vocabulary (96.9% error detection)",
      "twoLayerValidation": true
    }
  },
  "rateLimit": {
    "anonymous": {
      "requests": 100,
      "period": "minute"
    }
  }
}
```

---

### 0.1. OpenAPI Specification Endpoint

#### Endpoint Details
- **Method**: GET
- **Path**: `/api/v1/saywhere/openapi.json` or `/api/v1/saywhere/openapi.yaml`
- **Description**: Returns the complete OpenAPI 3.1 specification for the API

##### Example Request
```bash
curl -X GET https://api.example.com/api/v1/saywhere/openapi.json
```

#### Response
Returns a complete OpenAPI 3.1.0 specification document describing all endpoints, schemas, and examples.

---

### 1. Encode Coordinates to Words

#### Endpoint Details
- **Method**: GET
- **Path**: `/api/v1/saywhere/encode`
- **Description**: Converts geographic coordinates (latitude, longitude) into a deterministic 3-word phrase
- **Idempotent**: Yes
- **Cacheable**: Yes (public, max-age=31536000)

#### Parameters

##### Request Headers
| Header | Required | Description | Example |
|--------|----------|-------------|---------|
| `Accept` | No | Response content type | `application/json`, `application/geo+json` |

##### Query Parameters
| Parameter | Type | Required | Default | Description | Constraints | Example |
|-----------|------|----------|---------|-------------|-------------|---------|
| `lat` | number | Yes | - | Latitude in decimal degrees | -90 to 90 | `40.7128` |
| `lon` | number | Yes | - | Longitude in decimal degrees | -180 to 180 | `-74.0060` |
| `words` | integer | No | `3` | Number of words in phrase (hierarchical precision) | 1-6 | `3` |
| `lang` | string | No | `en` | ISO 639-1 language code | 2-letter code | `en` |
| `alt` | integer | No | - | Altitude in units (unitless, see RFC Section 9.1) | -1000 to 10000 | `20` |
| `checksum` | boolean | No | `false` | Append terminal checksum word for phrase validation | true/false | `true` |

**Precision Note**: The `words` parameter determines spatial precision following RFC-SAYWHERE-001 Section 3.2.2:
- `words=1`: ~900km (city/large region)
- `words=2`: ~28km (city/district)
- `words=3`: ~900m (neighborhood) - **Default**
- `words=4`: ~27m (building/street)
- `words=5`: ~90cm (precise position/room)
- `words=6`: ~2.7cm (sub-meter precision)

**Altitude Note**: Per RFC Section 9.1, altitude is expressed as unitless integers. The API uses a configurable step size:
- **Default step size**: 3.0 meters
- Example: `alt=20` represents 20 units × 3.0m = 60.0 meters
- Range: -1000 to 10000 units (−3000m to +30000m with 3.0m steps)
- Configuration is documented in API metadata and responses

**Terminal Checksum Note**: Per RFC Section 10, an optional terminal checksum word MAY be appended to phrases for phrase-level error detection:
- **32-word vocabulary**: Colors (red, blue, green, etc.) and animals (cat, dog, fox, etc.) - distinct from BIP-39 location words
- **Two-layer error detection**: Per-word LSB parity (automatic) + optional terminal checksum (whole phrase validation)
- **CRC-8 algorithm**: Primary method for computational systems (96.9% error detection rate)
- **Hand-calculable fallback**: Simple additive algorithm for emergency field verification
- **Use case**: Critical for emergency response, radio communication, and noisy transmission channels
- Example: `apple.mountain.sunset` → `apple.mountain.sunset.red` (where "red" validates the entire phrase)

##### Example Requests
```bash
# Basic request (3 words, neighborhood precision ~900m)
curl -X GET 'https://api.example.com/api/v1/saywhere/encode?lat=40.7128&lon=-74.0060'

# City-level (2 words, ~28km)
curl -X GET 'https://api.example.com/api/v1/saywhere/encode?lat=40.7128&lon=-74.0060&words=2'

# Building-level (4 words, ~27m)
curl -X GET 'https://api.example.com/api/v1/saywhere/encode?lat=40.7128&lon=-74.0060&words=4&lang=en'

# With altitude (3D positioning - 20 units = 60m with default 3.0m steps)
curl -X GET 'https://api.example.com/api/v1/saywhere/encode?lat=40.7128&lon=-74.0060&alt=20'

# With terminal checksum for error detection
curl -X GET 'https://api.example.com/api/v1/saywhere/encode?lat=40.7128&lon=-74.0060&checksum=true'

# With both altitude and checksum
curl -X GET 'https://api.example.com/api/v1/saywhere/encode?lat=40.7128&lon=-74.0060&alt=20&checksum=true'

# Request GeoJSON format
curl -X GET 'https://api.example.com/api/v1/saywhere/encode?lat=40.7128&lon=-74.0060' \
  -H "Accept: application/geo+json"
```

#### Response Schemas

##### Success Response (200 OK) - application/json
```json
{
  "@context": "https://schema.org",
  "@type": "Place",
  "identifier": {
    "@type": "PropertyValue",
    "propertyID": "saywhere",
    "value": "apple.mountain.sunset"
  },
  "words": "apple.mountain.sunset",
  "wordCount": 3,
  "checksumWord": null,
  "hasChecksum": false,
  "geo": {
    "@type": "GeoCoordinates",
    "latitude": 40.71280,
    "longitude": -74.00600
  },
  "bounds": {
    "@type": "GeoShape",
    "box": "40.71277,-74.00603 40.71283,-74.00597"
  },
  "precisionMeters": "~900m",
  "geohash": "dr5reg",
  "language": "en",
  "hierarchical": [
    {
      "words": "apple",
      "wordCount": 1,
      "precision": "~900km",
      "href": "/api/v1/saywhere/decode?words=apple"
    },
    {
      "words": "apple.mountain",
      "wordCount": 2,
      "precision": "~28km",
      "href": "/api/v1/saywhere/decode?words=apple.mountain"
    },
    {
      "words": "apple.mountain.sunset",
      "wordCount": 3,
      "precision": "~900m",
      "href": "/api/v1/saywhere/decode?words=apple.mountain.sunset"
    }
  ],
  "links": [
    {
      "rel": "self",
      "href": "/api/v1/saywhere/encode?lat=40.7128&lon=-74.0060&words=3&lang=en",
      "type": "application/json",
      "title": "This resource"
    },
    {
      "rel": "alternate",
      "href": "/api/v1/saywhere/encode?lat=40.7128&lon=-74.0060&words=3&lang=en",
      "type": "application/geo+json",
      "title": "GeoJSON representation"
    },
    {
      "rel": "related",
      "href": "/api/v1/saywhere/decode?words=apple.mountain.sunset&lang=en",
      "type": "application/json",
      "title": "Decode this word phrase"
    },
    {
      "rel": "up",
      "href": "/api/v1/saywhere/decode?words=apple.mountain&lang=en",
      "type": "application/json",
      "title": "Parent region (less precise)"
    },
    {
      "rel": "collection",
      "href": "/api/v1/saywhere/",
      "type": "application/json",
      "title": "API root"
    }
  ],
  "meta": {
    "timestamp": "2025-10-10T12:34:56Z",
    "apiVersion": "1.0.0",
    "rfc": "RFC-SAYWHERE-001",
    "encoding": "hierarchical",
    "cacheControl": "public, max-age=31536000, immutable"
  }
}
```

##### Success Response with Terminal Checksum (200 OK) - application/json
```json
{
  "@context": "https://schema.org",
  "@type": "Place",
  "identifier": {
    "@type": "PropertyValue",
    "propertyID": "saywhere",
    "value": "apple.mountain.sunset.red"
  },
  "words": "apple.mountain.sunset.red",
  "locationWords": "apple.mountain.sunset",
  "wordCount": 3,
  "checksumWord": "red",
  "hasChecksum": true,
  "checksumAlgorithm": "crc8",
  "checksumValid": true,
  "geo": {
    "@type": "GeoCoordinates",
    "latitude": 40.71280,
    "longitude": -74.00600
  },
  "bounds": {
    "@type": "GeoShape",
    "box": "40.71277,-74.00603 40.71283,-74.00597"
  },
  "precisionMeters": "~900m",
  "geohash": "dr5reg",
  "language": "en",
  "hierarchical": [
    {
      "words": "apple",
      "wordCount": 1,
      "precision": "~900km",
      "href": "/api/v1/saywhere/decode?words=apple"
    },
    {
      "words": "apple.mountain",
      "wordCount": 2,
      "precision": "~28km",
      "href": "/api/v1/saywhere/decode?words=apple.mountain"
    },
    {
      "words": "apple.mountain.sunset",
      "wordCount": 3,
      "precision": "~900m",
      "href": "/api/v1/saywhere/decode?words=apple.mountain.sunset"
    }
  ],
  "links": [
    {
      "rel": "self",
      "href": "/api/v1/saywhere/encode?lat=40.7128&lon=-74.0060&words=3&lang=en&checksum=true",
      "type": "application/json",
      "title": "This resource"
    },
    {
      "rel": "related",
      "href": "/api/v1/saywhere/decode?words=apple.mountain.sunset.red&lang=en",
      "type": "application/json",
      "title": "Decode this validated phrase"
    },
    {
      "rel": "collection",
      "href": "/api/v1/saywhere/",
      "type": "application/json",
      "title": "API root"
    }
  ],
  "meta": {
    "timestamp": "2025-10-10T12:34:56Z",
    "apiVersion": "1.0.0",
    "rfc": "RFC-SAYWHERE-001",
    "encoding": "hierarchical",
    "cacheControl": "public, max-age=31536000, immutable"
  }
}
```

##### Success Response (200 OK) - application/geo+json
```json
{
  "type": "Feature",
  "id": "saywhere:apple.mountain.sunset",
  "geometry": {
    "type": "Point",
    "coordinates": [-74.00600, 40.71280]
  },
  "bbox": [-74.00603, 40.71277, -74.00597, 40.71283],
  "properties": {
    "saywhere": "apple.mountain.sunset",
    "precision": "HIGH",
    "cellSize": "3m x 3m",
    "language": "en",
    "title": "apple.mountain.sunset"
  },
  "links": [
    {
      "rel": "self",
      "href": "/api/v1/saywhere/encode?lat=40.7128&lon=-74.0060&precision=HIGH&lang=en",
      "type": "application/geo+json"
    },
    {
      "rel": "alternate",
      "href": "/api/v1/saywhere/encode?lat=40.7128&lon=-74.0060&precision=HIGH&lang=en",
      "type": "application/json"
    },
    {
      "rel": "related",
      "href": "/api/v1/saywhere/decode?words=apple.mountain.sunset&lang=en",
      "type": "application/json",
      "title": "Decode"
    }
  ]
}
```

##### Error Response (400 Bad Request) - RFC 7807 Problem Details
```json
{
  "type": "https://api.example.com/problems/invalid-coordinates",
  "title": "Invalid Coordinates",
  "status": 400,
  "detail": "Latitude must be between -90 and 90",
  "instance": "/api/v1/saywhere/encode?lat=100.5&lon=-74.0060",
  "invalidParams": [
    {
      "name": "lat",
      "value": 100.5,
      "reason": "Latitude out of valid range (-90 to 90)"
    }
  ],
  "links": [
    {
      "rel": "about",
      "href": "https://docs.example.com/saywhere/errors#invalid-coordinates",
      "title": "Error documentation"
    }
  ]
}
```

#### Error Responses
All errors follow [RFC 7807 Problem Details](https://tools.ietf.org/html/rfc7807) format with `Content-Type: application/problem+json`.

| Status Code | Problem Type | Title | Example Cause |
|-------------|--------------|-------|---------------|
| 400 | `invalid-coordinates` | Invalid Coordinates | Lat > 90 or < -90, Lon > 180 or < -180 |
| 400 | `invalid-precision` | Invalid Precision | precision = "ULTRA" |
| 400 | `invalid-language` | Unsupported Language | lang = "zz" |
| 400 | `missing-parameter` | Missing Required Parameter | lat or lon not provided |
| 400 | `invalid-altitude` | Invalid Altitude | Altitude outside range (-1000 to 10000) |
| 429 | `rate-limit-exceeded` | Rate Limit Exceeded | > 100 requests/min |
| 500 | `internal-error` | Internal Server Error | Algorithm failure |

##### Response Headers
```
Content-Type: application/problem+json
Cache-Control: no-cache
```

---

### 2. Decode Words to Coordinates

#### Endpoint Details
- **Method**: GET
- **Path**: `/api/v1/saywhere/decode`
- **Description**: Converts a hierarchical word phrase (1-6 words) or URN back into geographic coordinates and bounding box. Automatically detects and validates optional terminal checksum if present.
- **Idempotent**: Yes
- **Cacheable**: Yes (public, max-age=31536000)
- **URN Support**: Accepts both plain phrases and RFC-compliant URNs (RFC Section 10)
- **Checksum Validation**: Automatically detects terminal checksum words (32-word color/animal vocabulary) and validates phrase integrity using CRC-8 (primary) or simple additive (fallback) algorithms

#### Parameters

##### Request Headers
| Header | Required | Description | Example |
|--------|----------|-------------|---------|
| `Accept` | No | Response content type | `application/json`, `application/geo+json` |

##### Query Parameters
| Parameter | Type | Required | Default | Description | Constraints | Example |
|-----------|------|----------|---------|-------------|-------------|---------|
| `words` | string | Yes | - | Variable-length phrase or URN | 1-6 words, dot-separated | `apple.mountain.sunset` |
| `lang` | string | No | `en` | ISO 639-1 language code | 2-letter code | `en` |

**Format Support**:
- **Plain phrases**: `apple`, `apple.mountain`, `apple.mountain.sunset` (1-6 words)
- **With terminal checksum**: `apple.mountain.sunset.red` (checksum word from 32-word vocabulary)
- **URN format**: `urn:saywhere:en:apple.mountain.sunset` (RFC Section 10)
- **URN with checksum**: `urn:saywhere:en:apple.mountain.sunset.red`
- **With altitude**: `apple.mountain.sunset:20` or `urn:saywhere:en:apple.mountain.sunset:20`
- **With checksum and altitude**: `apple.mountain.sunset.red:20` or `urn:saywhere:en:apple.mountain.sunset.red:20`

**Checksum Detection**: The decoder automatically identifies terminal checksum words by checking if the last word belongs to the 32-word checksum vocabulary (colors: red, blue, green, yellow, orange, purple, pink, brown, black, white, gray, silver, gold, bronze, cyan, magenta; animals: cat, dog, fox, bear, lion, wolf, eagle, hawk, deer, fish, frog, snake, owl, crow, seal, whale). These words never appear in the BIP-39 location wordlist, enabling unambiguous detection.

##### Example Requests
```bash
# Basic decode (3 words)
curl -X GET 'https://api.example.com/api/v1/saywhere/decode?words=apple.mountain.sunset'

# Variable precision (1 word for region)
curl -X GET 'https://api.example.com/api/v1/saywhere/decode?words=apple'

# Using URN format
curl -X GET 'https://api.example.com/api/v1/saywhere/decode?words=urn:saywhere:en:apple.mountain.sunset'

# With terminal checksum (automatic validation)
curl -X GET 'https://api.example.com/api/v1/saywhere/decode?words=apple.mountain.sunset.red'

# With altitude
curl -X GET 'https://api.example.com/api/v1/saywhere/decode?words=apple.mountain.sunset:20&lang=en'

# With both checksum and altitude
curl -X GET 'https://api.example.com/api/v1/saywhere/decode?words=apple.mountain.sunset.red:20'

# Request GeoJSON format
curl -X GET 'https://api.example.com/api/v1/saywhere/decode?words=apple.mountain.sunset' \
  -H "Accept: application/geo+json"
```

#### Response Schemas

##### Success Response (200 OK) - application/json
```json
{
  "@context": "https://schema.org",
  "@type": "Place",
  "identifier": {
    "@type": "PropertyValue",
    "propertyID": "saywhere",
    "value": "apple.mountain.sunset"
  },
  "words": "apple.mountain.sunset",
  "wordCount": 3,
  "checksumWord": null,
  "hasChecksum": false,
  "checksumValid": null,
  "urn": "urn:saywhere:en:apple.mountain.sunset",
  "geo": {
    "@type": "GeoCoordinates",
    "latitude": 40.71280,
    "longitude": -74.00600
  },
  "bounds": {
    "@type": "GeoShape",
    "box": "40.71277,-74.00603 40.71283,-74.00597"
  },
  "precisionMeters": "~900m",
  "geohash": "dr5reg",
  "language": "en",
  "hierarchical": {
    "level": 3,
    "parent": {
      "words": "apple.mountain",
      "href": "/api/v1/saywhere/decode?words=apple.mountain"
    },
    "children": {
      "available": true,
      "precision": "~27m",
      "example": "apple.mountain.sunset.river"
    }
  },
  "links": [
    {
      "rel": "self",
      "href": "/api/v1/saywhere/decode?words=apple.mountain.sunset&lang=en",
      "type": "application/json",
      "title": "This resource"
    },
    {
      "rel": "alternate",
      "href": "/api/v1/saywhere/decode?words=apple.mountain.sunset&lang=en",
      "type": "application/geo+json",
      "title": "GeoJSON representation"
    },
    {
      "rel": "related",
      "href": "/api/v1/saywhere/encode?lat=40.7128&lon=-74.0060&words=3&lang=en",
      "type": "application/json",
      "title": "Encode these coordinates"
    },
    {
      "rel": "up",
      "href": "/api/v1/saywhere/decode?words=apple.mountain&lang=en",
      "type": "application/json",
      "title": "Parent region (less precise)"
    },
    {
      "rel": "collection",
      "href": "/api/v1/saywhere/",
      "type": "application/json",
      "title": "API root"
    }
  ],
  "meta": {
    "timestamp": "2025-10-10T12:34:56Z",
    "apiVersion": "1.0.0",
    "rfc": "RFC-SAYWHERE-001",
    "encoding": "hierarchical",
    "cacheControl": "public, max-age=31536000, immutable"
  }
}
```

##### Success Response with Valid Checksum (200 OK) - application/json
```json
{
  "@context": "https://schema.org",
  "@type": "Place",
  "identifier": {
    "@type": "PropertyValue",
    "propertyID": "saywhere",
    "value": "apple.mountain.sunset.red"
  },
  "words": "apple.mountain.sunset.red",
  "locationWords": "apple.mountain.sunset",
  "wordCount": 3,
  "checksumWord": "red",
  "hasChecksum": true,
  "checksumValid": true,
  "checksumAlgorithm": "crc8",
  "urn": "urn:saywhere:en:apple.mountain.sunset.red",
  "geo": {
    "@type": "GeoCoordinates",
    "latitude": 40.71280,
    "longitude": -74.00600
  },
  "bounds": {
    "@type": "GeoShape",
    "box": "40.71277,-74.00603 40.71283,-74.00597"
  },
  "precisionMeters": "~900m",
  "geohash": "dr5reg",
  "language": "en",
  "hierarchical": {
    "level": 3,
    "parent": {
      "words": "apple.mountain",
      "href": "/api/v1/saywhere/decode?words=apple.mountain"
    },
    "children": {
      "available": true,
      "precision": "~27m",
      "example": "apple.mountain.sunset.river"
    }
  },
  "links": [
    {
      "rel": "self",
      "href": "/api/v1/saywhere/decode?words=apple.mountain.sunset.red&lang=en",
      "type": "application/json",
      "title": "This resource"
    },
    {
      "rel": "related",
      "href": "/api/v1/saywhere/encode?lat=40.7128&lon=-74.0060&words=3&lang=en&checksum=true",
      "type": "application/json",
      "title": "Encode these coordinates"
    },
    {
      "rel": "collection",
      "href": "/api/v1/saywhere/",
      "type": "application/json",
      "title": "API root"
    }
  ],
  "meta": {
    "timestamp": "2025-10-10T12:34:56Z",
    "apiVersion": "1.0.0",
    "rfc": "RFC-SAYWHERE-001",
    "encoding": "hierarchical",
    "cacheControl": "public, max-age=31536000, immutable"
  }
}
```

##### Success Response (200 OK) - application/geo+json
```json
{
  "type": "Feature",
  "id": "urn:saywhere:en:apple.mountain.sunset",
  "geometry": {
    "type": "Point",
    "coordinates": [-74.00600, 40.71280]
  },
  "bbox": [-74.00603, 40.71277, -74.00597, 40.71283],
  "properties": {
    "saywhere": "apple.mountain.sunset",
    "wordCount": 3,
    "precisionMeters": "~900m",
    "geohash": "dr5reg",
    "language": "en",
    "title": "apple.mountain.sunset"
  },
  "links": [
    {
      "rel": "self",
      "href": "/api/v1/saywhere/decode?words=apple.mountain.sunset",
      "type": "application/geo+json"
    },
    {
      "rel": "up",
      "href": "/api/v1/saywhere/decode?words=apple.mountain",
      "type": "application/geo+json",
      "title": "Parent region"
    }
  ]
}
```

##### Error Response (404 Not Found) - RFC 7807 Problem Details
```json
{
  "type": "https://api.example.com/problems/word-not-found",
  "title": "Word Not Found",
  "status": 404,
  "detail": "One or more words not found in wordlist",
  "instance": "/api/v1/saywhere/decode?words=applezzz.mountain.sunset",
  "invalidWords": ["applezzz"],
  "suggestions": ["apple", "applied", "applies"],
  "links": [
    {
      "rel": "about",
      "href": "https://docs.example.com/saywhere/errors#word-not-found",
      "title": "Error documentation"
    }
  ]
}
```

##### Error Response (400 Bad Request) - Checksum Validation Failed
```json
{
  "type": "https://api.example.com/problems/checksum-validation-failed",
  "title": "Terminal Checksum Validation Failed",
  "status": 400,
  "detail": "Terminal checksum word does not match computed value. Phrase may have transmission errors.",
  "instance": "/api/v1/saywhere/decode?words=apple.mountain.sunset.blue",
  "invalidParams": [
    {
      "name": "words",
      "reason": "Terminal checksum validation failed"
    }
  ],
  "checksumDetails": {
    "locationWords": ["apple", "mountain", "sunset"],
    "providedChecksum": "blue",
    "expectedChecksum": "red",
    "algorithm": "crc8",
    "fallbackAttempted": true
  },
  "suggestions": [
    "Verify the phrase was transmitted correctly",
    "Request the sender to repeat the location phrase",
    "Check for word substitution, omission, or transposition errors"
  ],
  "links": [
    {
      "rel": "about",
      "href": "https://docs.example.com/saywhere/errors#checksum-validation-failed",
      "title": "Error documentation"
    }
  ]
}
```

#### Error Responses
All errors follow [RFC 7807 Problem Details](https://tools.ietf.org/html/rfc7807) format with `Content-Type: application/problem+json`.

| Status Code | Problem Type | Title | Example Cause |
|-------------|--------------|-------|---------------|
| 400 | `invalid-format` | Invalid Format | "apple-mountain-sunset" (wrong separator) |
| 400 | `invalid-word-count` | Invalid Word Count | 0 words or > 6 words |
| 404 | `word-not-found` | Word Not Found | Typo or word not in wordlist |
| 400 | `invalid-language` | Unsupported Language | lang = "zz" |
| 400 | `invalid-urn` | Invalid URN Format | Malformed URN string |
| 400 | `checksum-validation-failed` | Terminal Checksum Validation Failed | Provided checksum doesn't match computed value |
| 400 | `parity-check-failed` | Word Parity Check Failed | LSB parity bit validation failed for one or more words |
| 429 | `rate-limit-exceeded` | Rate Limit Exceeded | > 100 requests/min |
| 500 | `internal-error` | Internal Server Error | Decoding failure |

##### Response Headers
```
Content-Type: application/problem+json
Cache-Control: no-cache
```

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
    "checksumWordlist": {
      "version": "1.0.0",
      "wordCount": 32,
      "vocabulary": [
        "red", "blue", "green", "yellow", "orange", "purple", "pink", "brown",
        "black", "white", "gray", "silver", "gold", "bronze", "cyan", "magenta",
        "cat", "dog", "fox", "bear", "lion", "wolf", "eagle", "hawk",
        "deer", "fish", "frog", "snake", "owl", "crow", "seal", "whale"
      ],
      "categories": {
        "colors": 16,
        "animals": 16
      },
      "algorithms": {
        "primary": "crc8",
        "fallback": "simple-additive"
      },
      "errorDetection": {
        "crc8Distribution": "chi-square: 18.85 (near-uniform)",
        "crc8ErrorRate": "96.9%",
        "simpleDistribution": "chi-square: 404 (acceptable)",
        "simpleErrorRate": "96.5%"
      }
    },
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
- [ ] Terminal checksum computation (CRC-8 and simple additive)
- [ ] Checksum validation (valid and invalid cases)
- [ ] Checksum detection (automatic identification of checksum words)
- [ ] Per-word LSB parity validation

### Integration Tests
- [ ] Full encode → decode roundtrip tests
- [ ] Encode with checksum → decode with validation roundtrip
- [ ] Batch processing with mixed operations
- [ ] Rate limiting enforcement
- [ ] Error response consistency
- [ ] Checksum error detection (word substitution, omission, transposition)
- [ ] Fallback from CRC-8 to simple additive algorithm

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
  - Checksum usage rate (encode with checksum vs without)
  - Checksum validation success/failure rate
  - Error detection rate (phrases caught by checksum validation)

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
5. **Optional Terminal Checksum**: Two-layer error detection (per-word LSB parity + optional terminal checksum) provides robust validation for critical applications while maintaining simplicity for casual use
6. **Automatic Checksum Detection**: Decoder automatically detects checksum words from distinct 32-word vocabulary (colors/animals), eliminating need for explicit checksum flags
7. **Dual Checksum Algorithms**: CRC-8 for computational systems (96.9% error detection), hand-calculable fallback for emergency field verification without devices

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
