A blockchain-based system for transparent and automated profit distribution among agricultural cooperative members.

## Overview

This smart contract manages revenue allocation for farming cooperatives, ensuring fair and transparent distribution of profits based on member shares. The system handles contributions, tracks ownership stakes, processes revenue distributions, and maintains complete on-chain records of all financial activities.

## Core Features

### Member Management
- Register cooperative members with unique identifiers
- Track individual ownership shares and contribution history
- Manage member status and participation rights
- Update member information securely

### Revenue Distribution
- Automatic profit splitting based on ownership percentages
- Support for multiple distribution cycles
- Track distribution history per member
- Handle partial and full distributions

### Financial Tracking
- Record total cooperative revenue
- Monitor distributed amounts
- Track pending distributions
- Calculate individual member earnings

### Governance Controls
- Admin functions for cooperative management
- Member addition and removal capabilities
- Share adjustment mechanisms
- Emergency withdrawal features

## Contract Functions

### Administrative Functions
- `initialize-cooperative`: Set up the cooperative with initial parameters
- `add-member`: Register new cooperative members
- `update-shares`: Modify member ownership percentages
- `remove-member`: Deactivate member accounts

### Revenue Functions
- `deposit-revenue`: Add revenue to the distribution pool
- `distribute-profits`: Execute profit distribution to all members
- `claim-earnings`: Allow members to withdraw their allocated funds
- `calculate-share`: Determine individual member entitlements

### Query Functions
- `get-member-info`: Retrieve member details and balances
- `get-total-revenue`: View cooperative's total revenue
- `get-pending-distributions`: Check undistributed funds
- `get-distribution-history`: Access historical distribution records

## Usage

### Setting Up the Cooperative

```clarity
;; Initialize with admin address
(contract-call? .revenue-splitter initialize-cooperative tx-sender)

;; Add founding members with their shares
(contract-call? .revenue-splitter add-member 'SP123... u2500) ;; 25% share
(contract-call? .revenue-splitter add-member 'SP456... u5000) ;; 50% share
(contract-call? .revenue-splitter add-member 'SP789... u2500) ;; 25% share
```

### Processing Revenue

```clarity
;; Deposit harvest revenue
(contract-call? .revenue-splitter deposit-revenue u1000000)

;; Distribute to all members
(contract-call? .revenue-splitter distribute-profits)

;; Members claim their share
(contract-call? .revenue-splitter claim-earnings)
```

## Technical Details

### Share Calculation
Shares are represented as basis points (1/10000). A member with 2500 shares owns 25% of the cooperative.

### Distribution Model
Revenue is distributed proportionally based on each member's share percentage. All calculations are performed on-chain with full transparency.

### Security Features
- Only authorized admin can manage member roster
- Members can only claim their own earnings
- All state changes are validated and logged
- Protection against unauthorized access

## Development

### Testing
```bash
clarinet check
clarinet test
```

### Deployment
Deploy to devnet, testnet, or mainnet using Clarinet deployment tools.

## License

This project is provided as-is for agricultural cooperative use cases.
