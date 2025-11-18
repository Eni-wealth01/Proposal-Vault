# Decentralized Treasury Management System

A governance-controlled treasury contract for managing DAO funds on the Stacks blockchain. This contract provides secure storage and distribution of STX and SIP-010 tokens through a proposal-based approval workflow with grant distribution mechanisms.

## Overview

This smart contract implements a comprehensive treasury management system that enables DAOs to:
- Store and manage STX and SIP-010 fungible tokens
- Control fund distribution through governance-approved proposals
- Manage contributor grants with approval workflows
- Maintain a token whitelist for supported assets
- Track all treasury operations through event logging

## Features

- **Multi-Asset Support**: Manages both native STX and whitelisted SIP-010 tokens
- **Proposal-Based Governance**: All major fund transfers require proposal approval
- **Grant Management**: Separate workflow for contributor grants with claim-based distribution
- **Token Whitelist**: Administrative control over which tokens can be deposited
- **Event Logging**: Comprehensive event tracking with unique event IDs
- **Emergency Recovery**: Governance-controlled emergency withdrawal mechanism
- **Authorization Validation**: Multi-level authorization checks for sensitive operations

## Contract Architecture

### Error Constants

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-UNAUTHORIZED-ACCESS | Caller lacks required authorization |
| u101 | ERR-INSUFFICIENT-FUNDS | Treasury balance insufficient for operation |
| u102 | ERR-INVALID-AMOUNT | Amount must be greater than zero |
| u103 | ERR-TRANSFER-FAILED | Token/STX transfer operation failed |
| u104 | ERR-UNSUPPORTED-TOKEN | Token not whitelisted |
| u105 | ERR-PROPOSAL-NOT-APPROVED | Proposal not yet approved by governance |
| u106 | ERR-INVALID-ADDRESS | Invalid principal address |
| u107 | ERR-INVALID-PROPOSAL-ID | Proposal ID out of valid range |

### Data Variables

- `dao-governance-address`: Principal with administrative privileges (initialized to contract deployer)
- `event-counter`: Incremental counter for event tracking

### Data Maps

- `token-whitelist`: Maps token principals to whitelist status
- `treasury-token-holdings`: Tracks token balances by token principal
- `pending-proposal-approvals`: Stores approval status for proposal IDs
- `pending-grant-approvals`: Stores approval status for grant requests

## Functions

### Read-Only Functions

#### get-treasury-stx-balance
Returns the current STX balance held by the treasury contract.

**Returns**: `uint` - STX balance in microSTX

#### get-treasury-token-balance
Returns the balance of a specific token held by the treasury.

**Parameters**:
- `token-address` (principal): The token contract address

**Returns**: `uint` - Token balance

#### check-token-whitelist-status
Checks if a token is whitelisted for treasury operations.

**Parameters**:
- `token-address` (principal): The token contract address

**Returns**: `bool` - Whitelist status

#### check-proposal-approval-status
Checks if a proposal has been approved for execution.

**Parameters**:
- `proposal-identifier` (uint): The proposal ID

**Returns**: `bool` - Approval status

#### check-grant-approval-status
Checks if a grant has been approved for claiming.

**Parameters**:
- `recipient` (principal): Grant recipient address
- `amount` (uint): Grant amount
- `token` (optional principal): Token address (none for STX)

**Returns**: `bool` - Approval status

#### get-governance-address
Returns the current governance address.

**Returns**: `principal` - Governance address

#### get-current-event-counter
Returns the current event counter value.

**Returns**: `uint` - Event counter

### Public Functions

#### Governance Management

##### update-governance-address
Transfers governance control to a new address.

**Authorization**: Governance or contract only

**Parameters**:
- `new-governance-address` (principal): New governance address

**Returns**: `(response bool uint)`

##### whitelist-token
Adds a token to the whitelist, enabling it for treasury operations.

**Authorization**: Governance or contract only

**Parameters**:
- `token-address` (principal): Token contract address to whitelist

**Returns**: `(response bool uint)`

##### remove-token-from-whitelist
Removes a token from the whitelist.

**Authorization**: Governance or contract only

**Parameters**:
- `token-address` (principal): Token contract address to remove

**Returns**: `(response bool uint)`

#### STX Treasury Operations

##### deposit-stx
Deposits STX into the treasury from the caller's account.

**Authorization**: Any user

**Parameters**:
- `deposit-amount` (uint): Amount of STX to deposit (in microSTX)

**Returns**: `(response uint uint)` - Amount deposited

**Events**: Emits "stx-received" event

##### authorize-proposal
Approves a proposal for execution.

**Authorization**: Governance or contract only

**Parameters**:
- `proposal-identifier` (uint): Proposal ID to approve (1-1000000)

**Returns**: `(response bool uint)`

##### execute-stx-transfer
Executes an approved STX transfer proposal.

**Authorization**: Governance or contract only

**Parameters**:
- `proposal-identifier` (uint): Previously approved proposal ID
- `destination-address` (principal): Recipient address
- `transfer-amount` (uint): Amount to transfer

**Returns**: `(response uint uint)` - Amount transferred

**Events**: Emits "stx-transferred" event

#### Grant Management

##### authorize-contributor-grant
Approves a grant for a contributor to claim.

**Authorization**: Governance or contract only

**Parameters**:
- `grant-recipient` (principal): Grant recipient address
- `grant-amount` (uint): Grant amount
- `grant-token` (optional principal): Token address (none for STX grants)

**Returns**: `(response bool uint)`

**Events**: Emits "grant-approved" event

##### claim-stx-grant
Allows an approved recipient to claim their STX grant.

**Authorization**: Any user (must have approved grant)

**Parameters**:
- `grant-recipient` (principal): Recipient address (must match approval)
- `grant-amount` (uint): Grant amount (must match approval)

**Returns**: `(response uint uint)` - Amount claimed

**Events**: Emits "stx-grant-executed" event

#### Token Treasury Operations

##### deposit-fungible-token
Deposits a whitelisted SIP-010 token into the treasury.

**Authorization**: Any user

**Parameters**:
- `deposit-amount` (uint): Amount of tokens to deposit
- `token-contract` (trait): SIP-010 token contract

**Returns**: `(response uint uint)` - Amount deposited

**Events**: Emits "token-deposited" event

##### claim-token-grant
Allows an approved recipient to claim their token grant.

**Authorization**: Any user (must have approved grant)

**Parameters**:
- `grant-recipient` (principal): Recipient address (must match approval)
- `grant-amount` (uint): Grant amount (must match approval)
- `token-contract` (trait): SIP-010 token contract (must match approval)

**Returns**: `(response uint uint)` - Amount claimed

**Events**: Emits "token-grant-executed" event

#### Emergency Functions

##### execute-emergency-stx-withdrawal
Emergency function for governance to withdraw STX from treasury.

**Authorization**: Governance address only

**Parameters**:
- `withdrawal-amount` (uint): Amount to withdraw
- `recovery-address` (principal): Destination address

**Returns**: `(response uint uint)` - Amount withdrawn

**Events**: Emits "emergency-withdrawal" event

## Security Considerations

### Authorization Model

The contract implements a two-tier authorization system:
1. **Governance Authorization**: The `dao-governance-address` has full administrative control
2. **Contract Authorization**: The contract itself (via `as-contract`) can perform internal operations

### Input Validation

All public functions include comprehensive input validation:
- Principal addresses are validated using `is-standard`
- Amounts are checked to be greater than zero
- Proposal IDs are validated within reasonable range (1-1,000,000)
- Token addresses are verified against whitelist

### Grant Claim Model

The contract uses a two-phase grant distribution:
1. **Authorization Phase**: Governance approves grants via `authorize-contributor-grant`
2. **Claim Phase**: Recipients claim approved grants via `claim-stx-grant` or `claim-token-grant`

This model prevents unauthorized fund distribution while allowing recipients to claim when ready.

### Token Whitelist

Only whitelisted tokens can be deposited or granted. This prevents:
- Spam tokens from cluttering treasury records
- Potential malicious token contracts from interacting with treasury
- Unauthorized token types from being managed