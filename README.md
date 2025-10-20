# SafePayBill

A trust-based invoicing system with buyer/seller protection and automated dispute resolution built on the Stacks blockchain.

## Overview

SafePayBill enables secure transactions between buyers and sellers through an escrow-based payment system. The smart contract holds funds in escrow until service delivery is confirmed, provides automated dispute resolution mechanisms, and includes time-based auto-completion to protect sellers from indefinite fund holds.

## Features

- **Escrow-Based Payments**: Funds are held securely in the contract until transaction completion
- **Buyer Protection**: Dispute mechanism allows buyers to challenge incomplete or unsatisfactory services
- **Seller Protection**: Auto-completion after dispute window expires prevents indefinite fund holds
- **Automated Dispute Resolution**: Contract owner can arbitrate disputes and release funds appropriately
- **Platform Fee System**: Transparent 1% platform fee collected on successful transactions
- **Invoice Management**: Complete lifecycle tracking from creation to completion
- **Time-Based Safeguards**: 7-day dispute window (1,008 blocks) balances buyer and seller interests
- **Status Tracking**: Comprehensive invoice states for full transparency

## Technical Specifications

### Blockchain Platform
- **Network**: Stacks Blockchain
- **Language**: Clarity (Version 3)
- **Contract Version**: 1.0.0

### Key Parameters

| Parameter | Value | Description |
|-----------|-------|-------------|
| Platform Fee | 1% (100 basis points) | Fee collected on completed transactions |
| Dispute Window | 1,008 blocks (~7 days) | Time period for buyers to raise disputes |
| Fee Denominator | 10,000 basis points | Allows precise fee calculations |

### Invoice Status Codes

| Status Code | Value | Description |
|-------------|-------|-------------|
| PENDING | 0 | Invoice created, awaiting payment |
| PAID | 1 | Payment received, held in escrow |
| COMPLETED | 2 | Transaction completed successfully |
| DISPUTED | 3 | Buyer has raised a dispute |
| RESOLVED-SELLER | 4 | Dispute resolved in favor of seller |
| RESOLVED-BUYER | 5 | Dispute resolved in favor of buyer |
| CANCELLED | 6 | Invoice cancelled before payment |

### Error Codes

| Error | Code | Description |
|-------|------|-------------|
| ERR-NOT-AUTHORIZED | 100 | Caller not authorized for this action |
| ERR-INVOICE-NOT-FOUND | 101 | Invoice ID does not exist |
| ERR-INVOICE-ALREADY-EXISTS | 102 | Invoice already exists |
| ERR-INVALID-AMOUNT | 103 | Amount must be greater than zero |
| ERR-INVALID-STATUS | 104 | Operation not valid for current invoice status |
| ERR-PAYMENT-FAILED | 105 | Payment transaction failed |
| ERR-ALREADY-PAID | 106 | Invoice already paid |
| ERR-NOT-DISPUTED | 107 | Invoice is not in disputed status |
| ERR-ALREADY-DISPUTED | 108 | Invoice already disputed |
| ERR-DISPUTE-TIMEOUT | 109 | Dispute window has expired |
| ERR-INSUFFICIENT-FUNDS | 110 | Insufficient funds for operation |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v1.0.0 or higher
- [Node.js](https://nodejs.org/) v16.0.0 or higher (for testing)
- [Git](https://git-scm.com/)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/yourusername/SafePayBill.git
cd SafePayBill
```

2. Navigate to the contract directory:
```bash
cd SafePayBill_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify installation:
```bash
clarinet --version
```

### Project Structure

```
SafePayBill/
├── SafePayBill_contract/
│   ├── contracts/
│   │   └── SafePayBill.clar          # Main smart contract
│   ├── settings/
│   │   ├── Devnet.toml               # Development network settings
│   │   ├── Testnet.toml              # Testnet settings
│   │   └── Mainnet.toml              # Mainnet settings
│   ├── Clarinet.toml                 # Clarinet configuration
│   ├── package.json                  # Node.js dependencies
│   └── tsconfig.json                 # TypeScript configuration
└── README.md                         # This file
```

## Usage Examples

### Creating an Invoice

Sellers create invoices specifying the buyer address, amount, and description:

```clarity
(contract-call? .SafePayBill create-invoice
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM  ;; buyer address
  u1000000                                      ;; amount in microSTX (1 STX)
  "Website development services")               ;; description
```

**Returns**: `(ok u1)` - Invoice ID

**Requirements**:
- Amount must be greater than zero
- Buyer address must be different from seller address

### Paying an Invoice

Buyers pay invoices, sending funds to escrow:

```clarity
(contract-call? .SafePayBill pay-invoice u1)  ;; invoice-id
```

**Returns**: `(ok true)`

**Requirements**:
- Must be called by the buyer specified in the invoice
- Invoice must be in PENDING status
- Buyer must have sufficient STX balance

### Completing an Invoice

Buyers confirm service delivery, releasing funds to the seller:

```clarity
(contract-call? .SafePayBill complete-invoice u1)  ;; invoice-id
```

**Returns**: `(ok true)`

**Effects**:
- Transfers (amount - 1% fee) to seller
- Adds 1% platform fee to contract balance
- Updates invoice status to COMPLETED

**Requirements**:
- Must be called by the buyer
- Invoice must be in PAID status

### Auto-Completing an Invoice

Sellers can claim funds after the dispute window expires:

```clarity
(contract-call? .SafePayBill auto-complete-invoice u1)  ;; invoice-id
```

**Returns**: `(ok true)`

**Requirements**:
- Must be called by the seller
- Invoice must be in PAID status
- At least 1,008 blocks must have passed since payment

### Disputing an Invoice

Buyers can dispute invoices within the dispute window:

```clarity
(contract-call? .SafePayBill dispute-invoice
  u1                                            ;; invoice-id
  "Service not delivered as described")         ;; reason
```

**Returns**: `(ok true)`

**Requirements**:
- Must be called by the buyer
- Invoice must be in PAID status
- Must be within 1,008 blocks of payment

### Resolving Disputes

Contract owner resolves disputes in favor of seller:

```clarity
(contract-call? .SafePayBill resolve-dispute-for-seller u1)
```

Contract owner resolves disputes in favor of buyer:

```clarity
(contract-call? .SafePayBill resolve-dispute-for-buyer u1)
```

**Requirements**:
- Must be called by contract owner
- Invoice must be in DISPUTED status

### Cancelling an Invoice

Sellers can cancel unpaid invoices:

```clarity
(contract-call? .SafePayBill cancel-invoice u1)  ;; invoice-id
```

**Requirements**:
- Must be called by the seller
- Invoice must be in PENDING status

### Reading Invoice Data

Get invoice details:

```clarity
(contract-call? .SafePayBill get-invoice u1)
```

Get escrow balance:

```clarity
(contract-call? .SafePayBill get-escrow-balance u1)
```

Check if invoice can be auto-completed:

```clarity
(contract-call? .SafePayBill can-auto-complete u1)
```

Check if invoice can be disputed:

```clarity
(contract-call? .SafePayBill can-dispute u1)
```

Get platform fees collected:

```clarity
(contract-call? .SafePayBill get-platform-fees)
```

## Contract Functions Documentation

### Public Functions

#### create-invoice
Creates a new invoice from seller to buyer.

**Parameters**:
- `buyer` (principal): Buyer's wallet address
- `amount` (uint): Invoice amount in microSTX
- `description` (string-ascii 256): Service/product description

**Returns**: `(ok invoice-id)` or error

**Authorization**: Any user (becomes seller)

---

#### pay-invoice
Buyer pays invoice, funds go into escrow.

**Parameters**:
- `invoice-id` (uint): ID of the invoice to pay

**Returns**: `(ok true)` or error

**Authorization**: Invoice buyer only

---

#### complete-invoice
Buyer confirms delivery, releases funds to seller minus platform fee.

**Parameters**:
- `invoice-id` (uint): ID of the invoice to complete

**Returns**: `(ok true)` or error

**Authorization**: Invoice buyer only

---

#### auto-complete-invoice
Seller claims funds after dispute window expires.

**Parameters**:
- `invoice-id` (uint): ID of the invoice to auto-complete

**Returns**: `(ok true)` or error

**Authorization**: Invoice seller only

---

#### dispute-invoice
Buyer raises a dispute within the dispute window.

**Parameters**:
- `invoice-id` (uint): ID of the invoice to dispute
- `reason` (string-ascii 256): Reason for the dispute

**Returns**: `(ok true)` or error

**Authorization**: Invoice buyer only

---

#### resolve-dispute-for-seller
Contract owner resolves dispute in seller's favor.

**Parameters**:
- `invoice-id` (uint): ID of the disputed invoice

**Returns**: `(ok true)` or error

**Authorization**: Contract owner only

---

#### resolve-dispute-for-buyer
Contract owner resolves dispute in buyer's favor (full refund).

**Parameters**:
- `invoice-id` (uint): ID of the disputed invoice

**Returns**: `(ok true)` or error

**Authorization**: Contract owner only

---

#### cancel-invoice
Seller cancels an unpaid invoice.

**Parameters**:
- `invoice-id` (uint): ID of the invoice to cancel

**Returns**: `(ok true)` or error

**Authorization**: Invoice seller only

---

#### withdraw-fees
Contract owner withdraws accumulated platform fees.

**Parameters**:
- `recipient` (principal): Address to receive the fees

**Returns**: `(ok amount)` or error

**Authorization**: Contract owner only

---

### Read-Only Functions

#### get-invoice
Retrieves invoice details.

**Parameters**:
- `invoice-id` (uint): ID of the invoice

**Returns**: `(ok (optional invoice-data))` or error

---

#### get-escrow-balance
Gets the escrow balance for a specific invoice.

**Parameters**:
- `invoice-id` (uint): ID of the invoice

**Returns**: `(ok (optional uint))` or error

---

#### get-invoice-counter
Returns the current invoice counter (total invoices created).

**Returns**: `(ok uint)`

---

#### get-platform-fees
Returns accumulated platform fees ready for withdrawal.

**Returns**: `(ok uint)`

---

#### get-contract-owner
Returns the contract owner's address.

**Returns**: `(ok principal)`

---

#### can-auto-complete
Checks if an invoice can be auto-completed by the seller.

**Parameters**:
- `invoice-id` (uint): ID of the invoice

**Returns**: `(ok bool)`

---

#### can-dispute
Checks if an invoice can be disputed by the buyer.

**Parameters**:
- `invoice-id` (uint): ID of the invoice

**Returns**: `(ok bool)`

---

## Deployment Guide

### Local Development (Devnet)

1. Start the local development environment:
```bash
cd SafePayBill_contract
clarinet integrate
```

2. In another terminal, interact with the contract:
```bash
clarinet console
```

3. Deploy the contract:
```clarity
(contract-call? .SafePayBill get-contract-owner)
```

### Testnet Deployment

1. Configure your testnet wallet in `settings/Testnet.toml`

2. Check the deployment plan:
```bash
clarinet deployments generate --testnet
```

3. Deploy to testnet:
```bash
clarinet deployments apply --testnet
```

4. Verify deployment:
```bash
clarinet deployments check --testnet
```

### Mainnet Deployment

1. Update `settings/Mainnet.toml` with production configuration

2. Generate deployment plan:
```bash
clarinet deployments generate --mainnet
```

3. Review the deployment plan carefully

4. Deploy to mainnet (requires funded wallet):
```bash
clarinet deployments apply --mainnet
```

5. Verify contract on explorer:
   - Visit [Stacks Explorer](https://explorer.stacks.co/)
   - Search for your contract address

### Post-Deployment Checklist

- [ ] Verify contract owner address
- [ ] Test invoice creation
- [ ] Test payment flow
- [ ] Test dispute mechanism
- [ ] Test auto-completion
- [ ] Verify platform fee calculation
- [ ] Monitor contract for first transactions
- [ ] Set up contract monitoring and alerts

## Security Notes

### Contract Security Features

1. **Authorization Checks**: All state-changing functions verify caller identity
2. **Status Validation**: Operations only allowed on invoices in appropriate states
3. **Time-Based Protection**: Dispute window prevents immediate seller fund release
4. **Escrow Isolation**: Each invoice has isolated escrow balance
5. **Immutable Constants**: Core parameters cannot be modified post-deployment

### Known Limitations

1. **Centralized Arbitration**: Dispute resolution requires contract owner intervention
2. **Fixed Fee Structure**: Platform fee is hardcoded at deployment
3. **Single Arbitrator**: No multi-signature or DAO-based governance
4. **Block-Based Timing**: Uses block height rather than timestamp (more reliable but less precise)

### Best Practices for Users

**For Sellers**:
- Provide clear, detailed invoice descriptions
- Document service delivery evidence off-chain
- Monitor invoices approaching auto-completion
- Respond promptly to disputes

**For Buyers**:
- Verify seller reputation before paying
- Pay invoices only for expected services
- Raise disputes within the 7-day window
- Provide detailed dispute reasons

**For Contract Owner**:
- Establish clear dispute resolution procedures
- Document arbitration decisions
- Regularly withdraw platform fees
- Monitor for suspicious activity

### Security Recommendations

1. **Audit**: Consider professional security audit before mainnet deployment
2. **Testing**: Thoroughly test all functions on testnet
3. **Monitoring**: Implement contract event monitoring
4. **Documentation**: Maintain clear terms of service for users
5. **Upgrade Path**: Plan for potential contract upgrades or migration
6. **Insurance**: Consider smart contract insurance for high-value transactions

### Emergency Procedures

**In Case of Dispute**:
1. Buyer submits dispute with detailed reason
2. Both parties should preserve evidence
3. Contract owner reviews evidence from both parties
4. Decision made within reasonable timeframe
5. Funds released according to arbitration outcome

**In Case of Contract Issues**:
1. Do not deploy new invoices
2. Contact contract owner immediately
3. Preserve transaction records
4. Plan migration if necessary

## Transaction Flow

### Successful Transaction Flow

```
1. Seller creates invoice (PENDING)
   ↓
2. Buyer pays invoice (PAID) - funds in escrow
   ↓
3. Seller delivers service/product
   ↓
4. Buyer completes invoice (COMPLETED) - funds to seller (99%), platform (1%)
```

### Disputed Transaction Flow

```
1. Seller creates invoice (PENDING)
   ↓
2. Buyer pays invoice (PAID) - funds in escrow
   ↓
3. Service delivery issue occurs
   ↓
4. Buyer disputes invoice (DISPUTED) - funds remain in escrow
   ↓
5. Contract owner reviews evidence
   ↓
6a. Resolved for seller (RESOLVED-SELLER) - funds to seller (99%), platform (1%)
   OR
6b. Resolved for buyer (RESOLVED-BUYER) - full refund to buyer (100%)
```

### Auto-Completion Flow

```
1. Seller creates invoice (PENDING)
   ↓
2. Buyer pays invoice (PAID) - funds in escrow
   ↓
3. 7 days pass (1,008 blocks) without buyer action
   ↓
4. Seller calls auto-complete (COMPLETED) - funds to seller (99%), platform (1%)
```

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass
5. Submit a pull request with clear description

## License

This project is licensed under the MIT License. See LICENSE file for details.

## Support

For questions, issues, or feature requests:

- Open an issue on GitHub
- Contact the development team
- Review documentation and examples

## Roadmap

Future enhancements under consideration:

- Multi-signature dispute resolution
- Community-based voting for disputes
- Partial payments and milestones
- Recurring invoice support
- Multiple currency support (SIP-010 tokens)
- Reputation system for buyers and sellers
- Automated escrow release based on oracle data
- Invoice templates and bulk operations

## Acknowledgments

Built on the Stacks blockchain using Clarity smart contract language. Thanks to the Stacks community for tools, documentation, and support.

---

**Version**: 1.0.0
**Last Updated**: 2024
**Blockchain**: Stacks
**Language**: Clarity v3
