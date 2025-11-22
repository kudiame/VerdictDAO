# VerdictDAO

Decentralized jury governance contract for verdict recording and juror selection using cryptographic fairness mechanisms and immutable legal documentation.

## Overview

VerdictDAO is a smart contract built on the Stacks blockchain using Clarity that implements a decentralized jury system. The contract enables transparent legal case management, fair juror selection through cryptographic mechanisms, reputation-based voting, and immutable storage of legal documentation.

## Features

- **Decentralized Juror Registry**: Self-service registration system for potential jurors with reputation tracking
- **Case Management**: Create and manage legal cases with plaintiffs, defendants, and evidence hashing
- **Cryptographic Fairness**: Juror selection using cryptographic seeds to ensure randomness and prevent manipulation
- **Reputation-Based Voting**: Weighted voting system based on juror reputation scores
- **Immutable Legal Documentation**: Permanent storage of legal documents with IPFS hash support
- **Multi-Phase Case Lifecycle**: Open, deliberating, and closed states with proper state transitions
- **Transparent Verdict Tallying**: Real-time vote counting with weighted calculations
- **Deadline Enforcement**: Time-bound verdict submission with automatic deadline checks

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity v3
- **Minimum Jurors Required**: 3 per case
- **Starting Reputation**: 100 points
- **Verdict Options**: Guilty, Not-Guilty, Abstain
- **Document Storage**: Hash-based (supports IPFS and other distributed storage)

### Data Structures

#### Juror Registry
```clarity
{
  registered-at: uint,
  reputation-score: uint,
  cases-served: uint,
  active: bool
}
```

#### Case Record
```clarity
{
  title: string-ascii 100,
  description: string-utf8 500,
  evidence-hash: buff 32,
  plaintiff: principal,
  defendant: principal,
  created-at: uint,
  verdict-deadline: uint,
  status: string-ascii 20,
  final-verdict: optional string-ascii 20,
  juror-count: uint
}
```

#### Legal Document
```clarity
{
  case-id: uint,
  document-hash: buff 32,
  document-type: string-ascii 50,
  uploader: principal,
  timestamp: uint,
  metadata: string-utf8 200
}
```

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v1.0.0 or higher
- Node.js v16+ (for testing)
- Stacks wallet (for deployment)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd VerdictDAO
```

2. Navigate to the contract directory:
```bash
cd VerdictDAO_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify the contract:
```bash
clarinet check
```

5. Run tests (if available):
```bash
clarinet test
```

## Usage Examples

### Register as a Juror

```clarity
(contract-call? .VerdictDAO register-juror)
```

### Create a New Legal Case

```clarity
(contract-call? .VerdictDAO create-case
  "Smith vs Jones Contract Dispute"
  u"Plaintiff alleges breach of contract regarding the sale of goods valued at $50,000"
  0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
  u1000)
```

### Assign Juror to Case (Owner Only)

```clarity
(contract-call? .VerdictDAO assign-juror-to-case
  u1
  'ST1SJ3DTE5DN7X54YDH5D64R3BCB6A2AG2ZQ8YPD5
  0xabcdef1234567890abcdef1234567890abcdef1234567890abcdef1234567890)
```

### Start Deliberation Phase

```clarity
(contract-call? .VerdictDAO start-deliberation u1)
```

### Submit Verdict as Juror

```clarity
(contract-call? .VerdictDAO submit-verdict
  u1
  "not-guilty"
  0x9876543210fedcba9876543210fedcba9876543210fedcba9876543210fedcba)
```

### Finalize Case

```clarity
(contract-call? .VerdictDAO finalize-case u1)
```

### Upload Legal Document

```clarity
(contract-call? .VerdictDAO upload-legal-document
  u1
  0xfedcba9876543210fedcba9876543210fedcba9876543210fedcba9876543210
  "evidence"
  u"Photographic evidence of contract signature")
```

### Query Case Information

```clarity
(contract-call? .VerdictDAO get-case u1)
```

### Query Juror Information

```clarity
(contract-call? .VerdictDAO get-juror 'ST1SJ3DTE5DN7X54YDH5D64R3BCB6A2AG2ZQ8YPD5)
```

### Get Verdict Tally

```clarity
(contract-call? .VerdictDAO get-verdict-tally u1)
```

## Contract Functions Documentation

### Public Functions

#### Juror Management

**register-juror()**
- Registers the caller as an eligible juror
- Initial reputation: 100 points
- Returns: `(ok true)` on success
- Error: `err-already-exists` if already registered

**deactivate-juror()**
- Deactivates the caller's juror status
- Returns: `(ok true)` on success
- Error: `err-not-found` if not registered

**update-juror-reputation(juror: principal, new-reputation: uint)**
- Updates a juror's reputation score (owner only)
- Parameters:
  - `juror`: Principal address of the juror
  - `new-reputation`: New reputation score
- Returns: `(ok true)` on success
- Errors: `err-not-found`, `err-owner-only`

#### Case Management

**create-case(title, description, evidence-hash, defendant, verdict-deadline)**
- Creates a new legal case
- Parameters:
  - `title`: Case title (max 100 ASCII characters)
  - `description`: Case description (max 500 UTF-8 characters)
  - `evidence-hash`: Hash of primary evidence (32 bytes)
  - `defendant`: Principal address of the defendant
  - `verdict-deadline`: Block height deadline for verdicts
- Returns: `(ok case-id)` with the new case ID
- Error: `err-invalid-verdict` if deadline is in the past

**assign-juror-to-case(case-id, juror, selection-seed)**
- Assigns a juror to a case using cryptographic seed (owner only)
- Parameters:
  - `case-id`: ID of the case
  - `juror`: Principal address of the juror
  - `selection-seed`: Cryptographic seed (32 bytes)
- Returns: `(ok true)` on success
- Errors: `err-not-found`, `err-invalid-juror`, `err-case-closed`, `err-already-exists`, `err-owner-only`

**start-deliberation(case-id)**
- Transitions a case from "open" to "deliberating" status
- Requires minimum 3 jurors assigned
- Callable by: Contract owner or plaintiff
- Returns: `(ok true)` on success
- Errors: `err-not-found`, `err-unauthorized`, `err-case-closed`, `err-insufficient-jurors`

**finalize-case(case-id)**
- Finalizes a case and determines the verdict
- Verdict determined by weighted majority vote
- Callable by: Contract owner or plaintiff
- Returns: `(ok verdict)` with final verdict string
- Errors: `err-not-found`, `err-unauthorized`, `err-case-not-ready`

#### Voting

**submit-verdict(case-id, verdict, reasoning-hash)**
- Submits a verdict for a case as an assigned juror
- Parameters:
  - `case-id`: ID of the case
  - `verdict`: "guilty", "not-guilty", or "abstain"
  - `reasoning-hash`: Hash of reasoning document (32 bytes)
- Vote weight based on juror reputation
- Returns: `(ok true)` on success
- Errors: `err-not-found`, `err-unauthorized`, `err-case-not-ready`, `err-already-voted`, `err-invalid-verdict`, `err-case-closed`

#### Document Management

**upload-legal-document(case-id, document-hash, document-type, metadata)**
- Uploads an immutable legal document reference
- Parameters:
  - `case-id`: ID of the associated case
  - `document-hash`: Hash of the document (32 bytes)
  - `document-type`: Type of document (max 50 ASCII characters)
  - `metadata`: Document metadata (max 200 UTF-8 characters)
- Returns: `(ok document-id)` with the new document ID
- Error: `err-not-found` if case doesn't exist

### Read-Only Functions

**get-case(case-id: uint)**
- Retrieves complete case information
- Returns: Optional case data

**get-juror(juror: principal)**
- Retrieves juror information
- Returns: Optional juror data

**get-case-juror-assignment(case-id: uint, juror: principal)**
- Retrieves juror assignment details for a case
- Returns: Optional assignment data

**get-juror-verdict(case-id: uint, juror: principal)**
- Retrieves a juror's submitted verdict
- Returns: Optional verdict data

**get-verdict-tally(case-id: uint)**
- Retrieves vote tallies for a case
- Returns: Optional tally data

**get-legal-document(document-id: uint)**
- Retrieves legal document information
- Returns: Optional document data

**get-total-cases()**
- Returns total number of cases created
- Returns: `(ok uint)`

**get-total-jurors()**
- Returns total number of registered jurors
- Returns: `(ok uint)`

**get-total-documents()**
- Returns total number of uploaded documents
- Returns: `(ok uint)`

**is-contract-owner(address: principal)**
- Checks if an address is the contract owner
- Returns: `(ok bool)`

## Deployment Guide

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply -p deployments/default.testnet-plan.yaml
```

3. Verify deployment:
```bash
clarinet console --testnet
```

### Mainnet Deployment

1. Review and update `settings/Mainnet.toml`

2. Generate deployment plan:
```bash
clarinet deployments generate --mainnet
```

3. Review the deployment plan carefully

4. Apply deployment:
```bash
clarinet deployments apply -p deployments/default.mainnet-plan.yaml
```

5. Record the contract address for future reference

### Post-Deployment Steps

1. Verify contract deployment on Stacks Explorer
2. Test basic functionality with small transactions
3. Document the deployed contract address
4. Set up monitoring for contract events
5. Initialize any necessary contract state

## Security Notes

### Access Control

- **Owner-Only Functions**: `assign-juror-to-case` and `update-juror-reputation` can only be called by the contract deployer
- **Authorization Checks**: Jurors must be assigned to cases before submitting verdicts
- **State Validation**: Cases must be in the correct state before transitions

### Best Practices

1. **Evidence Storage**: Store actual evidence files on IPFS or similar distributed storage; only store hashes on-chain
2. **Cryptographic Seeds**: Use high-entropy random seeds for juror selection to ensure fairness
3. **Deadline Management**: Set realistic verdict deadlines accounting for block time variability
4. **Reputation Management**: Carefully manage juror reputation to maintain system integrity
5. **Document Verification**: Verify document hashes off-chain before submission
6. **Case Review**: Review all case parameters before creation as they are immutable

### Known Limitations

1. **Juror Selection**: Manual juror assignment by owner; consider implementing automated selection in future versions
2. **Reputation Updates**: Manual reputation updates; consider implementing automated reputation adjustments based on verdict accuracy
3. **Dispute Resolution**: No built-in mechanism for appealing verdicts
4. **Privacy**: All case data and verdicts are publicly visible on-chain
5. **Economic Incentives**: No built-in payment or staking mechanisms for jurors

### Audit Recommendations

Before production use, consider:
- Professional smart contract security audit
- Formal verification of critical functions
- Economic modeling of reputation system
- Legal review of jurisdiction and enforceability
- Stress testing with high case volumes

## Error Codes

- `u100`: `err-owner-only` - Function restricted to contract owner
- `u101`: `err-not-found` - Requested resource not found
- `u102`: `err-unauthorized` - Caller not authorized for this action
- `u103`: `err-already-exists` - Resource already exists
- `u104`: `err-invalid-juror` - Juror not registered or inactive
- `u105`: `err-case-closed` - Case is closed and cannot be modified
- `u106`: `err-case-not-ready` - Case not in correct state for this action
- `u107`: `err-already-voted` - Juror has already submitted a verdict
- `u108`: `err-insufficient-jurors` - Not enough jurors assigned to case
- `u109`: `err-invalid-verdict` - Invalid verdict value or deadline

## License

This project is provided as-is for educational and development purposes. Review the LICENSE file for specific terms.

## Contributing

Contributions are welcome. Please:
1. Fork the repository
2. Create a feature branch
3. Add tests for new functionality
4. Submit a pull request with detailed description

## Support

For issues, questions, or contributions, please open an issue in the repository.

## Version

Current Version: 1.0.0

## Acknowledgments

Built with Clarity for the Stacks blockchain ecosystem.
