A decentralized mental health therapy payment system built on the Stacks blockchain using Clarity smart contracts. This protocol enables privacy-preserving, pay-as-you-go access to mental health services through tokenized therapy credits.

## Overview

The Therapy Access Protocol provides a secure and private way for patients to purchase therapy session credits using cryptocurrency, without revealing their identity or medical history. Therapists can validate and redeem session tokens while maintaining patient confidentiality.

## Core Features

### Patient Features
- Purchase therapy session credits with STX tokens
- Private credit balance management
- Session booking with encrypted metadata
- Refund capability for unused credits
- Transfer credits between accounts

### Therapist Features
- Register as verified therapy providers
- Set custom session pricing
- Validate and redeem session tokens
- Track completed sessions
- Withdraw accumulated earnings

### Administrative Features
- Protocol fee management
- Therapist verification system
- Emergency pause functionality
- Fee collection and distribution

## Technical Design

The smart contract implements:
- **Credit System**: Tokenized therapy session credits purchasable with STX
- **Privacy Layer**: Patient information stored as hashed references
- **Provider Registry**: Verified therapist accounts with pricing tiers
- **Session Management**: Booking, validation, and completion tracking
- **Fee Structure**: Sustainable protocol fees for maintenance
- **Refund Mechanism**: Unused credit recovery system

## Contract Architecture

### Data Structures
- **Patient Accounts**: Credit balances and session history
- **Therapist Profiles**: Registration status, pricing, and earnings
- **Session Records**: Encrypted booking and completion data
- **Protocol State**: Administrative controls and fee parameters

### Security Measures
- Owner-only administrative functions
- Session validation to prevent double-spending
- Minimum balance requirements
- Emergency pause capability
- Immutable session records

## Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet)
- Node.js and npm

### Installation

```bash
# Clone the repository
git clone <repository-url>
cd therapy-access-protocol

# Verify contract syntax
clarinet check

# Run tests
npm test
```

### Usage Examples

#### For Patients
1. Purchase therapy credits by sending STX to the contract
2. Book a session with a verified therapist
3. Receive session token for appointment validation
4. Request refunds for unused credits if needed

#### For Therapists
1. Register as a therapy provider
2. Get verified by protocol administrators
3. Set your session pricing
4. Validate patient session tokens
5. Mark sessions as complete and withdraw earnings

## Configuration

The protocol includes configurable parameters:
- Protocol fee percentage
- Minimum credit purchase amount
- Session pricing ranges
- Refund policies
- Therapist verification requirements

## Development

```bash
# Check contract syntax
clarinet check

# Run contract in console
clarinet console

# Deploy to testnet
clarinet deploy --testnet
```

## Privacy Considerations

This protocol prioritizes patient privacy:
- No personally identifiable information stored on-chain
- Session details encrypted and stored off-chain
- Only financial transactions and credit balances recorded
- Therapist-patient relationships pseudo-anonymous

## License

MIT License

## Support

For questions or support, please open an issue in the repository.
