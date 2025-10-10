# MODEL-### Template: [Model Name]

**Status**: Draft | In Review | Approved | Implemented | Deprecated
**Created**: YYYY-MM-DD
**Last Updated**: YYYY-MM-DD
**Owner**: [Team/Person]

## 📝 Overview

### Purpose
[Brief description of what this data model represents and its role in the system]

### Scope
- **Domain**: [Business domain this model belongs to]
- **Context**: [Where and how this model is used]

## 📊 Model Definition

### Entity Information
- **Table Name**: `table_name`
- **Entity Type**: Core Entity | Lookup Table | Junction Table | Audit Table
- **Primary Key**: [Primary key strategy]

### Schema Definition

```sql
CREATE TABLE table_name (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    field1 VARCHAR(255) NOT NULL,
    field2 INTEGER,
    field3 TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    field4 JSONB,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    deleted_at TIMESTAMP WITH TIME ZONE,
    version INTEGER DEFAULT 1
);
```

### Field Specifications

| Field | Type | Constraints | Description | Business Rules |
|-------|------|-------------|-------------|----------------|
| `id` | UUID | PK, NOT NULL | Unique identifier | Auto-generated |
| `field1` | VARCHAR(255) | NOT NULL, UNIQUE | Primary name | Must be unique within tenant |
| `field2` | INTEGER | CHECK (field2 > 0) | Numeric value | Must be positive |
| `field3` | TIMESTAMP | NOT NULL | Event timestamp | Auto-set on creation |
| `field4` | JSONB | | Flexible attributes | Schema validation required |
| `created_at` | TIMESTAMP | NOT NULL | Record creation time | Auto-managed |
| `updated_at` | TIMESTAMP | NOT NULL | Last update time | Auto-managed |
| `deleted_at` | TIMESTAMP | | Soft delete timestamp | For audit trail |
| `version` | INTEGER | NOT NULL | Optimistic locking | Increment on update |

## 🔗 Relationships

### Foreign Keys
| Field | References | Relationship | Description |
|-------|------------|--------------|-------------|
| `parent_id` | `parent_table.id` | Many-to-One | References parent entity |
| `category_id` | `categories.id` | Many-to-One | Category classification |

### Associations
- **One-to-Many**: [Describe relationships]
- **Many-to-Many**: [Describe junction tables]
- **One-to-One**: [Describe unique relationships]

### Relationship Diagram
```mermaid
erDiagram
    ParentEntity ||--o{ ThisEntity : "has many"
    ThisEntity }o--|| Category : "belongs to"
    ThisEntity ||--o{ ChildEntity : "has many"
```

## 📏 Constraints & Validation

### Database Constraints
- **Primary Key**: Composite or single field
- **Foreign Keys**: Referential integrity rules
- **Unique Constraints**: Business uniqueness rules
- **Check Constraints**: Data validation rules

### Business Rules
1. **Rule 1**: [Description and implementation]
2. **Rule 2**: [Description and implementation]
3. **Rule 3**: [Description and implementation]

### Validation Schema (JSON Schema)
```json
{
  "type": "object",
  "properties": {
    "field1": {
      "type": "string",
      "minLength": 1,
      "maxLength": 255,
      "pattern": "^[A-Za-z0-9-_]+$"
    },
    "field2": {
      "type": "integer",
      "minimum": 1,
      "maximum": 1000
    }
  },
  "required": ["field1"],
  "additionalProperties": false
}
```

## 🗃️ Indexing Strategy

### Primary Indexes
- **Primary Key**: `id` (UUID, clustered)
- **Unique Indexes**: `field1_unique_idx` on `(field1)`

### Secondary Indexes
- **Query Performance**: `field2_idx` on `(field2)` for filtering
- **Foreign Key**: `parent_id_idx` on `(parent_id)` for joins
- **Composite**: `status_date_idx` on `(status, created_at)` for common queries

### Search Indexes
- **Full Text**: `field1_fulltext_idx` for text search
- **JSON**: `field4_gin_idx` using GIN for JSONB queries

## 📈 Performance Considerations

### Query Patterns
1. **Most Common**: SELECT by ID (single record lookup)
2. **Frequent**: SELECT by status with date range
3. **Batch**: Bulk updates for status changes

### Scalability Planning
- **Current Size**: [Estimated initial size]
- **Growth Rate**: [Expected growth per month/year]
- **Partitioning Strategy**: [If applicable]

### Caching Strategy
- **Cache Keys**: [Entity caching patterns]
- **TTL**: [Cache expiration strategies]
- **Invalidation**: [Cache invalidation triggers]

## 🔄 Lifecycle Management

### Creation
- **Trigger Events**: [What creates this entity]
- **Initial State**: [Default field values]
- **Validation**: [Creation validation rules]

### Updates
- **Mutable Fields**: [Which fields can be updated]
- **Versioning**: [How version control is handled]
- **Audit Trail**: [What changes are tracked]

### Deletion
- **Soft Delete**: Uses `deleted_at` timestamp
- **Hard Delete**: [When permanent deletion occurs]
- **Cascading**: [Impact on related entities]

## 🔐 Security & Privacy

### Data Classification
- **Sensitivity Level**: Public | Internal | Confidential | Restricted
- **PII Fields**: [Personal identifiable information]
- **Compliance**: GDPR | HIPAA | PCI | Other

### Access Control
- **Read Permissions**: [Who can read this data]
- **Write Permissions**: [Who can modify this data]
- **Delete Permissions**: [Who can delete this data]

### Encryption Requirements
- **At Rest**: [Encryption requirements for storage]
- **In Transit**: [Encryption for data transfer]
- **Field Level**: [Specific fields requiring encryption]

## 🧪 Testing Strategy

### Unit Tests
- [ ] Model validation rules
- [ ] Business rule enforcement
- [ ] Constraint violations
- [ ] Default value assignment

### Integration Tests
- [ ] Database operations (CRUD)
- [ ] Relationship integrity
- [ ] Transaction handling
- [ ] Performance benchmarks

### Data Quality Tests
- [ ] Data integrity checks
- [ ] Referential consistency
- [ ] Business rule compliance
- [ ] Migration validation

## 📊 Monitoring & Observability

### Metrics to Track
- Record count and growth rate
- Query performance by operation type
- Constraint violation frequency
- Lock contention and deadlocks

### Health Indicators
- Data consistency checks
- Relationship integrity validation
- Performance threshold monitoring

## 🔄 Migration Strategy

### Version History
| Version | Date | Changes | Migration Script |
|---------|------|---------|------------------|
| 1.0 | YYYY-MM-DD | Initial creation | `001_create_table.sql` |
| 1.1 | YYYY-MM-DD | Add new fields | `002_add_fields.sql` |

### Migration Scripts
```sql
-- Migration: 001_create_table.sql
CREATE TABLE table_name (
    -- Schema definition
);

-- Add indexes
CREATE INDEX idx_name ON table_name (field);

-- Add constraints
ALTER TABLE table_name ADD CONSTRAINT constraint_name CHECK (condition);
```

### Rollback Procedures
- **Backward Compatibility**: [How to maintain compatibility]
- **Data Migration**: [How to handle existing data]
- **Rollback Script**: [Undo migration if needed]

## 📚 Related Specifications

### Traceability Links
- **Features**: [SPEC-### references]
- **Endpoints**: [ENDPOINT-### references]
- **Contracts**: [CON-### references]
- **Implementation**: [IMPL-### references]

### Dependencies
- **Upstream Models**: [Models this depends on]
- **Downstream Models**: [Models that depend on this]
- **External References**: [External system integrations]

## 📋 Implementation Checklist

### Database Phase
- [ ] Migration scripts created
- [ ] Indexes defined
- [ ] Constraints implemented
- [ ] Sample data prepared

### Application Phase
- [ ] ORM model implemented
- [ ] Validation rules coded
- [ ] Business logic implemented
- [ ] Repository pattern applied

### Testing Phase
- [ ] Unit tests written and passing
- [ ] Integration tests completed
- [ ] Performance tests conducted
- [ ] Data quality tests verified

### Documentation Phase
- [ ] Database documentation updated
- [ ] API documentation reflects model
- [ ] Data dictionary maintained
- [ ] ERD diagrams updated

## 📝 Notes & Considerations

### Design Decisions
[Document key design decisions and rationale]

### Future Enhancements
[Planned model extensions or improvements]

### Known Limitations
[Current limitations and technical debt]

### Data Archival Strategy
[Long-term data management and archival plans]
