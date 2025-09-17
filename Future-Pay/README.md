# Temporal STX Escrow Protocol

A blockchain-based time-delayed payment system built on the Stacks blockchain that enables users to schedule STX token transfers for future execution at specific block heights.

## Overview

The Temporal STX Escrow Protocol creates a trustless escrow system for time-delayed payments, automated salary distributions, savings plans, and conditional treasury operations. The system provides secure token locking with guaranteed execution timing, comprehensive transfer lifecycle management, and emergency administrative controls for both institutional and personal use cases.

## Features

- **Time-Locked Payments**: Schedule STX transfers for future execution at specific block heights
- **Trustless Escrow**: No intermediary required - smart contract handles all operations
- **Batch Processing**: Execute multiple escrows in a single transaction
- **Emergency Controls**: Administrative override capabilities for critical situations
- **User Analytics**: Track escrow creation statistics per user
- **Flexible Memos**: Optional 34-character UTF-8 descriptions for transfers
- **Maintenance Mode**: System-wide operational control for updates and security

## Contract Functions

### Core Escrow Operations

#### `create-time-locked-escrow`
Creates a new time-locked STX escrow.

**Parameters:**
- `beneficiary-address` (principal): Recipient of the escrowed funds
- `escrow-amount` (uint): Amount of STX to escrow (in microSTX)
- `delay-in-blocks` (uint): Number of blocks to delay execution
- `payment-memo` (optional string-utf8 34): Optional description

**Returns:** Escrow identifier (uint)

#### `process-matured-escrow`
Executes a matured escrow, transferring funds to the beneficiary.

**Parameters:**
- `escrow-identifier` (uint): ID of the escrow to execute

**Returns:** Success boolean

#### `process-multiple-escrows`
Executes multiple escrows in a single transaction.

**Parameters:**
- `escrow-id-list` (list 10 uint): List of escrow IDs to execute (max 10)

**Returns:** List of execution results

### Cancellation Functions

#### `cancel-escrow-and-refund`
Cancels a pending escrow and refunds the original sender. Can be called by the escrow creator or protocol owner.

**Parameters:**
- `escrow-identifier` (uint): ID of the escrow to cancel

#### `emergency-escrow-cancellation`
Administrative function for emergency cancellation with override privileges. Owner-only function.

**Parameters:**
- `escrow-identifier` (uint): ID of the escrow to cancel

### Query Functions

#### `get-escrow-details`
Retrieves comprehensive information about a specific escrow.

**Parameters:**
- `escrow-identifier` (uint): Escrow ID to query

**Returns:** Escrow data structure containing:
- `payment-sender`: Creator of the escrow
- `payment-receiver`: Beneficiary address
- `escrowed-amount`: Amount locked in escrow
- `transfer-description`: Optional memo
- `unlock-block-height`: Block when execution becomes available
- `execution-completed`: Whether escrow has been processed
- `escrow-creation-block`: Block height when created
- `escrow-creation-timestamp`: Timestamp of creation

#### `check-execution-eligibility`
Determines if an escrow is ready for execution.

**Parameters:**
- `escrow-identifier` (uint): Escrow ID to check

#### `get-remaining-blocks`
Calculates blocks remaining until escrow execution.

**Parameters:**
- `escrow-identifier` (uint): Escrow ID to query

#### `get-user-activity-summary`
Retrieves total number of escrows created by a user.

**Parameters:**
- `user-address` (principal): User address to query

### Administrative Functions

#### `transfer-protocol-ownership`
Transfers protocol ownership to a new administrator.

**Parameters:**
- `new-protocol-owner` (principal): New owner address

#### `toggle-maintenance-mode`
Enables or disables system maintenance mode. Owner-only function.

#### `get-system-status`
Returns current operational status of the protocol.

#### `get-protocol-owner`
Returns the current protocol owner address.

## Error Codes

The contract defines the following error codes for validation and user feedback:

- `ERR-UNAUTHORIZED-ACCESS` (100): Insufficient permissions for operation
- `ERR-INVALID-EXECUTION-BLOCK` (101): Invalid block height specified
- `ERR-INSUFFICIENT-FUNDS` (102): Insufficient STX balance
- `ERR-ESCROW-NOT-FOUND` (103): Escrow ID does not exist
- `ERR-ALREADY-PROCESSED` (104): Escrow has already been executed
- `ERR-PREMATURE-EXECUTION` (105): Escrow not yet eligible for execution
- `ERR-TOKEN-TRANSFER-FAILED` (106): STX transfer failed
- `ERR-INVALID-BENEFICIARY` (107): Invalid beneficiary address
- `ERR-INVALID-ESCROW-ID` (108): Invalid escrow identifier
- `ERR-SELF-PAYMENT-FORBIDDEN` (109): Cannot create escrow to self
- `ERR-MEMO-TOO-LONG` (110): Memo exceeds 34 character limit

## Configuration Parameters

- **Minimum Delay**: 1 block (minimum time delay for escrow execution)
- **Maximum Memo Length**: 34 characters (UTF-8 string limit for descriptions)

## Usage Examples

### Creating a Basic Escrow
```clarity
;; Create a 144-block delayed payment (approximately 24 hours)
(create-time-locked-escrow 
  'SP1EXAMPLE123... 
  u1000000 
  u144 
  (some u"Monthly salary payment"))
```

### Processing a Matured Escrow
```clarity
;; Execute escrow with ID 5
(process-matured-escrow u5)
```

### Batch Processing
```clarity
;; Process multiple escrows at once
(process-multiple-escrows (list u1 u2 u3 u4))
```

### Checking Escrow Status
```clarity
;; Check if escrow is ready for execution
(check-execution-eligibility u5)

;; Get full escrow details
(get-escrow-details u5)

;; Check remaining blocks
(get-remaining-blocks u5)
```

## Use Cases

### Personal Finance
- **Savings Plans**: Automatically lock funds for future goals
- **Bill Payments**: Schedule recurring payments to service providers
- **Allowances**: Set up time-delayed transfers to family members

### Business Operations
- **Payroll**: Automate salary distributions with time locks
- **Vendor Payments**: Schedule payments to suppliers and contractors
- **Treasury Management**: Implement controlled fund release schedules

### DeFi Integration
- **Vesting Schedules**: Create token vesting for team members
- **Reward Distribution**: Time-delayed reward payouts
- **Liquidity Management**: Scheduled fund movements between protocols

## Security Considerations

### Access Control
- Escrows can only be cancelled by their creator or the protocol owner
- Administrative functions require protocol owner privileges
- System maintenance mode provides emergency operational control

### Validation
- Comprehensive input validation prevents invalid escrow creation
- Self-payment prevention eliminates potential abuse vectors
- Block height validation ensures proper timing constraints

### Emergency Procedures
- Protocol owner can emergency-cancel any escrow
- Maintenance mode allows system-wide operation suspension
- Ownership transfer mechanism for administrative continuity

## Deployment and Integration

### Prerequisites
- Stacks blockchain testnet or mainnet access
- Clarity development environment
- STX tokens for contract deployment and testing

### Integration Notes
- All amounts are specified in microSTX (1 STX = 1,000,000 microSTX)
- Block heights are based on Stacks blockchain block production
- Contract state is persistent across all network operations