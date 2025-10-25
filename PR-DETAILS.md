## Summary

This PR introduces the core smart contracts for the construction permitting platform, enabling streamlined permit applications, automated compliance checking, and digital inspection management.

## Changes

### Smart Contracts Added

**permit-processor.clar** (449 lines)
- Digital permit application submission with validation
- Contractor license verification and management
- Automated code compliance checking
- Multi-department parallel review routing
- Fee calculation based on project valuation
- Revision request management
- Permit approval and issuance workflow

**inspection-coordinator.clar** (502 lines)
- Inspection request scheduling for all construction stages
- Inspector registration and assignment based on specialization
- Field access to approved plans and code references
- Inspection outcome recording with photos and notes
- Correction notice issuance and tracking
- Project milestone tracking (foundation, framing, rough-in, final)
- Certificate of occupancy generation
- Re-inspection scheduling and management

## Features Implemented

### Permit Processing
- Complete application workflow from submission to approval
- License validation ensuring contractor compliance
- Automated routing to building, fire, zoning, and environmental departments
- Transparent fee calculation with itemized breakdowns
- Revision request system with resolution tracking

### Inspection Management
- Four-stage inspection process (foundation, framing, rough-in, final)
- Inspector assignment based on availability and geographic coverage
- Digital field access to plans, previous inspections, and code requirements
- Pass/fail recording with photographic evidence
- Correction notices with deadline enforcement

### Compliance & Verification
- Automated code compliance checks
- Zoning regulation verification
- Building code violation flagging
- Milestone completion verification
- Certificate of occupancy issuance

## Technical Details

- **Language**: Clarity smart contracts
- **Total Lines**: 951 lines of production code
- **Data Structures**: Maps for permits, licenses, reviews, inspections, certificates
- **Status Management**: Comprehensive status tracking through workflow stages
- **Access Control**: Owner-only functions for license registration and inspector management
- **Validation**: Input validation and status checks on all public functions

## Testing

Contracts pass `clarinet check` with valid syntax and structure.

## Next Steps

- Add comprehensive unit tests for permit workflows
- Implement integration tests for multi-department coordination
- Deploy to testnet for municipality testing
- Add frontend for contractor and inspector interfaces
- Integrate with external license verification APIs
