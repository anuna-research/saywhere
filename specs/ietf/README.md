# SayWhere IETF Internet-Draft

This directory contains the IETF Internet-Draft for the SayWhere Geocoding System.

## Files

- `draft-saywhere-geocoding-00.md` - The internet draft in kramdown-rfc Markdown format

## Document Information

- **Title**: SayWhere Geocoding System: Human-Memorable Geographic Coordinates
- **Abbreviation**: SayWhere Geocoding
- **Document Name**: draft-saywhere-geocoding-00
- **Category**: Informational
- **Submission Type**: Independent Submission
- **Status**: Initial Draft (Version 00)
- **Published Draft**: https://www.ietf.org/archive/id/draft-saywhere-geocoding-00.txt

## Building the Draft

The draft is written in [kramdown-rfc](https://github.com/cabo/kramdown-rfc) Markdown format. You can convert it to various formats using the following methods:

### Using IETF Author Tools (Recommended)

1. Visit the [IETF Author Tools web service](https://author-tools.ietf.org)
2. Upload `draft-saywhere-geocoding-00.md`
3. Select your desired output format (TXT, HTML, XML, PDF)
4. Download the generated files

### Using kramdown-rfc Locally

Install kramdown-rfc:

```bash
gem install kramdown-rfc
```

Generate XML:

```bash
kramdown-rfc2629 draft-saywhere-geocoding-00.md > draft-saywhere-geocoding-00.xml
```

Generate text version:

```bash
xml2rfc --text draft-saywhere-geocoding-00.xml
```

Generate HTML version:

```bash
xml2rfc --html draft-saywhere-geocoding-00.xml
```

### Using Docker (No Installation Required)

```bash
docker run -v $(pwd):/data ghcr.io/ietf-tools/xml2rfc-docker:latest \
  xml2rfc --text /data/draft-saywhere-geocoding-00.xml
```

## Validation

Validate the draft before submission:

```bash
# Validate XML output
xml2rfc --validate draft-saywhere-geocoding-00.xml

# Or use the online validator
# https://author-tools.ietf.org/iddiff
```

## Submitting the Draft

1. Generate the text version (.txt) from the Markdown source
2. Verify all required sections are present:
   - Abstract
   - Status of This Memo (auto-generated)
   - Copyright Notice (auto-generated)
   - Introduction
   - Security Considerations
   - IANA Considerations
   - References
   - Authors' Addresses
3. Submit via the [IETF Datatracker](https://datatracker.ietf.org/submit/)

## Document Structure

The draft follows the IETF Internet-Draft format requirements:

### Front Matter (YAML)
- Document metadata
- Author information
- Keywords
- References

### Main Sections
1. Introduction
   - Motivation
   - Design Goals
   - Comparison to Existing Systems
2. Terminology
3. System Architecture
4. Wordlist Specification
5. Encoding Algorithm
6. Decoding Algorithm
7. Hierarchical Properties
8. Checksum Computation
9. Altitude Support
10. URN Format
11. Security Considerations
12. IANA Considerations
13. Implementation Guidance

### Appendices
- Geohash Algorithm Details
- Test Vectors
- Acknowledgments

## Related Documents

- Original specification: `../RFC-SAYWHERE-001.md`
- Implementation: `/saywhere/` directory
- Test vectors: `/tests/` directory

## Standards Compliance

This draft is compliant with:

- RFC 7991: The "xml2rfc" Version 3 Vocabulary
- RFC 7322: RFC Style Guide
- RFC 2119/8174: Key words for use in RFCs (BCP 14)
- RFC 8141: Uniform Resource Names (URNs)

## Contributing

To update the draft:

1. Edit `draft-saywhere-geocoding-00.md`
2. Test the changes by building locally or using the IETF Author Tools
3. Validate the output
4. Increment version number when submitting new versions

## Version History

- **00** (2025-10-20): Initial draft
  - Hierarchical encoding with BIP-39 wordlist
  - Per-word parity checksums
  - URN format specification
  - Test vectors and implementation guidance
  - Published: https://www.ietf.org/archive/id/draft-saywhere-geocoding-00.txt

## Contact

- Project: <https://codeberg.org/anuna/saywhere>
- Email: contact@saywhere.org

## License

This document is submitted under the IETF Trust's Legal Provisions (TLP 5.0).
The SayWhere implementation is licensed under the GNU General Public License v3.0.
