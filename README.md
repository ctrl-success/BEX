# BEX - Bitcoin Exchange Protocol

A sophisticated decentralized derivatives platform built on Stacks, enabling permissionless Bitcoin options trading through cryptographic covenants.

## Overview

BEX introduces a novel approach to Bitcoin derivatives using covenant-based architecture. The protocol allows participants to architect financial instruments backed by Bitcoin, creating a trustless environment for options trading without traditional intermediaries.

## Key Concepts

### Covenants
Financial agreements that define the terms of Bitcoin-backed derivatives:
- **Ascension Covenants**: Call options giving the right to purchase Bitcoin at a predetermined price
- **Descent Covenants**: Put options providing the right to sell Bitcoin at a predetermined price

### Participants
- **Architects**: Create covenants by depositing collateral and setting terms
- **Beneficiaries**: Acquire covenants by paying tribute (premium) to architects

### Satoshi Vaults
Individual custody accounts managing Bitcoin holdings within the protocol, measured in quantum units.

## Core Functions

### Vault Management
```clarity
(deposit-satoshis (quantum uint))
(withdraw-satoshis (quantum uint))
```

### Covenant Operations
```clarity
(forge-covenant covenant-type threshold-price tribute terminus satoshi-quantum)
(acquire-covenant covenant-id)
(execute-covenant covenant-id)
```

### Oracle Integration
```clarity
(set-oracle-consensus price)
(get-oracle-consensus)
```

## Protocol Mechanics

1. **Forging**: Architects create covenants by locking collateral and defining terms
2. **Acquisition**: Beneficiaries pay tribute to acquire covenant rights
3. **Execution**: Beneficiaries can exercise their rights before terminus (expiration)

## Error Handling

The protocol implements comprehensive error management:
- `ERR-COVENANT-EXPIRED`: Attempting operations on expired covenants
- `ERR-VAULT-DEPLETED`: Insufficient collateral for operations
- `ERR-FORBIDDEN-ACCESS`: Unauthorized access attempts
- `ERR-COVENANT-FULFILLED`: Operations on already executed covenants

## Security Features

- Cryptographic covenant validation
- Collateral requirement enforcement
- Time-based expiration mechanisms
- Multi-signature oracle consensus

## Deployment

Deploy the contract on Stacks mainnet or testnet using Clarinet:

```bash
clarinet deploy --network testnet
```

## Testing

Run comprehensive tests with:

```bash
clarinet test
```

## Contributing

BEX welcomes contributions. Please ensure all code follows the established patterns and includes appropriate test coverage.

## License

MIT License - see LICENSE file for details.